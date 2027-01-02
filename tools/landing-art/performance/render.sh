#!/usr/bin/env bash
# Run from anywhere. No network, AI service or browser needed at render time.
set -eu -o pipefail
cd "$(dirname "$0")"
ref=../../../docs/landing/intro
out=../../../landing/public/_l/intro
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
: "${FPS:=60}"
: "${CRF:=18}"
[[ -z "${OUT_DIR:-}" ]] || out=$OUT_DIR
mkdir -p "$out"
${CXX:-g++} -Wall -Wextra -O3 -std=c++17 -fopenmp film.cpp -o "$work/film"
texture() {
    ffmpeg -v error -i "$1" -vf "scale=$2:flags=lanczos" -pix_fmt rgb24 -f rawvideo -
}
render() {
    local name="$1" photo="$2" plate="$3" ms="$4" cover="$5" w=1672 h=940
    if [[ $# -gt 5 ]]; then w=$6; h=$7; fi
    echo "Acting $name at ${FPS} fps"
    {
        local size=1672:940
        if [[ "$name" == "chair-tall" ]]; then size=940:1672; fi
        texture "$ref/$photo.png" "$size"
        texture "plates/$plate.webp" "$w:$h"
        if [[ "$name" == "snap-tall" ]]; then texture plates/bed.webp 1672:940; fi
    } | "$work/film" "$name" $((ms*FPS/1000)) "$FPS" | \
      ffmpeg -v error -y -f rawvideo -pix_fmt rgb24 -s "${w}x${h}" -r "$FPS" -i - \
        -an -vf scale=out_color_matrix=bt709 -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
        -pix_fmt yuv420p -c:v libx264 -preset medium -crf "$CRF" -g "$((FPS*6))" -threads 6 \
        -movflags +faststart "$work/$name.mp4"
    ffmpeg -v error -y -ss "$cover" -i "$work/$name.mp4" -frames:v 1 \
        -c:v libwebp -quality 84 "$out/$name.webp"
    mv "$work/$name.mp4" "$out/$name.mp4"
}
if [[ $# -eq 0 ]]; then set -- chair chair-tall snap snap-tall closet closet-tall call scan scan-tall decision decision-tall reveal; fi
for name in "$@"; do
    case "$name" in
        chair) render chair 01-the-chair room 3000 0 ;;
        chair-tall) render chair-tall 01-the-chair-portrait room-tall 3000 0 940 1672 ;;
        snap) render snap 02-the-snap bed 3500 1.76 ;;
        snap-tall) render snap-tall 02-the-snap bed-tall 3500 1.76 940 1672 ;;
        closet) render closet 03-the-closet closet 4000 0.84 ;;
        closet-tall) render closet-tall 03-the-closet closet-tall 4000 0.84 940 1672 ;;
        call) render call 05-the-call call 3500 0.95 ;;
        scan) render scan 06-the-black-blazer rail 2500 1.34 ;;
        scan-tall) render scan-tall 06-the-black-blazer rail-tall 2500 1.34 940 1672 ;;
        decision) render decision 07-the-swap checkout 2000 1.32 ;;
        decision-tall) render decision-tall 07-the-swap rail-tall 2000 1.32 940 1672 ;;
        reveal) render reveal 08-the-reveal atelier 3500 3.45 ;;
        *) echo "No such shot $name" >&2; exit 1 ;;
    esac
done
