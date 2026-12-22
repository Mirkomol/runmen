package main

import (
	"fmt"
	"os"
	"strings"
)

func readSystem() readings {
	var r readings
	raw, _ := os.ReadFile("/proc/stat")
	var user, nice, system, idle, wait, irq, soft, steal uint64
	if n, _ := fmt.Sscanf(string(raw), "cpu %d %d %d %d %d %d %d %d", &user, &nice, &system, &idle, &wait, &irq, &soft, &steal); n == 8 {
		r.ticks = [4]uint32{uint32(user), uint32(system + irq + soft + steal), uint32(idle + wait), uint32(nice)}
		r.valid = true
	}
	raw, _ = os.ReadFile("/proc/meminfo")
	var available uint64
	for _, line := range strings.Split(string(raw), "\n") {
		if strings.HasPrefix(line, "MemTotal:") {
			fmt.Sscanf(line, "MemTotal: %d", &r.total)
		}
		if strings.HasPrefix(line, "MemAvailable:") {
			fmt.Sscanf(line, "MemAvailable: %d", &available)
		}
	}
	if available <= r.total && available > 0 {
		r.used = (r.total - available) * 1024
		r.total *= 1024
	} else {
		r.total = 0
	}
	raw, _ = os.ReadFile("/proc/self/statm")
	var pages, resident uint64
	fmt.Sscanf(string(raw), "%d %d", &pages, &resident)
	r.rss = resident * uint64(os.Getpagesize())
	return r
}
