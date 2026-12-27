#!/usr/bin/env bash
# Shared video checks (10-15 s), then proof that the source made the film:
# rebuild src/, render one frame, SSIM against the same frame of the video -> meta.json .rebuild
set -euo pipefail
here=$(dirname "$(readlink -f "$0")"); d=$(readlink -f "$1"); W="$d/work"; N=120
# hero frame = the closing greeting
hero=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$W/final.mp4" 2>/dev/null | awk "{print \$1-0.7}" || true)
MIN_S=9.5 MAX_S=15.5 HERO_S=$hero "$here/../intelligence-explosion/collect.sh" "$d"
[ -s "$W/preview.mp4" ] || exit 0
built=false ssim=null
rm -f "$W/src/render" "$W/rebuild.ppm"
if (cd "$here/../../../runner" && ./sandbox.sh "$W" -- bash -c "cd /work/src && bash build.sh && timeout 1200 ./render $N /work/rebuild.ppm") >"$d/rebuild.log" 2>&1 </dev/null && [ -s "$W/rebuild.ppm" ]; then
  built=true
  s=$(ffmpeg -nostdin -hide_banner -i "$W/preview.mp4" -i "$W/rebuild.ppm" -filter_complex \
    "[0:v]select=eq(n\,$N),setpts=0,scale=960:540,format=yuv420p[a];[1:v]setpts=0,scale=960:540,format=yuv420p[b];[a][b]ssim" \
    -frames:v 1 -f null - 2>&1 | sed -n 's/.*All:\([0-9.]*\).*/\1/p' | tail -1 || true)
  [ -n "$s" ] && ssim=$s
fi
jq --argjson b $built --argjson s "$ssim" --argjson n $N '.rebuild={ok:$b, frame:$n, ssim:$s}' "$d/meta.json" >"$d/m.tmp" && mv "$d/m.tmp" "$d/meta.json"
echo "   rebuild ok=$built frame=$N ssim=$ssim"
