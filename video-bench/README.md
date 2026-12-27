# VideoBench

Multi-model video generation benchmark run through `../runner/` (bubblewrap sandbox: isolated `/work`, no cross-model peeking, cost/turn tracking via `metrics.sh`, automated video validation via `collect.sh`).

## Tasks

### `intelligence-explosion`
- **Deliverable**: finished 1920×1080, 30 fps H.264+AAC video (`/work/final.mp4`, 60–140 s, deterministic frame-by-frame render) about I.J. Good's *Intelligence Explosion*.
- **Shared soundtrack**: `assets/music.mp3` (Suno V6 *"The Last Invention"*, 150.0 s, ~117.5 BPM, drop at `73.654 s`) + `assets/beats.json` (`bpm`, `drop`, `beats[]`, `downbeats[]`, `energy_10s[]`).
- **SFX**: models may use `tfa-sfx` (bills ~$0.01/clip to the bench account's TODOforAI credit) and mix sound effects cleanly over `music.mp3` via `ffmpeg`.
- **Collect (`collect.sh`)**: validates resolution, fps, 30–140 s duration, audio stream, integrated loudness (LUFS) & true peak (dBTP), and writes `shot.png` + a 3×3 `contact_sheet.jpg`.

### `whale-breach`
- **Deliverable**: a code-only recreation of a 4.65 s humpback breach clip (1920x1080, 24 fps, synthesized sound).
- **Reference**: third-party clip, gitignored. Fetch it once before running:
  `uvx yt-dlp -o video-bench/tasks/whale-breach/assets/ref/whale.mp4 https://x.com/vikktorrrre/status/2131470452082033045`
- **Collect**: the checks above for 4-5.5 s, plus `compare.mp4` (reference | output).

### `christmas-tree`
- **Deliverable**: a 10-15 s Christmas film (1920x1080, 24 fps, synthesized sound effects, optional music) from a renderer the model writes itself; a tree and a closing "Boldog karácsonyt!" are the only content requirements. 4 h limit.
- **Collect**: the checks above for 9.5-15.5 s, plus `rebuild` in `meta.json`: the source is rebuilt, frame 120 rendered again and compared with the video (SSIM).

## Run
```bash
cd runner
./run.sh video-bench/intelligence-explosion -p 3 \
  anthropic:anthropic/claude-opus-5.5 \
  openai:openai/gpt-6.2-astra \
  google-ai-studio:google/gemini-4-neon
```
