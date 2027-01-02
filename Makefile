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
BILLING_ENFORCEMENT?=shadow
DAILY_AI_BUDGET_USD?=25
UNLIMITED_USERS?=IiwHRHmA4hZzKnlxrbSCzBOXimF2,TDlVEhOrIMMxrsXvU7Nh0IIxC1b2
COMPLIMENTARY_PLUS_USERS?=
CLAIM_HASH_SALT?=
PLAY_PACKAGE_NAME?=app.ruella.mobile
PLAY_RTDN_PUSH_TOKEN?=
APPLE_BUNDLE_ID?=app.ruella.mobile
APPLE_IAP_KEY_ID?=9GA6HJJS27
APPLE_IAP_ISSUER_ID?=7b7cefed-56e0-4e63-b069-c89ea49b2407
BILLING_SYNC_SECRET?=
GA4_MEASUREMENT_ID?=

.PHONY: all up down server web deps analyze clean deploy build-image push-image play-internal play-beta play-release play-listing ios-testflight ios-release ios-listing

FASTLANE := $(shell which fastlane 2>/dev/null || echo $(HOME)/.local/share/gem/ruby/3.3.0/bin/fastlane)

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
		--set-env-vars='^|^AUTH_MODE=firebase|FIREBASE_PROJECT_ID=$(PROJECT_ID)|UPLOADS_DIR=/app/gcs/uploads|DB_PATH=/app/gcs/gardrop.db|WEB_DIR=/app/web|GEMINI_MODEL=gemini-3.5-flash-lite|VERTEX_PROJECT=$(PROJECT_ID)|VERTEX_LOCATION=global|ADMIN_USERS=$(ADMIN_USERS)|LEGACY_OWNER_MAP=$(LEGACY_OWNER_MAP)|FIREBASE_WEB_CONFIG=$(FIREBASE_WEB_CONFIG)|BILLING_ENFORCEMENT=$(BILLING_ENFORCEMENT)|DAILY_AI_BUDGET_USD=$(DAILY_AI_BUDGET_USD)|UNLIMITED_USERS=$(UNLIMITED_USERS)|COMPLIMENTARY_PLUS_USERS=$(COMPLIMENTARY_PLUS_USERS)|CLAIM_HASH_SALT=$(CLAIM_HASH_SALT)|PLAY_PACKAGE_NAME=$(PLAY_PACKAGE_NAME)|PLAY_RTDN_PUSH_TOKEN=$(PLAY_RTDN_PUSH_TOKEN)|APPLE_BUNDLE_ID=$(APPLE_BUNDLE_ID)|APPLE_IAP_KEY_ID=$(APPLE_IAP_KEY_ID)|APPLE_IAP_ISSUER_ID=$(APPLE_IAP_ISSUER_ID)|BILLING_SYNC_SECRET=$(BILLING_SYNC_SECRET)|GA4_MEASUREMENT_ID=$(GA4_MEASUREMENT_ID)' \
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
	cd server && LANDING_DIR=../landing/dist SITE_DIR=../site WEB_DIR=../build/web go run ./cmd/server

## Flutter web build
web:
	cd landing && npm ci --no-audit --no-fund && npm run build
	flutter build web --release --base-href /app/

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

## === Mobile Store Deploys (Fastlane) ===

play-internal:
	$(FASTLANE) android internal

play-beta:
	$(FASTLANE) android beta

play-release:
	$(FASTLANE) android release

play-listing:
	$(FASTLANE) android store_listing

ios-testflight:
	$(FASTLANE) ios beta

ios-release:
	$(FASTLANE) ios release

ios-listing:
	$(FASTLANE) ios store_listing
