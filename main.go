package main

import (
	"crypto/rand"
	"embed"
	"encoding/hex"
	"encoding/json"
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
	host, token string
	key         []byte
	last        atomic.Int64
	mu          sync.Mutex
	cached      Snapshot
	web         webCache
	quit        chan struct{}
}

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
	case "/", "/app.js", "/style.css", "/icons.svg", "/logo.svg":
		web, _ := fs.Sub(files, "web")
		http.FileServer(http.FS(web)).ServeHTTP(w, r)
		return
	}
	if r.Header.Get("Authorization") != "Bearer "+a.token || (r.Method == "POST" && r.Header.Get("Origin") != "http://"+a.host) {
		http.Error(w, "Denied", 403)
		return
	}
	a.last.Store(time.Now().Unix())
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
	a.mu.Lock()
	defer a.mu.Unlock()
	if stop || time.Now().UnixMilli()-a.cached.At > 800 {
		data, err := scan(a.key)
		if err != nil {
			http.Error(w, "Scan failed", 503)
			return
		}
		if read {
			if a.web == nil {
				a.web = make(webCache)
			}
			a.web.classify(data)
		}
		a.cached = data
	}
	if stop {
		defer func() { a.cached = Snapshot{} }()
		var body struct {
			ID      string
			Confirm bool
		}
		if json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body) != nil || !body.Confirm || !terminate(a.cached, body.ID, syscall.Kill) {
			http.Error(w, "Changed or protected", 409)
			return
		}
		w.WriteHeader(204)
		return
	}
	w.Header().Set("Content-Type", "application/json")
	json.NewEncoder(w).Encode(a.cached)
}
func main() {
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
	if runtime.GOOS == "darwin" && os.Getenv("RUNMEN_HEADLESS") == "" {
		if err := exec.Command("/usr/bin/open", url).Run(); err != nil {
			log.Fatal(err)
		}
	} else {
		log.Print(url)
	}
	ticker := time.NewTicker(30 * time.Second)
	for {
		select {
		case <-a.quit:
			time.Sleep(200 * time.Millisecond)
			return
		case <-ticker.C:
			if time.Now().Unix()-a.last.Load() > 600 {
				return
			}
		}
	}
}
