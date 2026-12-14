# AGENTS.md — benchmarks/

Benchmarking runs on the **Windows machine** (WSL/Ubuntu), not in the cloud.
Docker images from runs fill `/` (92G) — check `docker system df`, `docker image prune -a`
when it grows.

- `terminal-bench/` — main effort: Harbor adapter (`todoforai_tbench`) on
  `terminal-bench/terminal-bench-2` (use **2.1**; 2.0 has 28 broken tasks).
- `adapter/` + `online-mind2web/` — web-agent bench. `common/`, `results/` — shared.

## Before any sweep
Read `terminal-bench/LESSONS.md` — every rule there cost real hours. The big ones:
- Verify the **served** model (`scripts/check_tiers.sh`, `scripts/verify_model.sh <job>`);
  hobby tier silently clamps to Sonnet.
- Pause with `touch terminal-bench/jobs/STOP` — **never kill the runner**; the batch
  finishes and prints the resume command. A running bash holds the OLD script text.
- Stopping ≠ deleting: `stop_run.sh` only stops. Never `rm -rf` a job prefix.
- Coordinate backend deploys: a deploy closes edge sockets and zeroes in-flight trials;
  `progress.sh` flags them (R). Infra zeroes get reruns, real zeroes don't.
- Retry infra only (`ApiError`, `NetworkConnectionError`), never `AgentTimeoutError`.
- `docker network prune -f` between batches; leaked networks kill later trials.
- Job dirs must be self-describing: `--job-name <model>__<timestamp>`.
- CRLF from Windows checkouts breaks every script (`sed -i 's/\r$//'`; see
  `.gitattributes`). `sed -i` on a running script creates a new inode.

## Models
Default set (high where supported): Opus 5.5, Sonnet 5.5, GPT-6.1 Sol, GPT-6 Sol, GPT-6 Luna,
GPT-6 Astra, Grok 4.7, MiMo v2.6 Pro. **Never run Kimi K3**: 10× price on OpenCode Go, it
burned the package quota (2026-10-09). No Gemini. DeepSeek only for public benchmarks.

## Running
```bash
cd terminal-bench
./run_single.sh <task-id>                   # one task, validates creds first
scripts/run_batches.sh P B C [start-batch]  # sweep; resume with the printed cmd
scripts/progress.sh                         # infra damage vs real fails
scripts/failed_tasks.sh                     # rerun candidates
```
Key: ONE account runs every trial (`--isolated` mayfly bridges are todo-scoped):
`TODOFORAI_API_KEY` or first line of `dev_api_keys.txt` (`<key> <email>`, header
`x-api-key`). Its `app` agent is the bench config. Never commit keys or run artifacts
(`runs/`, `logs/`, `*.json` are gitignored).

Prompt size: per-call cost is `runMeta.extras.contextTokens` on the first assistant
message (`GET /api/v1/todos/<id>/messages`). Exact sysmsg + tool schemas:
`TODOFORAI_DEBUG_SECRET=<backend SECRET_DEBUG_MODE_ADMIN, vault secrets/todoforai-debug-dump>
todoforai-cli --debug-dump ...` → `systemPrompt`/`toolSchemas` fields on that message.

Prompt/tool-schema experiments without a deploy: `promptOverrides` on the bench agent
(account needs `developerMode`, else 403). Applied agent-side right before every LLM call,
on top of the rendered prompt; `{{orig}}` = original text, `{}` clears.
```bash
curl -X PUT -H "x-api-key: $KEY" -H 'content-type: application/json' \
  https://api.todofor.ai/api/v1/agents/<id>/settings -d '{"agentSettingsId":"<id>","updates":{
  "promptOverrides":{"sysmsg":"{{orig}}\n\nExtra rule","tools.bash.description":"...",
                     "tools.bash.params.cmd":"{{orig}} ..."}}}'
```

## Reporting
Final score = sweep result overridden by rerun where one exists. Cost from the billing
ledger (`scripts/run_tokens.mjs`) at published rates, last attempt per task only.
Write to `RESULTS_<run>.md`, append durable gotchas to `LESSONS.md`.
