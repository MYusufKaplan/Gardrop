# Stage 1: Build Flutter web
FROM ghcr.io/cirruslabs/flutter:3.41.5 AS flutter-builder

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
COPY .env .env
RUN flutter pub get

COPY lib/ lib/
COPY assets/ assets/
COPY web/ web/
RUN flutter build web --release

# Stage 2: Build Go server
FROM golang:1.22-alpine AS go-builder

WORKDIR /app

COPY server/go.mod server/go.sum ./
RUN go mod download

COPY server/ .
RUN CGO_ENABLED=0 go build -o gardrop-server ./cmd/server

# Stage 3: Final image
FROM alpine:3.20

RUN apk add --no-cache ca-certificates

WORKDIR /app

COPY --from=go-builder /app/gardrop-server .
COPY --from=flutter-builder /app/build/web ./web/

RUN mkdir -p /app/uploads /app/data

EXPOSE 10080

CMD ["./gardrop-server"]
