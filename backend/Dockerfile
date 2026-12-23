FROM golang:1.26-alpine AS builder
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -o /out/qgram-server ./cmd/server

FROM alpine:3.21
RUN adduser -D -u 10001 qgram && mkdir -p /data && chown -R qgram:qgram /data
USER qgram
COPY --from=builder /out/qgram-server /usr/local/bin/qgram-server
ENV PORT=8080 DATA_DIR=/data
EXPOSE 8080
ENTRYPOINT ["/usr/local/bin/qgram-server"]
