package main

import (
	"github.com/ebitengine/purego"
	"os"
	"sync"
	"time"
)

// Load lazily. A missing GPU interface must not prevent port monitoring.
func load(path string, functions map[string]any) bool {
	h, err := purego.Dlopen(path, purego.RTLD_LAZY|purego.RTLD_LOCAL)
	if err != nil {
		return false
	}
	for symbol, fn := range functions {
		ptr, err := purego.Dlsym(h, symbol)
		if err != nil {
			return false
		}
		purego.RegisterFunc(fn, ptr)
	}
	return true
}

var initSystem = sync.OnceValue(func() func() readings {
	var hostSelf func() uint32
	var stats, stats64 func(uint32, int32, *uint32, *uint32) int32
	var sysctl func(string, *uint64, *uintptr, uintptr, uintptr) int32
	var task func(int32, int32, uint64, *uint64, int32) int32
	if !load("/usr/lib/libSystem.B.dylib", map[string]any{
		"mach_host_self": &hostSelf, "host_statistics": &stats, "host_statistics64": &stats64, "sysctlbyname": &sysctl, "proc_pidinfo": &task}) {
		return func() readings { return readings{} }
	}
	host := hostSelf()
	var total uint64
	length := uintptr(8)
	sysctl("hw.memsize", &total, &length, 0, 0)
	return func() readings {
		var r readings
		n := uint32(4)
		r.valid = stats(host, 3, &r.ticks[0], &n) == 0 && n == 4
		// HOST_VM_INFO64, in 32-bit words. Exclude reclaimable file cache.
		var vm [48]uint32
		n = uint32(len(vm))
		if stats64(host, 4, &vm[0], &n) == 0 && n >= 36 {
			pages := uint64(vm[3]) + uint64(vm[32]) + uint64(vm[35]) // wired, compressed, internal
			purgeable := uint64(vm[22])
			if pages >= purgeable {
				used := (pages - purgeable) * uint64(os.Getpagesize())
				if used <= total {
					r.total, r.used = total, used
				}
			}
		}
		// PROC_PIDTASKINFO begins with virtual and resident sizes in bytes.
		var info [12]uint64
		if task(int32(os.Getpid()), 4, 0, &info[0], 96) >= 16 {
			r.rss = info[1]
		}
		return r
	}
})

func readSystem() readings {
	r := initSystem()()
	r.gpu = initGPU()()
	return r
}

var initGPU = sync.OnceValue(func() func() *float64 {
	var matching func(string) uintptr
	var services func(uint32, uintptr, *uint32) int32
	var next func(uint32) uint32
	var release func(uint32) int32
	var property func(uint32, uintptr, uintptr, uint32) uintptr
	var newString func(uintptr, string, uint32) uintptr
	var free func(uintptr)
	var lookup func(uintptr, uintptr) uintptr
	var typeOf func(uintptr) uintptr
	var dictType, numberType func() uintptr
	var getNumber func(uintptr, int64, *float64) uint8
	none := func() *float64 { return nil }
	if !load("/System/Library/Frameworks/IOKit.framework/IOKit", map[string]any{
		"IOServiceMatching": &matching, "IOServiceGetMatchingServices": &services,
		"IOIteratorNext": &next, "IOObjectRelease": &release, "IORegistryEntryCreateCFProperty": &property,
	}) || !load("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation", map[string]any{
		"CFStringCreateWithCString": &newString, "CFRelease": &free, "CFDictionaryGetValue": &lookup,
		"CFGetTypeID": &typeOf, "CFDictionaryGetTypeID": &dictType, "CFNumberGetTypeID": &numberType,
		"CFNumberGetValue": &getNumber}) {
		return none
	}
	// Constant keys live for the lifetime of the reader.
	key := newString(0, "PerformanceStatistics", 0x600)
	usage := newString(0, "Device Utilization %", 0x600)
	if key == 0 || usage == 0 {
		return none
	}
	var retry time.Time
	return func() *float64 {
		if time.Now().Before(retry) {
			return nil
		}
		retry = time.Now().Add(time.Minute)
		var iter uint32
		query := matching("IOAccelerator")
		if query == 0 || services(0, query, &iter) != 0 || iter == 0 {
			return nil
		}
		defer release(iter)
		var peak *float64
		for entry := next(iter); entry != 0; entry = next(iter) {
			dict := property(entry, key, 0, 0)
			release(entry)
			if dict == 0 {
				continue
			}
			if typeOf(dict) == dictType() {
				value := lookup(dict, usage)
				var v float64
				if value != 0 && typeOf(value) == numberType() && getNumber(value, 13, &v) != 0 && percent(v) != nil && (peak == nil || *peak < v) {
					peak = &v
				}
			}
			free(dict)
		}
		if peak != nil {
			retry = time.Time{}
		}
		return peak
	}
})
