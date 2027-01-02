#!/usr/bin/env bash
# Register each gesture directly to the last frame of the boutique reveal.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
out=${OUT_DIR:-../../../landing/public/_l/ambient}
poster=../../../landing/public/_l/intro/reveal.webp
mkdir -p "$out"
${CXX:-g++} -Wall -Wextra -O3 -std=c++17 ambient.cpp -o "$work/ambient"
texture() {
    ffmpeg -v error -i "$1" -vf "$2" -pix_fmt rgb24 -f rawvideo -
}
render() {
    local name=$1 x=$2 y=$3 width=$4 height=$5
    local crop="crop=$width:$height:$x:$y"
    {
        texture "$poster" "$crop"
        if [[ $name == coat ]]; then
            texture plates/atelier.webp "scale=1672:940:flags=lanczos,$crop"
        elif [[ $name == counter ]]; then
            # Open palm in the call shot. Render the same wooden fingers at store scale.
            texture ../../../docs/landing/intro/05-the-call.png \
                "scale=1672:940:flags=lanczos,crop=208:168:576:408,pad=$width:$height:0:0"
        fi
    } | "$work/ambient" "$name" "$width" "$height" | \
        ffmpeg -v error -y -f rawvideo -pix_fmt rgb24 -s "${width}x${height}" -r 30 -i - \
        -an -vf scale=out_color_matrix=bt709 -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
        -pix_fmt yuv420p -c:v libx264 -preset slow -crf 15 -movflags +faststart "$work/$name.mp4"
    mv "$work/$name.mp4" "$out/$name.mp4"
}
if [[ $# -eq 0 ]]; then set -- counter coat mirror; fi
for name in "$@"; do
    case "$name" in
        counter) render counter 1088 272 384 320 ;;
        coat) render coat 832 232 256 320 ;;
        mirror) render mirror 288 160 208 336 ;;
        *) echo "Unknown gesture $name" >&2; exit 1 ;;
    esac
done
