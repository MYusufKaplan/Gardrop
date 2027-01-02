#!/usr/bin/env bash
# Art shared by all locales. Same high-resolution masters as the performances.
set -eu -o pipefail
cd "$(dirname "$0")"
out=${OUT_DIR:-../../../landing/public/_l/intro}
mkdir -p "$out" "$out/../fonts"
encode() {
  ffmpeg -loglevel error -y -i "$1" -vf "$2" -frames:v 1 -c:v libwebp \
      -quality "${4:-86}" -compression_level 6 "$out/$3.webp"
}
encode plates/bed.webp 'crop=786:906:736:20,scale=584:-2:flags=lanczos' capture
encode plates/rail.webp 'crop=760:834:140:80' rail
encode plates/owned.webp 'scale=648:324:flags=lanczos' owned
encode plates/pointer.webp "scale=672:672:flags=lanczos" pointer 88
encode ../../../docs/landing/intro/05-the-call.png 'crop=480:480:1146:14,scale=256:-2' su
# The turntable plate has unequal gutters. Centre each mannequin individually.
for view in 0 1 2 3; do
    left=(61 437 839 1219)
    encode plates/look.webp "crop=400:940:${left[$view]}:0" "look-$view" 89
done
ffmpeg -v error -y -i ../../../assets/branding/ruella_monogram.png -vf scale=128:128 "$out/../icon.png"
python3 fonts.py "$out/../fonts"
