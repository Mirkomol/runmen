package main

import (
	"context"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"
)

func TestWebCandidates(t *testing.T) {
	for _, tc := range []struct{ name, proto, addr, family, want string }{
		{"node", "TCP", "127.0.0.1", "IPv4", "127.0.0.1"},
		{"python3.12", "TCP", "::1", "IPv6", "::1"},
		{"vite", "TCP", "*", "IPv6", "::1"},
		{"vite", "TCP", "0.0.0.0", "IPv4", "127.0.0.1"},
		{"node", "UDP", "127.0.0.1", "IPv4", ""},
		{"node", "TCP", "192.168.1.1", "IPv4", ""},
		{"node", "TCP", "example.org", "IPv4", ""},
		{"Claude Helper", "TCP", "127.0.0.1", "IPv4", ""},
		{"WeChat", "TCP", "127.0.0.1", "IPv4", ""},
		{"ssh", "TCP", "127.0.0.1", "IPv4", ""},
	} {
		p := Process{Name: tc.name, UID: os.Getuid(), Project: true, Directory: "/test"}
		s := Socket{Protocol: tc.proto, Address: tc.addr, Family: tc.family, Port: 3000}
		if got := webCandidate(p, s); got != tc.want {
			t.Errorf("%+v got %s", tc, got)
		}
	}
}
func TestWebProtocol(t *testing.T) {
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "HEAD" || r.URL.Path != "/" {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.Path)
		}
		http.Redirect(w, r, "/login", 302)
	})
	for _, secure := range []bool{false, true} {
		start, want := httptest.NewServer, "http"
		if secure {
			start, want = httptest.NewTLSServer, "https"
		}
		server := start(handler)
		port := server.Listener.Addr().(*net.TCPAddr).Port
		got := detectWeb(context.Background(), "127.0.0.1", port)
		server.Close()
		if got != want {
			t.Errorf("got %q, want %q", got, want)
		}
	}
}
func TestNonWeb(t *testing.T) {
	ln, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 100*time.Millisecond)
	defer cancel()
	if detectWeb(ctx, "127.0.0.1", ln.Addr().(*net.TCPAddr).Port) != "" {
		t.Fatal("non-HTTP listener shown")
	}
}
