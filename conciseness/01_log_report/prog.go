package main

import (
	"bufio"
	"encoding/json"
	"fmt"
	"os"
	"sort"
	"strings"
)

type ServiceStat struct {
	Service string `json:"service"`
	Count   int64  `json:"count"`
	Errors  int64  `json:"errors"`
	Bytes   int64  `json:"bytes"`
	MinMs   int64  `json:"min_ms"`
	AvgMs   int64  `json:"avg_ms"`
	P95Ms   int64  `json:"p95_ms"`
	MaxMs   int64  `json:"max_ms"`
}

type Report struct {
	Matched   int64         `json:"matched"`
	Filtered  int64         `json:"filtered"`
	Malformed int64         `json:"malformed"`
	Services  []ServiceStat `json:"services"`
}

type acc struct {
	errors int64
	bytes  int64
	lats   []int64
}

func parseU64(s string) (int64, bool) {
	if len(s) == 0 {
		return 0, false
	}
	var v int64
	for i := 0; i < len(s); i++ {
		c := s[i]
		if c < '0' || c > '9' {
			return 0, false
		}
		v = v*10 + int64(c-'0')
	}
	return v, true
}

func main() {
	sc := bufio.NewScanner(os.Stdin)
	headerSeen := false
	var matched, filtered, malformed int64
	groups := map[string]*acc{}

	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		if !headerSeen && line == "ts,env,service,path,status,latency_ms,bytes" {
			headerSeen = true
			continue
		}
		parts := strings.Split(line, ",")
		if len(parts) != 7 {
			malformed++
			continue
		}
		_, okTs := parseU64(parts[0])
		status, okSt := parseU64(parts[4])
		lat, okLat := parseU64(parts[5])
		nbytes, okByt := parseU64(parts[6])
		if !okTs || parts[1] == "" || parts[2] == "" || parts[3] == "" ||
			!okSt || status < 100 || status > 599 || !okLat || !okByt {
			malformed++
			continue
		}
		if parts[1] != "prod" || parts[3] == "/health" {
			filtered++
			continue
		}
		matched++
		g := groups[parts[2]]
		if g == nil {
			g = &acc{}
			groups[parts[2]] = g
		}
		if status >= 500 {
			g.errors++
		}
		g.bytes += nbytes
		g.lats = append(g.lats, lat)
	}

	services := make([]ServiceStat, 0, len(groups))
	for name, g := range groups {
		sort.Slice(g.lats, func(i, j int) bool { return g.lats[i] < g.lats[j] })
		cnt := int64(len(g.lats))
		var sum int64
		for _, v := range g.lats {
			sum += v
		}
		idx := (95*cnt+99)/100 - 1
		if idx < 0 {
			idx = 0
		} else if idx >= cnt {
			idx = cnt - 1
		}
		services = append(services, ServiceStat{
			Service: name,
			Count:   cnt,
			Errors:  g.errors,
			Bytes:   g.bytes,
			MinMs:   g.lats[0],
			AvgMs:   sum / cnt,
			P95Ms:   g.lats[idx],
			MaxMs:   g.lats[cnt-1],
		})
	}

	sort.Slice(services, func(i, j int) bool {
		if services[i].Errors != services[j].Errors {
			return services[i].Errors > services[j].Errors
		}
		if services[i].P95Ms != services[j].P95Ms {
			return services[i].P95Ms > services[j].P95Ms
		}
		return services[i].Service < services[j].Service
	})

	out, _ := json.Marshal(Report{matched, filtered, malformed, services})
	fmt.Printf("RESULT=%s\n", out)
}
