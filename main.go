package main

import (
	"context"
	"crypto/rand"
	"embed"
	"encoding/hex"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"log"
	"net"
	"net/http"
	"os"
	"os/exec"
	"runtime"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

//go:embed web
var files embed.FS

type app struct {
	resources   resources
	host, token string
	key         []byte
	last        atomic.Int64
	mu          sync.Mutex
	cached      Snapshot
	web         webCache
	quit        chan struct{}
}

var assets = func() http.Handler {
	web, err := fs.Sub(files, "web")
	if err != nil {
		panic(err)
	}
	return http.FileServer(http.FS(web))
}()

func (a *app) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Security-Policy", "default-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
	w.Header().Set("Referrer-Policy", "no-referrer")
	w.Header().Set("Cache-Control", "no-store")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	if r.Host != a.host {
		http.Error(w, "Denied", 403)
		return
	}
	switch r.URL.Path {
	case "/", "/app.js", "/model.js", "/ui.js", "/resources.js", "/style.css", "/icons.svg", "/logo.svg":
		assets.ServeHTTP(w, r)
		return
	}
	if r.Header.Get("Authorization") != "Bearer "+a.token || (r.Method == "POST" && r.Header.Get("Origin") != "http://"+a.host) {
		http.Error(w, "Denied", 403)
		return
	}
	a.last.Store(time.Now().Unix())
	if r.Method == "GET" && r.URL.Path == "/resources" {
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(a.resources.read())
		return
	}
	if r.URL.Path == "/heartbeat" {
		w.WriteHeader(204)
		return
	}
	if r.Method == "POST" && r.URL.Path == "/quit" {
		w.WriteHeader(204)
		select {
		case a.quit <- struct{}{}:
		default:
		}
		return
	}
	read := r.Method == "GET" && r.URL.Path == "/snapshot"
	stop := r.Method == "POST" && r.URL.Path == "/stop"
	if !read && !stop {
		http.NotFound(w, r)
		return
	}
	if stop {
		a.stop(w, r)
		return
	}
	snapshot, err := a.snapshot(r.Context())
	if err != nil {
		http.Error(w, "Scan failed", 503)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(snapshot)
}

// Published snapshots are immutable. Never hold the scan lock during client I/O.
func (a *app) snapshot(ctx context.Context) (Snapshot, error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	if err := ctx.Err(); err != nil {
		return Snapshot{}, err
	}
	if time.Now().UnixMilli()-a.cached.At <= 800 {
		return a.cached, nil
	}
	data, err := scan(ctx, a.key, true)
	if err != nil {
		return Snapshot{}, err
	}
	if a.web == nil {
		a.web = make(webCache)
	}
	a.web.classify(data)
	data.At = time.Now().UnixMilli()
	a.cached = data
	return data, nil
}

func (a *app) stop(w http.ResponseWriter, r *http.Request) {
	var body struct {
		ID      string
		Confirm bool
	}
	dec := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024))
	dec.DisallowUnknownFields()
	if dec.Decode(&body) != nil || dec.Decode(new(any)) != io.EOF || !body.Confirm || len(body.ID) != 64 {
		http.Error(w, "Confirmation required", 400)
		return
	}
	a.mu.Lock()
	snapshot, err := scan(r.Context(), a.key, false)
	stopped := err == nil && r.Context().Err() == nil && terminate(snapshot, body.ID, syscall.Kill)
	a.cached = Snapshot{}
	a.mu.Unlock()
	if err != nil {
		http.Error(w, "Scan failed", 503)
		return
	}
	if !stopped {
		http.Error(w, "Changed or protected", 409)
		return
	}
	w.WriteHeader(204)
}

// parentGone reports when r closes. The Mac app holds the other end, so the
// service cannot outlive it, even after a crash.
func parentGone(r io.Reader) <-chan struct{} {
	gone := make(chan struct{})
	go func() {
		io.Copy(io.Discard, r)
		close(gone)
	}()
	return gone
}

func main() {
	withParent := flag.Bool("with-parent", false, "print the address and run until standard input closes")
	flag.Parse()
	l, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		log.Fatal(err)
	}
	key := make([]byte, 64)
	if _, err = rand.Read(key); err != nil {
		log.Fatal(err)
	}
	a := &app{host: l.Addr().String(), token: hex.EncodeToString(key[:32]), key: key[32:], quit: make(chan struct{}, 1)}
	a.last.Store(time.Now().Unix())
	server := http.Server{Handler: a, ReadTimeout: 10 * time.Second, WriteTimeout: 15 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 16384}
	go func() {
		if err := server.Serve(l); err != nil && err != http.ErrServerClosed {
			log.Fatal(err)
		}
	}()
	url := "http://" + a.host + "/#" + a.token
	var gone <-chan struct{}
	if *withParent {
		fmt.Println(url)
		gone = parentGone(os.Stdin)
	} else if runtime.GOOS == "darwin" && os.Getenv("RUNMEN_HEADLESS") == "" {
		if err := exec.Command("/usr/bin/open", url).Run(); err != nil {
			log.Fatal(err)
		}
	} else {
		log.Print(url)
	}
	ticker := time.NewTicker(30 * time.Second)
	for {
		select {
		case <-gone:
			return
		case <-a.quit:
			ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
			server.Shutdown(ctx)
			cancel()
			return
		case <-ticker.C:
			if !*withParent && time.Now().Unix()-a.last.Load() > 600 {
				return
			}
		}
	}
}
