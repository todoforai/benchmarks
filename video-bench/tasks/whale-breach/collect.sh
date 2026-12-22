#!/usr/bin/env bash
# Shared video checks with this clip's length, then compare.mp4 = reference | output.
set -euo pipefail
here=$(dirname "$(readlink -f "$0")"); W="$1/work"
MIN_S=4 MAX_S=5.5 HERO_S=3.1 "$here/../intelligence-explosion/collect.sh" "$1"
[ -s "$W/preview.mp4" ] || exit 0
ffmpeg -nostdin -y -loglevel error -i "$here/assets/ref/whale.mp4" -i "$W/preview.mp4" -filter_complex \
  "[0:v]fps=24,scale=960:540[a];[1:v]fps=24,scale=960:540:force_original_aspect_ratio=decrease,pad=960:540:(ow-iw)/2:(oh-ih)/2[b];[a][b]hstack" \
  -map 1:a? -c:v libx264 -crf 20 -pix_fmt yuv420p -c:a aac -movflags +faststart "$1/compare.mp4"
