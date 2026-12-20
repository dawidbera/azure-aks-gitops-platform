FROM golang:1.22-alpine AS builder

WORKDIR /src
COPY go.mod ./
COPY main.go ./
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/orders-microservice .

FROM gcr.io/distroless/static-debian12:nonroot

WORKDIR /app
COPY --from=builder /out/orders-microservice /app/orders-microservice

USER 65532:65532
EXPOSE 8080

ENTRYPOINT ["/app/orders-microservice"]
