package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestHealthAndReadyEndpoints(t *testing.T) {
	srv := NewServer("1.2.3")
	handler := srv.Routes()

	req := httptest.NewRequest(http.MethodGet, "/healthz", nil)
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 on /healthz, got %d", rec.Code)
	}

	reqReady := httptest.NewRequest(http.MethodGet, "/readyz", nil)
	recReady := httptest.NewRecorder()
	handler.ServeHTTP(recReady, reqReady)
	if recReady.Code != http.StatusOK {
		t.Fatalf("expected 200 on /readyz, got %d", recReady.Code)
	}

	var readyBody map[string]any
	if err := json.Unmarshal(recReady.Body.Bytes(), &readyBody); err != nil {
		t.Fatalf("failed to decode /readyz: %v", err)
	}
	if readyBody["ready"] != true || readyBody["version"] != "1.2.3" {
		t.Fatalf("unexpected /readyz body: %+v", readyBody)
	}
}

func TestOrdersLifecycleAndChaosInjection(t *testing.T) {
	srv := NewServer("1.0.0")
	handler := srv.Routes()

	createReq := httptest.NewRequest(http.MethodPost, "/api/orders", nil)
	createRec := httptest.NewRecorder()
	handler.ServeHTTP(createRec, createReq)
	if createRec.Code != http.StatusCreated {
		t.Fatalf("expected 201 on POST /api/orders, got %d", createRec.Code)
	}

	var created map[string]string
	if err := json.Unmarshal(createRec.Body.Bytes(), &created); err != nil {
		t.Fatalf("failed to decode create response: %v", err)
	}
	if created["order_id"] == "" {
		t.Fatalf("expected generated order_id")
	}

	getReq := httptest.NewRequest(http.MethodGet, "/api/orders/"+created["order_id"], nil)
	getRec := httptest.NewRecorder()
	handler.ServeHTTP(getRec, getReq)
	if getRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on GET /api/orders/{id}, got %d", getRec.Code)
	}
	if getRec.Header().Get("X-Served-By") != "microservice" {
		t.Fatalf("expected X-Served-By=microservice header")
	}

	chaosReq := httptest.NewRequest(http.MethodPost, "/api/orders", nil)
	chaosReq.Header.Set("X-Chaos-Fail", "true")
	chaosRec := httptest.NewRecorder()
	handler.ServeHTTP(chaosRec, chaosReq)
	if chaosRec.Code != http.StatusInternalServerError {
		t.Fatalf("expected 500 when X-Chaos-Fail=true, got %d", chaosRec.Code)
	}

	metricsReq := httptest.NewRequest(http.MethodGet, "/metrics", nil)
	metricsRec := httptest.NewRecorder()
	handler.ServeHTTP(metricsRec, metricsReq)
	if metricsRec.Code != http.StatusOK {
		t.Fatalf("expected 200 on /metrics, got %d", metricsRec.Code)
	}
	body := metricsRec.Body.String()
	if !strings.Contains(body, "http_requests_total") || !strings.Contains(body, `status="500"`) {
		t.Fatalf("expected prometheus counter with 500 status in /metrics, got:\n%s", body)
	}
}
