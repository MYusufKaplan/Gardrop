# Ruella — Build & Run (Web + Go Backend)
# Kullanım: make up

PROJECT_ID=ruella-prod
REGION=europe-west1
SERVICE=ruella-api
IMAGE=$(REGION)-docker.pkg.dev/$(PROJECT_ID)/ruella/server:latest
BUCKET=ruella-media-prod
FIREBASE_WEB_CONFIG={"apiKey":"AIzaSyAFtHlL2DaXKyxB7H65G9GsjDaLf5h2MNM","authDomain":"ruella-prod.firebaseapp.com","projectId":"ruella-prod","storageBucket":"ruella-prod.firebasestorage.app","messagingSenderId":"48930937076","appId":"1:48930937076:web:eaaa0d9054c6007b2766a1"}
LEGACY_OWNER_MAP=
ADMIN_USERS=IiwHRHmA4hZzKnlxrbSCzBOXimF2

.PHONY: all up down server web deps analyze clean deploy build-image push-image

## === Cloud Run Deploy ===

## Docker image build (Cloud Run)
build-image:
	docker build -f Dockerfile.cloudrun -t $(IMAGE) .

## Push image to Artifact Registry
push-image:
	docker push $(IMAGE)

## Deploy to Cloud Run
deploy: build-image push-image
	gcloud run deploy $(SERVICE) \
		--project=$(PROJECT_ID) \
		--region=$(REGION) \
		--image=$(IMAGE) \
		--execution-environment=gen2 \
		--cpu=1 --memory=512Mi \
		--min-instances=0 --max-instances=1 \
		--cpu-throttling \
		--port=8080 \
		--add-volume=name=gcs,type=cloud-storage,bucket=$(BUCKET) \
		--add-volume-mount=volume=gcs,mount-path=/app/gcs \
		--labels="app=ruella" \
		--set-env-vars='^|^AUTH_MODE=firebase|FIREBASE_PROJECT_ID=$(PROJECT_ID)|UPLOADS_DIR=/app/gcs/uploads|DB_PATH=/app/gcs/gardrop.db|WEB_DIR=/app/web|GEMINI_MODEL=gemini-3.5-flash-lite|VERTEX_PROJECT=$(PROJECT_ID)|VERTEX_LOCATION=global|ADMIN_USERS=$(ADMIN_USERS)|LEGACY_OWNER_MAP=$(LEGACY_OWNER_MAP)|FIREBASE_WEB_CONFIG=$(FIREBASE_WEB_CONFIG)' \
		--service-account=ruella-sa@$(PROJECT_ID).iam.gserviceaccount.com \
		--allow-unauthenticated

## === Local Dev ===

## Docker ile her şeyi başlat
up:
	docker compose up --build -d

## Docker'ı durdur
down:
	docker compose down

## Yeniden başlat
restart:
	docker compose down
	docker compose up --build -d

## Docker loglarını göster
logs:
	docker compose logs -f

## Sadece Go sunucuyu yerel olarak çalıştır
server:
	cd server && go run ./cmd/server

## Flutter web build
web:
	flutter build web

## Bağımlılıkları indir
deps:
	flutter pub get
	cd server && go mod tidy

## Statik analiz
analyze:
	flutter analyze

## Temizle
clean:
	flutter clean
	flutter pub get
	cd server && rm -f gardrop-server

## Test verisi yükle
seed:
	./scripts/seed.sh http://localhost:10180

## Test verisini sil
seed-clear:
	./scripts/seed-clear.sh http://localhost:10180

## Go sunucuyu derle
server-build:
	cd server && go build -o gardrop-server ./cmd/server
