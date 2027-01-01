package main

import (
	"fmt"
	"io"
	"net/http/httptest"
	"os"
	"strings"
	"syscall"
	"testing"
	"time"
)

func TestListening(t *testing.T) {
	raw := "p42\nf1\ntIPv6\nPTCP\nn[::1]:3000\nTST=LISTEN\nf2\ntIPv4\nPTCP\nn127.0.0.1:9999->127.0.0.1:3000\nTST=ESTABLISHED\np50\nf3\ntIPv4\nPUDP\nn*:5353\nf4\nPUDP\nn127.0.0.1:5000->127.0.0.1:8080\n"
	m := sockets(raw)
	if len(m[42]) != 1 || !m[42][0].Local || m[42][0].Port != 3000 {
		t.Fatal(m)
	}
	if len(m[50]) != 2 || m[50][1].Local || m[50][0].Port != 5000 {
		t.Fatal(m)
	}
}

func TestIdentity(t *testing.T) {
	raw := fmt.Sprintf("1234 %d 0.3 100 Mon Oct  2 12:03:04 2023 /Applications/My Tool", os.Getuid())
	get := func(line string, ports map[int][]Socket) Process { return processes(line, ports, []byte("test"))[0] }
	p := get(raw, nil)
	if p.Name != "My Tool" || p.CPU != 0.3 || p.Start != "Mon Oct 2 12:03:04 2023" {
		t.Fatal(p)
	}
	if p.ID != get(strings.Replace(raw, "0.3", "2.3", 1), nil).ID {
		t.Fatal("CPU changed identity")
	}
	if p.ID == get(strings.Replace(raw, "2023", "2024", 1), nil).ID || p.ID == get(raw, map[int][]Socket{1234: {{Port: 3000}}}).ID {
		t.Fatal("stale identity accepted")
	}
	if get(strings.Replace(raw, "Applications", "System", 1), nil).CanStop {
		t.Fatal("system process allowed")
	}
}

func TestSignal(t *testing.T) {
	s := Snapshot{Processes: []Process{{PID: 42, ID: "valid", CanStop: true}, {PID: 43, ID: "blocked"}}}
	count := 0
	send := func(pid int, sig syscall.Signal) error {
		count++
		if pid != 42 || sig != syscall.SIGTERM {
			t.Fatal(pid, sig)
		}
		return nil
	}
	if terminate(s, "blocked", send) || terminate(s, "stale", send) || !terminate(s, "valid", send) || count != 1 {
		t.Fatal(count)
	}
}

func TestAccess(t *testing.T) {
	a := app{host: "127.0.0.1:3000", token: "test", cached: Snapshot{At: time.Now().UnixMilli()}}
	for _, tc := range []struct {
		host, token, origin, method, path string
		code                              int
	}{
		{a.host, "", "", "GET", "/snapshot", 403},
		{"example.com", "test", "", "GET", "/snapshot", 403},
		{a.host, "test", "https://example.com", "POST", "/stop", 403},
		{a.host, "test", "", "GET", "/stop", 404},
		{a.host, "test", "", "GET", "/snapshot", 200},
	} {
		r := httptest.NewRequest(tc.method, "http://"+tc.host+tc.path, nil)
		r.Header.Set("Authorization", "Bearer "+tc.token)
		r.Header.Set("Origin", tc.origin)
		w := httptest.NewRecorder()
		a.ServeHTTP(w, r)
		if w.Code != tc.code {
			t.Fatal(tc, w.Code)
		}
	}
}

func TestRejectUnconfirmedStop(t *testing.T) {
	a := app{host: "127.0.0.1:3000", token: "test"}
	for _, input := range []string{`{}`, `{"Confirm":true}`, `{"Confirm":false,"ID":"invalid"}`, `{"Confirm":true,"PID":3}`, `{"Confirm":true,"ID":"` + strings.Repeat("a", 64) + `"}{}`} {
		r := httptest.NewRequest("POST", "http://"+a.host+"/stop", strings.NewReader(input))
		r.Header.Set("Origin", "http://"+a.host)
		r.Header.Set("Authorization", "Bearer test")
		w := httptest.NewRecorder()
		a.ServeHTTP(w, r)
		if w.Code != 400 {
			t.Errorf("got status %d for %s", w.Code, input)
		}
	}
}

func TestOwnServiceIsProtected(t *testing.T) {
	raw := fmt.Sprintf("1234 %d 0.3 100 Mon Oct  2 12:03:04 2023 /Applications/Runmen.app/Contents/Helpers/runmen", os.Getuid())
	if processes(raw, nil, []byte("test"))[0].CanStop {
		t.Fatal("the app's own service can be stopped")
	}
}

func TestServiceEndsWithParent(t *testing.T) {
	r, w := io.Pipe()
	gone := parentGone(r)
	select {
	case <-gone:
		t.Fatal("ended while the parent was alive")
	case <-time.After(20 * time.Millisecond):
	}
	w.Close()
	select {
	case <-gone:
	case <-time.After(time.Second):
		t.Fatal("outlived its parent")
	}
}
