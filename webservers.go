package main

import (
	"context"
	"crypto/tls"
	"net"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Only probe local listeners associated with development tools or projects.
// Never connect to a LAN address, resolve a hostname, use a proxy or follow redirects.
func webCandidate(p Process, s Socket) string {
	if p.UID != os.Getuid() || p.PID == os.Getpid() || s.Protocol != "TCP" || s.Port < 1 || s.Port > 65535 {
		return ""
	}
	name := strings.ToLower(p.Name)
	if strings.Contains(name, "claude") || strings.Contains(name, "wechat") || name == "runmen" {
		return ""
	}
	switch name {
	case "ssh", "kubectl", "redis-server", "postgres", "mysqld", "mongod", "memcached", "sshd":
		return ""
	}
	known := false
	for _, tool := range strings.Fields("node python bun deno ruby php java go air next-server vite uvicorn gunicorn flask rails puma httpd nginx caddy dotnet cargo rust webserver com.docker.backend docker-proxy") {
		if name == tool || strings.HasPrefix(name, tool+"-") || (tool == "python" && strings.HasPrefix(name, "python3")) || strings.HasPrefix(name, "next-server ") {
			known = true
			break
		}
	}
	if !known && (!p.Project || p.Directory == "") {
		return ""
	}
	ip := net.ParseIP(s.Address)
	if s.Address == "*" || ip.IsUnspecified() {
		if s.Family == "IPv6" {
			return "::1"
		}
		return "127.0.0.1"
	}
	if !ip.IsLoopback() {
		return ""
	}
	return ip.String()
}

func detectWeb(ctx context.Context, ip string, port int) string {
	target := net.JoinHostPort(ip, strconv.Itoa(port))
	transport := &http.Transport{
		DisableKeepAlives: true, MaxResponseHeaderBytes: 16384,
		// Local development certificates may be self-signed. No credentials are
		// sent, and browser certificate checks are independent of detection.
		TLSClientConfig: &tls.Config{InsecureSkipVerify: true, ServerName: "localhost"},
	}
	client := http.Client{Transport: transport, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	schemes := []string{"http", "https"}
	if port == 443 || port == 8443 {
		schemes = []string{"https", "http"}
	}
	fallback := ""
	for _, scheme := range schemes {
		probe, cancel := context.WithTimeout(ctx, 550*time.Millisecond)
		req, err := http.NewRequestWithContext(probe, "HEAD", scheme+"://"+target+"/", nil)
		if err != nil {
			cancel()
			return ""
		}
		req.Host = "localhost:" + strconv.Itoa(port)
		req.Header.Set("User-Agent", "Runmen/1.1")
		resp, err := client.Do(req)
		if err == nil {
			resp.Body.Close()
			cancel()
			if scheme == "http" && resp.StatusCode == 400 {
				fallback = scheme
				continue
			}
			return scheme
		}
		cancel()
	}
	return fallback
}

type detection struct {
	scheme  string
	expires time.Time
}
type webCache map[string]detection

// Called under app.mu. Bound both the concurrency and total refresh time.
func (cache webCache) classify(snapshot Snapshot) {
	ctx, cancel := context.WithTimeout(context.Background(), 1800*time.Millisecond)
	defer cancel()
	for k, entry := range cache {
		if time.Now().After(entry.expires) {
			delete(cache, k)
		}
	}
	var wg sync.WaitGroup
	slots := make(chan struct{}, 8)
	pending := map[string]*Socket{}
outer:
	for _, p := range snapshot.Processes {
		for i, s := range p.Sockets {
			ip := webCandidate(p, s)
			if ip == "" {
				continue
			}
			key := p.ID + "/" + strconv.Itoa(i)
			dst := &p.Sockets[i]
			if entry, ok := cache[key]; ok {
				dst.Web = entry.scheme
				continue
			}
			select {
			case slots <- struct{}{}:
			case <-ctx.Done():
				break outer
			}
			pending[key] = dst
			wg.Add(1)
			go func() {
				defer wg.Done()
				defer func() { <-slots }()
				dst.Web = detectWeb(ctx, ip, s.Port)
			}()
		}
	}
	wg.Wait()
	for k, s := range pending {
		ttl := 2 * time.Minute
		if s.Web == "" {
			ttl = 30 * time.Second
		}
		cache[k] = detection{s.Web, time.Now().Add(ttl)}
	}
}
