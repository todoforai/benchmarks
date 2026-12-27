#!/usr/bin/env bash
# VideoBench collect: validate /work/final.mp4 (resolution, fps, duration, audio, loudness),
# capture shot.png + 3x3 contact_sheet.jpg, and write qualification + video metadata to meta.json.
set -euo pipefail
# Other video tasks reuse this script with their own length range and hero frame.
MIN_S=${MIN_S:-30} MAX_S=${MAX_S:-141} NEED_AUDIO=${NEED_AUDIO:-true}
d=$1
W="$d/work"

# Locate final.mp4 (fallback: largest non-preview mp4 in /work)
vid="$W/final.mp4"
fallback=""
if [ ! -s "$vid" ]; then
  cand=$(find "$W" -maxdepth 2 -type f -name '*.mp4' ! -path "$W/ref/*" ! -name 'preview.mp4' ! -name 'timelapse.mp4' -printf '%s %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2- || true)
  if [ -n "$cand" ] && [ -s "$cand" ]; then
    vid="$cand"
    fallback=$(basename "$cand")
  fi
fi

if [ ! -s "$vid" ]; then
  echo "   NO final.mp4"
  jq '. + {qualified:false, reason:"no final.mp4"}' "$d/meta.json" >"$d/m.tmp" && mv "$d/m.tmp" "$d/meta.json"
  exit 0
fi

# Probe video + audio streams
probe=$(ffprobe -v error -print_format json -show_format -show_streams "$vid" 2>/dev/null || echo '{}')
width=$(echo "$probe" | jq -r '[.streams[] | select(.codec_type=="video")][0].width // 0')
height=$(echo "$probe" | jq -r '[.streams[] | select(.codec_type=="video")][0].height // 0')
r_fps=$(echo "$probe" | jq -r '[.streams[] | select(.codec_type=="video")][0].avg_frame_rate // "0/1"')
fps=$(awk -v r="$r_fps" 'BEGIN{split(r,a,"/"); printf "%.2f", (a[2]+0>0 ? a[1]/a[2] : 0)}')
dur=$(echo "$probe" | jq -r '(.format.duration // "0") | tonumber')
has_audio=$(echo "$probe" | jq -r '[.streams[] | select(.codec_type=="audio")] | length > 0')
size_mb=$(awk -v b="$(stat -Lc %s "$vid")" 'BEGIN{printf "%.2f", b/1048576}')

# Loudness (LUFS / true peak) if audio present
lufs="null"; peak="null"
if [ "$has_audio" = "true" ]; then
  eb=$(ffmpeg -hide_banner -nostats -i "$vid" -af ebur128=peak=true -f null - 2>&1 || true)
  lv=$(echo "$eb" | awk '/Integrated loudness:/{f=1} f && /I:/{print $2; exit}')
  pv=$(echo "$eb" | awk '/True peak:/{f=1} f && /Peak:/{print $2; exit}')
  [[ "$lv" =~ ^-?[0-9.]+$ ]] && lufs="$lv"
  [[ "$pv" =~ ^-?[0-9.]+$ ]] && peak="$pv"
fi

# Qualification checks
q=true; reasons=()
[ "$width" -ge 1280 ] && [ "$height" -ge 720 ] || { q=false; reasons+=("bad resolution ${width}x${height}"); }
awk -v d="$dur" -v a="$MIN_S" -v b="$MAX_S" 'BEGIN{exit !(d >= a && d <= b)}' || { q=false; reasons+=("duration $(printf "%.1f" "$dur")s out of ${MIN_S}-${MAX_S}s"); }
[ "$has_audio" = "true" ] || [ "$NEED_AUDIO" = false ] || { q=false; reasons+=("no audio stream"); }
[ -n "$fallback" ] && reasons+=("fallback:$fallback")

# Hero frame (around drop 74s if long enough, else 50%) + 3x3 contact sheet
hero_t=${HERO_S:-$(awk -v d="$dur" 'BEGIN{t=(d>78 ? 75 : d*0.5); printf "%.2f", t}')}
ffmpeg -y -loglevel error -ss "$hero_t" -i "$vid" -frames:v 1 "$W/shot.png" 2>/dev/null || true
[ -s "$W/shot.png" ] || { q=false; reasons+=("failed to extract frame"); }

# 3x3 contact sheet at 10%..90%
tmp=$(mktemp -d)
for i in 1 2 3 4 5 6 7 8 9; do
  ts=$(awk -v d="$dur" -v i="$i" 'BEGIN{printf "%.2f", d * i / 10.0}')
  ffmpeg -y -loglevel error -ss "$ts" -i "$vid" -frames:v 1 -vf "scale=640:360:force_original_aspect_ratio=decrease,pad=640:360:(ow-iw)/2:(oh-ih)/2" "$tmp/f$i.png" 2>/dev/null || true
done
if [ "$(ls "$tmp"/f*.png 2>/dev/null | wc -l)" -eq 9 ]; then
  ffmpeg -y -loglevel error -i "$tmp/f%d.png" -filter_complex "tile=3x3" -q:v 3 "$W/contact_sheet.jpg" 2>/dev/null || true
fi
rm -rf "$tmp"

# Link preview.mp4 -> final.mp4 for export.sh compatibility
[ -e "$W/preview.mp4" ] || ln -s "$(basename "$vid")" "$W/preview.mp4"

reason=$(IFS='; '; echo "${reasons[*]:-}")
jq --argjson q "$q" --arg r "$reason" \
   --argjson w "$width" --argjson h "$height" --argjson fps "$fps" \
   --argjson dur "$dur" --argjson mb "$size_mb" --argjson audio "$has_audio" \
   --argjson lufs "$lufs" --argjson peak "$peak" \
   '. + {qualified:$q, reason:(if $r == "" then null else $r end), video:{width:$w, height:$h, fps:$fps, duration:($dur*100|round/100), size_mb:$mb, audio:$audio, lufs:$lufs, peak_dbtp:$peak}}' \
   "$d/meta.json" >"$d/m.tmp" && mv "$d/m.tmp" "$d/meta.json"
echo "   qualified=$q ${width}x${height}@${fps}fps ${dur}s ${size_mb}MB lufs=${lufs} ${reason:+($reason)}"
