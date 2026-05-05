# Gardırop — Build & Run
# Kullanım: make run

SIMULATOR_NAME = iPhone 17 Pro

# Fiziksel cihaza yüklemek için:
# make device-run
DEVICE_ID = $(shell flutter devices | grep "iPhone" | grep -v "Simulator" | head -1 | grep -oE '[a-f0-9\-]{20,}')
SIMULATOR_ID = $(shell xcrun simctl list devices available | grep "$(SIMULATOR_NAME)" | head -1 | grep -oE '[0-9A-F\-]{36}')

.PHONY: all run build boot install clean devices

## Tam akış: derle, emülatörü aç, kur ve çalıştır
all: run

## Emülatörü aç, eski uygulamayı sil, yeniden derle ve çalıştır
run: boot
	xcrun simctl terminate $(SIMULATOR_ID) com.example.gardrop 2>/dev/null || true
	xcrun simctl uninstall $(SIMULATOR_ID) com.example.gardrop 2>/dev/null || true
	flutter run --device-id $(SIMULATOR_ID)

## Sadece derle (release)
build:
	flutter build ios --debug --no-codesign

## Emülatörü başlat (zaten açıksa atlar)
boot:
	open -a Simulator
	xcrun simctl boot $(SIMULATOR_ID) 2>/dev/null || true
	@echo "Simülatör başlatılıyor: $(SIMULATOR_NAME) ($(SIMULATOR_ID))"
	@xcrun simctl bootstatus $(SIMULATOR_ID) -b

## Bağımlılıkları indir
deps:
	flutter pub get

## Statik analiz
analyze:
	flutter analyze

## Temizle
clean:
	flutter clean
	flutter pub get

## Fiziksel cihazda çalıştır (USB ile bağlı iPhone 13)
device-run:
	flutter run --device-id $(DEVICE_ID)

## Fiziksel cihaz için release build
device-release:
	flutter run --release --device-id $(DEVICE_ID)

## Mevcut simülatörleri listele
devices:
	flutter devices
