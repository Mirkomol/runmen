package main

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"sort"
	"strconv"
	"strings"
	"syscall"
	"time"
)

type Socket struct {
	Web                       string
	Protocol, Address, Family string
	Port                      int
	Local                     bool
}
type Process struct {
	Project         bool `json:"-"`
	PID, UID        int
	Name, Start, ID string
	CPU             float64
	KB              int
	Directory       string
	Sockets         []Socket
	CanStop         bool
}
type Snapshot struct {
	Processes []Process
	At        int64
}

func command(ctx context.Context, name string, args ...string) (string, error) {
	if runtime.GOOS == "darwin" {
		if name == "lsof" {
			name = "/usr/sbin/lsof"
		} else {
			name = "/bin/ps"
		}
	}
	cmd := exec.CommandContext(ctx, name, args...)
	cmd.Env = append(os.Environ(), "LC_ALL=C")
	out, err := cmd.Output()
	// lsof exits with 1 when there are no matching sockets.
	if e, ok := err.(*exec.ExitError); ok && filepath.Base(name) == "lsof" && e.ExitCode() == 1 && len(e.Stderr) == 0 {
		err = nil
	}
	return string(out), err
}
func sockets(raw string) map[int][]Socket {
	result := map[int][]Socket{}
	var pid int
	var s Socket
	var listen bool
	flush := func() {
		if pid > 0 && s.Port > 0 && s.Port <= 65535 && (s.Protocol == "UDP" || (s.Protocol == "TCP" && listen)) {
			result[pid] = append(result[pid], s)
		}
		s = Socket{}
		listen = false
	}
	for _, line := range strings.Split(raw, "\n") {
		if len(line) < 2 {
			continue
		}
		v := line[1:]
		switch line[0] {
		case 'p':
			flush()
			pid, _ = strconv.Atoi(v)
		case 'f':
			flush()
		case 't':
			s.Family = v
		case 'P':
			s.Protocol = v
		case 'T':
			if v == "ST=LISTEN" {
				listen = true
			}
		case 'n':
			host, port, err := net.SplitHostPort(strings.SplitN(v, "->", 2)[0])
			if err != nil {
				continue
			}
			s.Address = host
			s.Local = net.ParseIP(strings.Split(host, "%")[0]).IsLoopback()
			s.Port, _ = strconv.Atoi(port)
		}
	}
	flush()
	for pid, list := range result {
		sort.Slice(list, func(i, j int) bool {
			a, b := list[i], list[j]
			if a.Port != b.Port {
				return a.Port < b.Port
			}
			if a.Protocol != b.Protocol {
				return a.Protocol < b.Protocol
			}
			if a.Address != b.Address {
				return a.Address < b.Address
			}
			return a.Family < b.Family
		})
		result[pid] = list
	}
	return result
}
func processes(raw string, ports map[int][]Socket, key []byte) []Process {
	list := []Process{}
	for _, line := range strings.Split(raw, "\n") {
		f := strings.Fields(line)
		if len(f) < 10 {
			continue
		}
		pid, e := strconv.Atoi(f[0])
		uid, u := strconv.Atoi(f[1])
		if e != nil || u != nil || pid < 0 {
			continue
		}
		cpu, _ := strconv.ParseFloat(f[2], 64)
		kb, _ := strconv.Atoi(f[3])
		start := strings.Join(f[4:9], " ")
		path := strings.Join(f[9:], " ")
		name := filepath.Base(path)
		if name == "ps" || name == "lsof" {
			continue
		}
		mac := hmac.New(sha256.New, key)
		fmt.Fprintf(mac, "%d:%d:%s:%s:%v", pid, uid, start, path, ports[pid])
		safe := uid == os.Getuid() && uid != 0 && pid > 1 && pid != os.Getpid() && pid != os.Getppid() && !strings.HasPrefix(path, "/System/") && !strings.HasPrefix(path, "/usr/libexec/") && !strings.HasPrefix(path, "/sbin/")
		switch name {
		case "Finder", "Dock", "WindowServer", "loginwindow", "launchd", "SystemUIServer", "kernel_task", "Runmen", "runmen":
			safe = false
		}
		list = append(list, Process{PID: pid, UID: uid, Name: name, Start: start, ID: hex.EncodeToString(mac.Sum(nil)), CPU: cpu, KB: kb, Sockets: ports[pid], CanStop: safe, Project: safe && !strings.Contains(path, ".app/")})
	}
	return list
}

// Avoid collecting full command lines: they can contain credentials.
func directories(ctx context.Context, list []Process) {
	ids := []string{}
	byPID := map[int]*Process{}
	for i := range list {
		p := &list[i]
		if len(p.Sockets) > 0 && p.UID == os.Getuid() {
			ids = append(ids, strconv.Itoa(p.PID))
			byPID[p.PID] = p
		}
	}
	if len(ids) == 0 {
		return
	}
	raw, _ := command(ctx, "lsof", "-w", "-nP", "-a", "-d", "cwd", "-p", strings.Join(ids, ","), "-Fpn")
	var current *Process
	for _, line := range strings.Split(raw, "\n") {
		if len(line) < 2 {
			continue
		}
		if line[0] == 'p' {
			pid, _ := strconv.Atoi(line[1:])
			current = byPID[pid]
		}
		if line[0] == 'n' && current != nil && line[1:] != "/" {
			current.Directory = line[1:]
		}
	}
}

func scan(parent context.Context, key []byte, withFolders bool) (Snapshot, error) {
	ctx, cancel := context.WithTimeout(parent, 6*time.Second)
	defer cancel()
	raw, err := command(ctx, "lsof", "-w", "-nP", "-iTCP", "-iUDP", "-FftPnT")
	if err != nil {
		return Snapshot{}, err
	}
	ps, err := command(ctx, "ps", "-axww", "-o", "pid=,uid=,pcpu=,rss=,lstart=,comm=")
	if err != nil {
		return Snapshot{}, err
	}
	list := processes(ps, sockets(raw), key)
	if len(list) == 0 {
		return Snapshot{}, fmt.Errorf("empty ps")
	}
	if withFolders {
		directories(ctx, list)
	}
	return Snapshot{list, time.Now().UnixMilli()}, nil
}
func terminate(snapshot Snapshot, id string, send func(int, syscall.Signal) error) bool {
	for _, p := range snapshot.Processes {
		if p.ID == id && p.CanStop && id != "" {
			return send(p.PID, syscall.SIGTERM) == nil
		}
	}
	return false
}
