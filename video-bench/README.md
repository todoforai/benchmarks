# VideoBench

Multi-model video generation benchmark run through `../runner/` (bubblewrap sandbox: isolated `/work`, no cross-model peeking, cost/turn tracking via `metrics.sh`, automated video validation via `collect.sh`).

## Tasks

### `intelligence-explosion`
- **Deliverable**: finished 1920×1080, 30 fps H.264+AAC video (`/work/final.mp4`, 60–140 s, deterministic frame-by-frame render) about I.J. Good's *Intelligence Explosion*.
- **Shared soundtrack**: `assets/music.mp3` (Suno V6 *"The Last Invention"*, 150.0 s, ~117.5 BPM, drop at `73.654 s`) + `assets/beats.json` (`bpm`, `drop`, `beats[]`, `downbeats[]`, `energy_10s[]`).
- **SFX**: models may use `tfa-sfx` (bills ~$0.01/clip to the bench account's TODOforAI credit) and mix sound effects cleanly over `music.mp3` via `ffmpeg`.
- **Collect (`collect.sh`)**: validates resolution, fps, 30–140 s duration, audio stream, integrated loudness (LUFS) & true peak (dBTP), and writes `shot.png` + a 3×3 `contact_sheet.jpg`.

## Run
```bash
cd runner
./run.sh video-bench/intelligence-explosion -p 3 \
  anthropic:anthropic/claude-opus-5.5 \
  openai:openai/gpt-6.2-astra \
  google-ai-studio:google/gemini-4-neon
```
