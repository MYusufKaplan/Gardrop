# Stage 1: Build Flutter web
FROM ghcr.io/cirruslabs/flutter:3.41.5 AS flutter-builder

WORKDIR /app
COPY pubspec.yaml pubspec.lock* ./
# The web build uses the same origin for /api and never bundles local secrets.
RUN printf "API_URL=\n" > .env
RUN flutter pub get

COPY lib/ lib/
COPY assets/ assets/
COPY web/ web/
COPY l10n.yaml ./
RUN flutter build web --release --base-href /app/

# Public landing and isolated static resources
FROM node:22-alpine AS landing-builder
WORKDIR /landing
COPY landing/package.json landing/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY landing/ ./
RUN npm run build

# Build Go server
FROM golang:1.22-alpine AS go-builder

WORKDIR /app

COPY server/go.mod server/go.sum ./
RUN go mod download

COPY server/ .
RUN CGO_ENABLED=0 go build -o gardrop-server ./cmd/server

# Final image
FROM alpine:3.20

RUN apk add --no-cache ca-certificates

WORKDIR /app

COPY --from=go-builder /app/gardrop-server .
COPY --from=flutter-builder /app/build/web ./web/
COPY site/ ./site/
COPY --from=landing-builder /landing/dist ./landing/
ENV LANDING_DIR=/app/landing

RUN mkdir -p /app/uploads /app/data

EXPOSE 10080

CMD ["./gardrop-server"]
