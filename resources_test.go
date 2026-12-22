package main

import (
	"math"
	"net/http/httptest"
	"testing"
	"time"
)

func TestLoad(t *testing.T) {
	old := readings{ticks: [4]uint32{10, 10, 20, 0}, valid: true}
	if cpuLoad(readings{}, old) != nil || cpuLoad(old, old) != nil {
		t.Fatal("insufficient data")
	}
	now := readings{ticks: [4]uint32{20, 15, 100, 5}, valid: true}
	if got := cpuLoad(old, now); got == nil || *got != 20 {
		t.Fatal(got)
	}
	old.ticks = [4]uint32{math.MaxUint32 - 1, 0, 0, 0}
	now.ticks = [4]uint32{2, 0, 4, 0}
	if got := cpuLoad(old, now); got == nil || *got != 50 {
		t.Fatal("wrap", got)
	}
}
func TestDevicePercent(t *testing.T) {
	for _, n := range []float64{-1, 101, math.NaN()} {
		if percent(n) != nil {
			t.Fatal(n)
		}
	}
	if percent(0) == nil || percent(100) == nil {
		t.Fatal("valid GPU samples rejected")
	}
}
func TestResourceIsolation(t *testing.T) {
	a := app{host: "127.0.0.1:39000", token: "secret"}
	a.resources.at = time.Now()
	a.resources.last = sample{At: 1234}
	for _, ok := range []bool{false, true} {
		req := httptest.NewRequest("GET", "http://"+a.host+"/resources", nil)
		if ok {
			req.Header.Set("Authorization", "Bearer secret")
		}
		w := httptest.NewRecorder()
		a.ServeHTTP(w, req)
		if !ok && w.Code != 403 {
			t.Fatal(w.Code)
		}
		if ok && (w.Code != 200 || a.cached.At != 0 || a.resources.last.At != 1234) {
			t.Fatal(w.Code, w.Body)
		}
	}
}
func TestNativeSample(t *testing.T) {
	v := readSystem()
	if !v.valid || v.total == 0 || v.used > v.total || v.rss == 0 {
		t.Fatalf("bad reading %+v", v)
	}
}
