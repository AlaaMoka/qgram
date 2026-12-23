package main

import (
	"context"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"qgram/backend/internal/api"
	"qgram/backend/internal/media"
	"qgram/backend/internal/store"
)

func main() {
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	dataDir := os.Getenv("DATA_DIR")
	if dataDir == "" {
		dataDir = "./data"
	}

	st, err := store.NewStore(dataDir)
	if err != nil {
		log.Fatalf("init store: %v", err)
	}
	mm, err := media.NewManager(dataDir + "/media")
	if err != nil {
		log.Fatalf("init media manager: %v", err)
	}
	srv := api.NewServer(st, mm)

	httpServer := &http.Server{
		Addr:              ":" + port,
		Handler:           srv.Handler(),
		ReadHeaderTimeout: 10 * time.Second,
	}

	go func() {
		log.Printf("🚀 QGram Go Backend listening on http://localhost:%s (WebSocket /ws)", port)
		log.Printf("🛡️  Crypto Suite active: Cloud + X25519 E2EE + FIPS 203 ML-KEM-768 PQXDH + ML-KEM-1024 Phantom Vault Cascade")
		if err := httpServer.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("server error: %v", err)
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)
	<-stop
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_ = httpServer.Shutdown(ctx)
	log.Println("QGram Backend stopped cleanly.")
}
