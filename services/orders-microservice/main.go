package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

type Server struct {
	version       string
	chaosFailAll  atomic.Bool
	mu            sync.RWMutex
	orders        map[string]Order
	reqCounts     map[string]uint64
	durationSumMs float64
	durationCount uint64
	buckets       [5]uint64 // <=10ms, <=50ms, <=100ms, <=250ms, +Inf
}

type Order struct {
	OrderID   string `json:"order_id"`
	Status    string `json:"status"`
	ServedBy  string `json:"served_by"`
	CreatedAt string `json:"created_at,omitempty"`
}

func NewServer(version string) *Server {
	s := &Server{
		version: version,
		orders: map[string]Order{
			"123": {OrderID: "123", Status: "confirmed", ServedBy: "microservice"},
		},
		reqCounts: make(map[string]uint64),
	}
	if strings.EqualFold(os.Getenv("CHAOS_FAIL_ALL"), "true") {
		s.chaosFailAll.Store(true)
	}
	return s
}

func (s *Server) Routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/healthz", s.handleHealthz)
	mux.HandleFunc("/readyz", s.handleReadyz)
	mux.HandleFunc("/metrics", s.handleMetrics)
	mux.HandleFunc("/api/orders", s.handleOrdersCollection)
	mux.HandleFunc("/api/orders/", s.handleOrderByID)
	return s.withMetrics(mux)
}

type statusRecorder struct {
	http.ResponseWriter
	status int
}

func (r *statusRecorder) WriteHeader(code int) {
	r.status = code
	r.ResponseWriter.WriteHeader(code)
}

func (s *Server) withMetrics(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := time.Now()
		rec := &statusRecorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r)
		if r.URL.Path == "/metrics" {
			return
		}
		elapsedMs := float64(time.Since(start).Microseconds()) / 1000.0
		s.recordMetric(r.Method, normalizePath(r.URL.Path), rec.status, elapsedMs)
	})
}

func normalizePath(path string) string {
	if strings.HasPrefix(path, "/api/orders/") && len(path) > len("/api/orders/") {
		return "/api/orders/{id}"
	}
	return path
}

func (s *Server) recordMetric(method, path string, status int, elapsedMs float64) {
	key := fmt.Sprintf("%s|%s|%d", method, path, status)
	s.mu.Lock()
	defer s.mu.Unlock()
	s.reqCounts[key]++
	s.durationSumMs += elapsedMs
	s.durationCount++
	thresholds := [4]float64{10, 50, 100, 250}
	for i, t := range thresholds {
		if elapsedMs <= t {
			s.buckets[i]++
		}
	}
	s.buckets[4]++
}

func (s *Server) handleHealthz(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{
		"status":  "ok",
		"service": "orders-microservice",
	})
}

func (s *Server) handleReadyz(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	if secretPath := os.Getenv("REQUIRED_SECRET_FILE"); secretPath != "" {
		if _, err := os.Stat(secretPath); err != nil {
			writeJSON(w, http.StatusServiceUnavailable, map[string]any{
				"ready":   false,
				"version": s.version,
				"error":   "secret mount unavailable",
			})
			return
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"ready":   true,
		"version": s.version,
	})
}

func (s *Server) handleOrdersCollection(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("X-Served-By", "microservice")
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	if s.shouldChaosFail(r) {
		writeJSON(w, http.StatusInternalServerError, map[string]string{
			"error":     "simulated chaos failure",
			"served_by": "microservice",
		})
		return
	}

	id := newOrderID()
	now := time.Now().UTC().Format(time.RFC3339)
	order := Order{
		OrderID:   id,
		Status:    "created",
		ServedBy:  "microservice",
		CreatedAt: now,
	}
	s.mu.Lock()
	s.orders[id] = order
	s.mu.Unlock()

	writeJSON(w, http.StatusCreated, map[string]string{
		"order_id":   id,
		"created_at": now,
		"served_by":  "microservice",
	})
}

func (s *Server) handleOrderByID(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("X-Served-By", "microservice")
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	if s.shouldChaosFail(r) {
		writeJSON(w, http.StatusInternalServerError, map[string]string{
			"error":     "simulated chaos failure",
			"served_by": "microservice",
		})
		return
	}

	id := strings.TrimPrefix(r.URL.Path, "/api/orders/")
	if id == "" || strings.Contains(id, "/") {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "invalid order id"})
		return
	}

	s.mu.RLock()
	order, ok := s.orders[id]
	s.mu.RUnlock()
	if !ok {
		order = Order{OrderID: id, Status: "confirmed", ServedBy: "microservice"}
	}
	writeJSON(w, http.StatusOK, map[string]string{
		"order_id":  order.OrderID,
		"status":    order.Status,
		"served_by": "microservice",
	})
}

func (s *Server) shouldChaosFail(r *http.Request) bool {
	if s.chaosFailAll.Load() {
		return true
	}
	return strings.EqualFold(r.Header.Get("X-Chaos-Fail"), "true")
}

func (s *Server) handleMetrics(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	w.Header().Set("Content-Type", "text/plain; version=0.0.4; charset=utf-8")

	s.mu.RLock()
	defer s.mu.RUnlock()

	var b strings.Builder
	b.WriteString("# HELP http_requests_total Total number of HTTP requests processed.\n")
	b.WriteString("# TYPE http_requests_total counter\n")
	for k, v := range s.reqCounts {
		parts := strings.Split(k, "|")
		if len(parts) != 3 {
			continue
		}
		code, _ := strconv.Atoi(parts[2])
		fmt.Fprintf(&b, "http_requests_total{method=%q,path=%q,status=\"%d\"} %d\n", parts[0], parts[1], code, v)
	}

	b.WriteString("# HELP http_request_duration_seconds HTTP request latency in seconds.\n")
	b.WriteString("# TYPE http_request_duration_seconds histogram\n")
	leLabels := [4]string{"0.01", "0.05", "0.1", "0.25"}
	for i, le := range leLabels {
		fmt.Fprintf(&b, "http_request_duration_seconds_bucket{le=%q} %d\n", le, s.buckets[i])
	}
	fmt.Fprintf(&b, "http_request_duration_seconds_bucket{le=\"+Inf\"} %d\n", s.buckets[4])
	fmt.Fprintf(&b, "http_request_duration_seconds_sum %.6f\n", s.durationSumMs/1000.0)
	fmt.Fprintf(&b, "http_request_duration_seconds_count %d\n", s.durationCount)

	_, _ = w.Write([]byte(b.String()))
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func newOrderID() string {
	buf := make([]byte, 6)
	if _, err := rand.Read(buf); err != nil {
		return fmt.Sprintf("ord-%d", time.Now().UnixNano())
	}
	return "ord-" + hex.EncodeToString(buf)
}

func main() {
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	version := os.Getenv("APP_VERSION")
	if version == "" {
		version = "1.0.0"
	}

	srv := NewServer(version)
	httpSrv := &http.Server{
		Addr:              ":" + port,
		Handler:           srv.Routes(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	log.Printf("orders-microservice listening on :%s (version=%s)", port, version)
	if err := httpSrv.ListenAndServe(); err != nil {
		log.Fatalf("server failed: %v", err)
	}
}
