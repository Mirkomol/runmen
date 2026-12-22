package main

import (
	"math"
	"sync"
	"syscall"
	"time"
)

type readings struct {
	ticks            [4]uint32 // user, system, idle, nice
	valid            bool
	total, used, rss uint64
	gpu              *float64
}
type sample struct {
	At                  int64
	CPU, GPU, AppCPU    *float64
	Total, Used, AppRAM uint64
}
type resources struct {
	mu       sync.Mutex
	at       time.Time
	previous readings
	cpuTime  time.Duration
	last     sample
}

func percent(n float64) *float64 {
	if n < 0 || n > 100 || math.IsNaN(n) {
		return nil
	}
	return &n
}
func cpuLoad(old, now readings) *float64 {
	if !old.valid || !now.valid {
		return nil
	}
	var total, idle uint64
	for i, v := range now.ticks {
		diff := uint64(v - old.ticks[i]) // Mach counters wrap at 32 bits
		total += diff
		if i == 2 {
			idle = diff
		}
	}
	if total == 0 {
		return nil
	}
	return percent(100 * float64(total-idle) / float64(total))
}
func processTime() time.Duration {
	var sum time.Duration
	for _, who := range []int{syscall.RUSAGE_SELF, syscall.RUSAGE_CHILDREN} {
		var ru syscall.Rusage
		if syscall.Getrusage(who, &ru) != nil {
			return -1
		}
		sum += time.Duration(ru.Utime.Nano() + ru.Stime.Nano())
	}
	return sum
}
func (r *resources) read() sample {
	r.mu.Lock()
	defer r.mu.Unlock()
	now := time.Now()
	elapsed := now.Sub(r.at)
	if elapsed < 950*time.Millisecond {
		return r.last
	}
	raw := readSystem()
	cost := processTime()
	current := sample{At: now.UnixMilli(), Total: raw.total, Used: raw.used, AppRAM: raw.rss, GPU: raw.gpu}
	if elapsed < 45*time.Second {
		current.CPU = cpuLoad(r.previous, raw)
		if cost >= r.cpuTime && r.cpuTime >= 0 {
			v := 100 * float64(cost-r.cpuTime) / float64(elapsed)
			current.AppCPU = &v
		}
	}
	r.at, r.previous, r.cpuTime, r.last = now, raw, cost, current
	return current
}
