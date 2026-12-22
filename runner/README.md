# runner — sandboxed one-shot bench harness (web / three.js / 3D / video). Formerly `arena`.

Same harness idea as `../pelican` but every run is **sandboxed** with bubblewrap
(`sandbox.sh`, no Docker, no images, ~0 MB/run): host `/usr` `/snap` `/opt` read-only, `/work`
= empty dir + the task's `assets/` is the only writable path, private `/tmp` and
HOME, no `/home`, own PID namespace, env cleared. Models can't see each other's
files, the host user's files, or earlier runs. Key via env (never argv); one
account runs every model in parallel (`--isolated` = todo-scoped mayfly bridge). Host tools are reused (blender, google-chrome, ffmpeg,
bun, node) — install what a task needs on the host. GPU is passed through
(`/dev/dri`, `/dev/nvidia*`): Cycles OPTIX/CUDA and EEVEE work in the sandbox.
The mayfly bridge runs bash in `$TMPDIR/todoforai`, so that path is bound to `/work` too.

Agent-side isolation is `todoforai-cli --isolated` (bridge `--mayfly <todoId>`):
the todo sees only this one ephemeral bridge — no cloud VM, no other devices.

Each run has its own network namespace (`pasta`): `localhost` is private, outbound internet works.
Before 2026-12-22 parallel runs shared the host's localhost and sometimes saw each other's pages.

One-time on Ubuntu 24.04 (unprivileged userns is blocked by AppArmor):
```bash
sudo apt install passt   # pasta
sudo cp apparmor-bwrap /etc/apparmor.d/bwrap && sudo apparmor_parser -r /etc/apparmor.d/bwrap
./sandbox.sh /tmp -- ls /   # must work without "setting up uid map: Permission denied"
```

```
tasks/<task>/prompt.txt     the one-shot prompt (identical for every model)
tasks/<task>/assets/        copied into /work before the run (reference images…)
tasks/<task>/task.env       TIMEOUT=…  (optional)
tasks/<task>/collect.sh     post-run: rasterize / record output (runs in the sandbox too)
runs/<task>/<ts>/<model>/   work/ (= sandbox /work), agent.log (timestamped stream),
                            timeline/ (every saved version of the outputs, record.sh),
                            timelapse.mp4 (timeline rasterized + labelled), meta.json
```

Tasks: `pelican`, `device-svg`, `web-animated`, `game-3d`, `3d-bench/island`
(reference-image match, from `api-apps/blender-api/demo`), `3d-bench/pizza`
(Breaking Bad pizza-throw scene from a reference gif, animated),
`svg-pizza` (same scene as animated SMIL/CSS SVG), `promo-gsap`
(30 s TODO for AI promo in GSAP, cut to a Suno track via `beats.json`).

```bash
(cd rec && bun install)        # once: playwright-core (uses host google-chrome)
./run.sh pelican               # default models, sequential
./run.sh game-3d -p 3 openai:openai/gpt-6-sol anthropic:anthropic/claude-opus-5
```

Model policy: **no Kimi K3** (10× price on OpenCode Go, it drained the Go plan). Opus 5.5 /
Opus 5 / Sonnet 5.5 run at `(medium)` (high burns the output budget), everything else `(high)`.
No Gemini. DeepSeek only on public benchmarks (the native provider trains on data).

Recording — no X/Xvfb, no screen grabbing:
- `record.sh` (inotify) keeps every saved artifact version in `timeline/`;
  `timelapse.sh` → `rec/timelapse.ts` renders them (headless Chrome) into a labelled mp4.
- Web/game outputs: `rec/rec.ts` = Playwright + CDP `Page.startScreencast` → system
  ffmpeg (scripted scroll; games are only watched idle for now, `game` script exists); page errors → `*.errors.txt`.
- GSAP videos: `rec/frames.ts` pauses `window.tl`, seeks each frame, screenshots →
  ffmpeg + music. Deterministic, no real-time jank. Music/beats: `tools/beats.py`
  (librosa; Suno track via `tfa-music generate … --instrumental`).
- `agent.log` has the timestamped tool stream; the todo itself (`todofor.ai/t/<id>` in agent.log, or
`GET /api/v1/todos/<id>/messages`) is the full replay for a Remotion cut later.

Agent config: `arena` (`--isolated --agent arena`; one per dev account): `app` permissions (bash+read+webfetch), thinkingLevel medium, sysmsg "Your working directory is /work. Save all output files directly in /work."
Blender tasks are **headless** (`blender -b --python`) — not the `blender-mcp`
route the product uses; that needs one GUI Blender and can't be isolated per model. Judging is subjective ranking like pelican; write `RESULTS_<task>.md`.
