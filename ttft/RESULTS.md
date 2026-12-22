# TTFT benchmark — results log

Script: `ttft-check.mjs` (streams `/v1/messages` through the local CLIProxyAPI, measures first
thinking-or-text token = **any**, first answer token = **visible**). Every run appends raw samples
to `results.jsonl` (one line per model per run; fields: ts, host, prompt, runs, warmup, context,
note, label, model, anyMean, anyP50, visMean, samples, err). Add a `--note` saying why you ran it.

```bash
node benchmarks/ttft/ttft-check.mjs --runs 8 --warmup 2 --only "(none),(default)" --note "..."
jq -r 'select(.label=="haiku-4.5(none)") | [.ts, .anyMean] | @tsv' benchmarks/ttft/results.jsonl
```

Routes (all via `~/cliproxyapi/config.yaml`, host `hm`):
- Claude (haiku/sonnet/opus) — Claude OAuth pool
- `gpt-*-luna`, `gpt-6-sol` — Codex OAuth
- `glm-5.3`, `glm-5.3-flash`, `kimi-k3`, `deepseek-v4-pro`, `deepseek-v4.1-flash` — **OpenCode Go**
  subscription (`openai-compatibility` provider `opencode-go`, key `OPENCODE_API_KEY` from
  `agent/.env.production`, header `x-opencode-session` required)

Gotchas:
- Trivial prompt ⇒ no model actually thinks; level ordering on it is noise. OpenAI-side latency
  swings run-to-run (luna-5.6(none): 869ms on 2026-07-31, 2246ms on 2026-09-23).
- Opus 5.5 rejects `thinking.type.disabled` and `between_tools` → measured as `(default)` / `(low)`.
- Sonnet 5.5 rejects `disabled`; thinking off = `thinking: {type: "between_tools"}` (no thinking before
  the answer, only short updates between tool calls). `ttft-check.mjs` sends it as `sonnet-5.5(none)` via `offBody`.
- GLM 5.3 direct on OpenCode Go rejects disabled thinking, but `glm-5.3(none)` through the proxy works.
- Z.AI coding plan (`api.z.ai/api/coding/paas/v4`) serves glm-5.3 at ~2.2–2.5s TTFT — slow;
  Z.AI pay-as-you-go `paas/v4` has no balance. Cerebras has no GLM (only gpt-oss-120b, qwen-3.8-27b).
- After adding an `openai-compatibility` provider, hot reload logs "provider added" but models stay
  unroutable ("unknown provider") until `systemctl --user restart cliproxyapi`.

## History (pre-JSONL runs, aggregates only)

Prompt `Say "ok" and nothing else.`, 8 runs + 2 warmup unless noted. ms = mean any-token TTFT.

### 2026-07-31 — Luna 5.6 vs Haiku 4.5, all levels
| model | none | low | medium | high | xhigh | max |
|---|---|---|---|---|---|---|
| luna-5.6 | 869 | 1387 | 1280 | 1482 | 935 | 948 |
| haiku-4.5 | 962 | 1290 | 1351 | 1071 | 1449 | 1152 |

### 2026-09-23 — Luna 5.6 / Luna 6 / Sol 6 vs Haiku 4.5
| model | none | low | medium | high | xhigh | max |
|---|---|---|---|---|---|---|
| haiku-4.5 | **533** | 991 | 932 | 848 | 1000 | 869 |
| luna-5.6 | 2246 | 1481 | 1641 | 1379 | 1430 | 2210 |
| luna-6 | 1279 | 1599 | 1710 | 1404 | 1338 | 1683 |
| sol-6 | 1486 | 1650 | 1523 | 2195 | 2362 | 1922 |

### 2026-09-23 — no-thinking, Claude family vs OpenAI
| model | mean | p50 |
|---|---|---|
| haiku-4.5(none) | **516** | 504 |
| sonnet-4.5(none) | 906 | 851 |
| sonnet-5(none) | 1004 | 969 |
| opus-5(none) | 1125 | 1144 |
| luna-6(none) | 1218 | 962 |
| opus-5.5(default) | 1266 | 1267 |
| opus-5.5(low) | 1299 | 1291 |
| sonnet-4.6(none) | 1844 | 1595 |
| sol-6(none) | 2330 | 2205 |

### 2026-09-23 — GLM 5.3 direct (not via proxy, ad-hoc script), streaming chat/completions
| route | any mean | visible mean |
|---|---|---|
| OpenCode Go glm-5.3, default thinking | 577 | 1275 |
| OpenCode Go glm-5.3, reasoning_effort low | 944 (p50; mean 2881, one outlier) | same |
| OpenCode Go glm-5.3-flash, default | 930 | 1142 |
| Z.AI coding glm-5.3, thinking off | 2515 | 2515 |
| Z.AI coding glm-5.3, thinking on | 2241 | 2244 |

## JSONL runs (raw samples in `results.jsonl`)

### 2026-09-23 15:31 — first logged run, no-thinking across all providers incl. OpenCode Go
| model | mean | p50 | note |
|---|---|---|---|
| haiku-4.5(none) | **544** | 524 | |
| sonnet-4.6(none) | 971 | 963 | 1.6–1.8s in the two earlier runs today |
| sonnet-5(none) | 1024 | 1009 | |
| luna-6(none) | 1043 | 1089 | |
| opus-5(none) | 1128 | 1137 | |
| luna-5.6(none) | 1336 | 1018 | |
| opus-5.5(default) | 1338 | 1345 | |
| glm-5.3(low) | 1396 | 1413 | samples 616–2808ms, 4/8 under 720ms |
| kimi-k3(none) | 1563 | 1547 | |
| sol-6(none) | 1569 | 1550 | |
| gemini-3.8-flash(none) | 2221 | 2106 | |
| glm-5.3-flash(none) | 3054 | 3517 | |
| sonnet-4.5(none) | 8325 | 8283 | **account artifact**: every sample ~8.3s, pinned by session-affinity to `claude-marcellhavlik@todofor.ai`; 1.5s right after on another account. Rerun. |
| glm-5.3(none) | 14022 | 5863 | samples 818ms…49950ms — `(none)` on OpenCode Go is unreliable (upstream retries/queueing?); use `(low)` |

### 2026-09-23 16:00 — rerun of the two outliers, 15 runs + 2 warmup
| model | mean | p50 | samples (ms) |
|---|---|---|---|
| haiku-4.5(none) | **545** | 524 | 461–906, tight |
| glm-5.3(low) | 760 | 689 | 540–1576, 13/15 under 1s |
| glm-5.3(none) | 1027 | 724 | 575–2065, bimodal (~650 vs ~1.8s) |
| sonnet-4.5(none) | 1486 | 1092 | 850–3656, tail on account `havliktomi@` |

Conclusions:
- sonnet-4.5's 8.3s in the 15:31 run was the pinned `marcellhavlik@todofor.ai` account, not the model.
  Session-affinity pins a whole run to one account ⇒ one bad account skews a whole row.
- glm-5.3 via OpenCode Go is ~0.7s p50 — second only to haiku — but its tail is noisy
  (earlier run had 40–50s samples). `(low)` is both faster and steadier than `(none)`.

### 2026-09-23 16:30 — validation (`validate-streaming.mjs`): 150-word answer, interleaved, 6 runs
| target | any p50 | **visible p50** | total p50 | deltas | served model |
|---|---|---|---|---|---|
| haiku-4.5(none) | 621–763 | **621–763** | ~3.1s | ~93 | claude-haiku-4-5-20251001 |
| sonnet-5(none) | 660 | **660** | 4.6s | 84 | claude-sonnet-5 |
| glm-5.3(none) via proxy | 1371 | **1858** | 5.6s | 220 | glm-5.3 |
| glm-5.3(low) via proxy | 905 | **11263** | 12.8s | 1089 | glm-5.3 |
| glm-5.3 low, direct OpenCode Go | 1130 | **8554** | 10.1s | 936 | glm-5.3 |

- Streaming is real (total ≫ TTFT, 80–1000+ deltas) and the served model matches.
- **The `Say "ok"` numbers overstate GLM.** On a trivial prompt its thinking is a few tokens, so
  any ≈ visible ≈ 0.7s. On a real answer `(low)` thinks ~10s before the first visible word;
  `(none)` still emits some thinking (any ≠ visible) → ~1.9s visible. For user-facing latency
  compare **visible TTFT on a non-trivial prompt**.
- Proxy overhead vs direct OpenCode Go is not measurable at this n (proxy was not slower).

### 2026-09-23 17:00 — long prompt, all models (`--prompt "Write exactly 150 words about the history of bridges. No preamble."`), 8 runs
Ranked by **visible p50** (first answer word — what the user waits for). ms.

| model | visible p50 | visible mean | any p50 | total | note |
|---|---|---|---|---|---|
| haiku-4.5(none) | **502** | 512 | 502 | 3.2s | tight 471–636 |
| sonnet-5(none) | **593** | 599 | 593 | 4.4s | tight 575–626 |
| glm-5.3(none) | 1031 | 2630 | 976 | 5.9s | one 13.6s sample |
| glm-5.3(low) | 1060 | 1254 | 835 | 4.4s | this run all short; see bimodal note |
| opus-5(none) | 1106 | 1120 | 1106 | 7.3s | |
| sonnet-4.5(none) | 1126 | 1544 | 1126 | 7.0s | one 5s sample |
| luna-6(none) | 1343 | 1275 | 1343 | 8.7s | |
| sonnet-4.6(none) | 1530 | 1555 | 1530 | 6.4s | |
| kimi-k3(none) | 1760 | 4019 | 1188 | 6.3s | 3/8 samples 6–12s (thinks anyway) |
| sol-6(none) | 2499 | 3815 | 2499 | 9.7s | one 11.6s sample |
| glm-5.3-flash(none) | 4945 | 7167 | 4934 | 12.0s | |
| opus-5.5(default) | 11492 | 11225 | 1271 | 13.5s | adaptive thinking ~10s on every request |
| luna-5.6(none) | 13859 | 12439 | 13859 | 16.1s | proxy logs "budget zero not allowed" → reasoning not disabled, hidden (not streamed) |
| gemini-3.8-flash(none) | 18007 | 18476 | 18007 | 20.6s | `-high` variant, hidden reasoning |

**GLM-5.3 thinking is bimodal** (`glm-thinking-variance.mjs`, 16 requests, `(low)`): thinking is
either ~40 chars (visible 0.7–2s) or ~3000 chars (visible 8–17s), ~1/3 of requests long. Not caused
by user-agent or session id. The 16:30 validation happened to hit mostly long ones (p50 11s), this
run mostly short (p50 1.06s). Real expectation for GLM: ~1s typical, ~10s on a third of requests.

Takeaways: on a real answer only haiku-4.5 and sonnet-5 are consistently ~0.5–0.6s. Opus 5.5,
luna-5.6 and gemini-3.8-flash-high spend 10–18s thinking before the first word even when asked
for no thinking. For latency-critical paths: haiku-4.5, then sonnet-5.

### Same long-prompt run — reliability & speed stats (`tail -14 results.jsonl | node stats.cjs`)
Sorted by worst sample. CV = stddev/mean of visible TTFT. gen = total − visible (time to stream
~150 words). n=8, so "worst" is one sample; p50 here is lower-median (ttft-check prints upper).

| model | vis p50 | worst | CV% | <1s | <2s | gen p50 | total p50 |
|---|---|---|---|---|---|---|---|
| sonnet-5(none) | 588 | **626** | **3** | 8/8 | 8/8 | 3795 | 4379 |
| haiku-4.5(none) | **495** | 636 | 10 | 8/8 | 8/8 | 2615 | **3119** |
| opus-5(none) | 1064 | 1446 | 13 | 3/8 | 8/8 | 6247 | 7244 |
| luna-6(none) | 1217 | 1563 | 16 | 0/8 | 8/8 | 7238 | 8681 |
| sonnet-4.6(none) | 1488 | 2018 | 20 | 0/8 | 7/8 | 4751 | 6037 |
| glm-5.3(low) | 922 | 2497 | 50 | 4/8 | 6/8 | 3074 | 4116 |
| sonnet-4.5(none) | 1058 | 4953 | 84 | 1/8 | 7/8 | 5339 | 6476 |
| sol-6(none) | 2266 | 11563 | 82 | 0/8 | 2/8 | 6027 | 8908 |
| opus-5.5(default) | 10928 | 12073 | 6 | 0/8 | 0/8 | 2211 | 13139 |
| kimi-k3(none) | 1396 | 12263 | 96 | 0/8 | 5/8 | 2480 | 4477 |
| glm-5.3(none) | 772 | 13626 | 159 | 4/8 | 7/8 | 3134 | 4159 |
| luna-5.6(none) | 12408 | 17555 | 28 | 0/8 | 0/8 | 3629 | 16104 |
| glm-5.3-flash(none) | 4917 | 22789 | 82 | 0/8 | 0/8 | 4912 | 10226 |
| gemini-3.8-flash(none) | 18004 | 29930 | 27 | 0/8 | 0/8 | 764 | 18502 |

- Only haiku-4.5 and sonnet-5 were under 1s on every request; both also have the lowest CV.
- Full answer: haiku fastest (3.1s); GLM/kimi generate fast (~2.5–3s) but their thinking tail makes
  first-word latency unpredictable. luna-6 and opus-5 generate slowly (6–7s for 150 words).
- gen p50 ≠ throughput: gemini's 764ms means text arrives in one burst after hidden reasoning.

## TTFT ≠ JARVIS turn latency (2026-09-23)
`frontend/jarvis-flows` (real persona + tool set, 13 flows / 27 turns), 3 runs per model:

| model | failed turns | turn p50 | turn p90 | max | no-tool turn p50 | suite |
|---|---|---|---|---|---|---|
| claude-haiku-4-5 | 3/81 | 2.0s | 2.5s | 4.2s | 0.9s | ~48s |
| claude-sonnet-5 | 2/81 | 2.6s | 5.1s | 8.2s | 1.6s | ~81s |

With the large JARVIS system prompt and tools, Sonnet 5's short-prompt TTFT lead goes away: whole
turns are 1.3–2× slower and it talks longer. Haiku's failures were all narration ("I'll check…");
Sonnet's were one extra answer_todo call and a 13-word ack (limit 10). Kept JARVIS on Haiku.

### 2026-10-07 11:20 — Sonnet 5.5 added, long prompt (150 words about bridges), 8 runs + 2 warmup
Sonnet 5.5 rejects `(none)`/`thinking.type: disabled` (400) — its off switch is `thinking.type: between_tools`, see next run. `(default)` rows have 7/8 samples.

| model | vis p50 | worst | CV% | <1s | <2s | gen p50 | total p50 |
|---|---|---|---|---|---|---|---|
| haiku-4.5(none) | **497** | 536 | 5 | 8/8 | 8/8 | 2390 | **2926** |
| sonnet-5(none) | 1127 | 1771 | 18 | 0/8 | 8/8 | 4553 | 5792 |
| sonnet-5.5(low) | 9187 | 11025 | 35 | 1/8 | 1/8 | 1769 | 11134 |
| sonnet-5.5(default) | 10090 | 12542 | 14 | 0/7 | 0/7 | **1663** | 12121 |
| opus-5.5(low) | 10815 | 18165 | 23 | 0/8 | 0/8 | 2448 | 13259 |
| opus-5.5(default) | 19230 | 22185 | 13 | 0/7 | 0/7 | 5561 | 23050 |

- With default/low thinking Sonnet 5.5 thinks ~9–10s before the first word, like Opus 5.5.
- Once it starts writing it's the fastest generator measured (150 words in ~1.7s, faster than Haiku's 2.4s).
- Opus 5.5 `(default)` was ~19s this run (11s on 2026-09-23).

### 2026-10-07 11:45 — Sonnet 5.5 with thinking off (`thinking.type: between_tools`), same long prompt, 8 runs + 2 warmup
| model | vis p50 | worst | CV% | <1s | <2s | gen p50 | total p50 |
|---|---|---|---|---|---|---|---|
| haiku-4.5(none) | **502** | 571 | 6 | 8/8 | 8/8 | 2475 | **3030** |
| sonnet-5.5(none) | 818 | 1118 | 12 | 7/8 | 8/8 | 3676 | 4623 |
| sonnet-5(none) | 1176 | 1272 | 5 | 0/8 | 8/8 | 4619 | 5837 |

- With `between_tools` Sonnet 5.5 starts in ~0.8s and finishes in ~4.6s — faster than Sonnet 5 on both, second only to Haiku.
- Generation without thinking (3.7s) is slower than with thinking (1.7s) — the earlier run's fast gen was likely a shorter answer after planning.

### 2026-10-08 — Haiku 5.5 vs 4.5 (JARVIS candidate), thinking off, prompt cache hit on both
| context | haiku-4.5 p50 | haiku-5.5 p50 | 5.5 worst | n |
|---|---|---|---|---|
| 0 | 511* | 553 | 853 | 25 |
| ~3k tok | **486** | 873 | 1264 | 20 |
| ~8k tok | **511** | 879 | 1066 | 25 |

\* 4.5 had a bad-tail run at ctx=0 (p50 1133, worst 10.4s, CV 121%) — proxy/pool noise; its ctx runs were stable.
With a cached system prompt 5.5 adds ~+380ms first-token (cache read confirmed: 18.8k/18.8k). JARVIS persona
is ~20KB (~5k tok) + tools, so expect ~+400ms per turn on 5.5. Quality: jarvis-flows judge 4.55 vs 4.23.

### 2026-10-08 — + Sonnet 5.5 (thinking off = between_tools), n=20, p50 / worst ms
| context | haiku-4.5 | haiku-5.5 | sonnet-5.5 |
|---|---|---|---|
| 0 | 763 / 10512* | **559** / 645 | 1203 / 3913 |
| ~3k tok | **486** / 1298 | 953 / 1406 | 1753 / 11912 |
| ~8k tok | **512** / 931 | 906 / 1248 | 1976 / 7284 |

Sonnet 5.5: 0/60 under 1s, 39/60 under 2s, CV 50–91% — ~2× Haiku 5.5, ~4× Haiku 4.5 with context.
\* haiku-4.5 bad tail again at ctx=0 (same as earlier run).

### 2026-11-16 — Muse Spark 1.3 / Ember 1.0 (Meta API direct) vs Haiku (`muse-vs-haiku.mjs`), n=8 interleaved
Muse has no `none` effort (floor = `minimal`; default when omitted = `high`). Muse streams no reasoning deltas, so any = visible.
Voice-turn prompt (2 spoken sentences, small scheduling question), visible-token ms:
| model | p50 | p90 | total p50 |
|---|---|---|---|
| haiku-4.5(none) | **508** | 553 | 1376 |
| haiku-5.5(none) | 1040 | 1090 | 1785 |
| muse-ember-1.0(minimal) | 1131 | 1402 | 1245 |
| muse-spark-1.3(minimal) | 2627 | 3986 | 3141 |
| muse-spark-1.3(low) | 8672 | 10907 | 9031 |
`Say "ok"`: haiku-4.5 473, spark-1.3(minimal) 1088, haiku-5.5 1280, spark-1.3(low) 2580.

### 2026-11-16 — fast-provider sweep + Gemini 4 Hydrogen/Carbon (`muse-vs-haiku.mjs`), voice-turn prompt, n=8
Visible-token ms, p50 / p90. Two interleaved runs merged (Haiku/Groq/xAI were in both runs; numbers agree within ~50ms).
| model | p50 | p90 | note |
|---|---|---|---|
| groq/gpt-oss-20b(low) | **117** | 182 | |
| groq/gpt-oss-120b(low) | **139–149** | 338–383 | |
| groq/qwen3.8-27b(none) | 161 | 467 | |
| cerebras/gpt-oss-120b(low) | 350 | 358 | |
| xai/grok-4.20-non-reasoning | 458–556 | 522–714 | |
| haiku-4.5(none) | 493–534 | 536–701 | |
| openai/gpt-4.1-mini | 510 | 1276 | |
| gemini-3.1-flash-lite(none) | 612 | 1071 | |
| gemini-3.5-flash-lite(low) | 666 | 787 | `none` rejected |
| openai/gpt-5.4-mini(none) | 745 | 1237 | |
| haiku-5.5(none) | 996–1016 | 1081–1128 | current JARVIS_MODEL |
| muse-ember-1.0(minimal) | 1104 | 1248 | |
| cerebras/qwen-3.8-27b | 1110 | 4101 | |
| gemini-3.8-flash(none) | 1830 | 2463 | |
| gemini-4-hydrogen(none) | 3185 | 3727 | still thinks ~500 tokens: `none`/`thinkingBudget:0` are not honored (thoughtsTokenCount 529) |
| gemini-4-hydrogen(low) | 3343 | 3727 | |
| muse-spark-1.3(minimal) | 3258 | 3880 | |
| gemini-4-carbon(none) | 4003 | 12932 | `thinkingBudget:0` really gives 0 thoughts, but slow anyway |
Gemini 4 rejects `minimal`. Speed only: quality for voice/orchestration still needs `frontend/jarvis-flows`.

### 2026-11-16 — Luna / Terra direct OpenAI, voice-turn prompt, n=8 (visible p50 / p90 ms)
gpt-5.6-luna(none) 635/742 · gpt-6-luna(none) 694/1711 · gpt-6-luna(low) 2527/2935 · gpt-6.1-terra(none) 1708/2647 · haiku-4.5(none) 511 · haiku-5.5(none) 1038/1506.
AA Intelligence Index for gpt-6-luna: non-reasoning 9, low 10 (Haiku 5.5 low = 29) — fast but too weak for the tool-calling orchestrator.

Caching (5k-token system prompt, second identical request): Muse Spark 1.3 4977/5071 cached (works);
Groq gpt-oss-120b cached from the 3rd call (prompt_time 230ms → 5–80ms), Groq qwen3.8 none; Haiku via
LLMService already marks system+tools `cache_control` — Haiku TTFT stays flat at 3k–8k cached context.

### 2026-11-16 — Kimi K3 / GLM 5.3 direct OpenCode Go, voice-turn prompt (visible p50 / p90 ms)
Systalyze (`inference.systalyze.com`, key in tfa-vault `api/systalyze`) not measured: key returns `insufficient_quota` ("account spend limit was reached").
| model | n | p50 | p90 | note |
|---|---|---|---|---|
| haiku-5.5(none) | 8 | 993–1128 | 1088–1500 | |
| glm-5.3-flash (default thinking) | 6 | 1895 | 2208 | |
| kimi-k3(off) `thinking.type disabled` | 8 | 3610 | 11086 | non-stream single call: 1.75s total |
| glm-5.3(off) | 8 | 4560 | 18695 | 1 timeout |
| kimi-k3 (default thinking) | 6 | 5625 | 6015 | |
| glm-5.3 (default thinking) | 6 | 19449 | 43991 | 1 timeout |
OpenCode Go tail is too noisy for voice.

### 2026-11-16 — OpenRouter, provider-pinned (`--or "model@tag[:effort]"`, no fallback), voice-turn prompt
Visible p50 / p90 ms. `(off)` = `reasoning: {enabled: false}`.
| target | n | p50 | p90 | note |
|---|---|---|---|---|
| kimi-k3 @ inference-net/us/fast (off) | 12 | **265** | 403 | caching works (4608/5088 from 2nd call), tool calls OK |
| kimi-k3 @ inference-net/fast (off) | 12 | **275** | 337 | |
| kimi-k3 @ together (off) | 12 | 434 | 545 | |
| kimi-k3.1-pro @ wafer/us (off) | 8 | 453 | 2251 | tail |
| kimi-k3.1-pro @ together (off) | 8 | 889 | 948 | = Haiku 5.5 |
| claude-haiku-5.5 @ anthropic (off) | 6 | 872 | 2318 | |
| haiku-5.5(none) via CLIProxy | 8–12 | 889–1183 | 986–1433 | baseline |
| kimi-k3 @ fireworks (off) | 6 | 1203 | 2196 | 503s |
| muse-spark-1.3 @ google-vertex (minimal) | 6–12 | 1680–2058 | 1934–4192 | faster than Meta direct (2.6–5.1s) |
| muse-spark-open @ fireworks (minimal) | 6 | 2909 | 3247 | thinks before answering |
| kimi-k3.1-pro @ inference-net (low) | 8 | 7776 | 9820 | thinking = unusable |
Rate limits: wafer/inference-net hit upstream 429 on K3 / K3.1 Pro at times — production needs a provider fallback list.
AA: Kimi K3 is deprecated, scored 17 at low; K3.1 Pro 46 (reasoning) — no non-reasoning score for either.

## 2026-11-16 — OpenRouter caching (measured) + jarvis-flows Kimi vs Haiku

Cache check (`cache-check.mjs`, same ~5k-token system prompt, call 1 → call 2 `cached_tokens`):

| model @ provider | cached on call 2 | note |
|---|---|---|
| kimi-k3.1-pro @ wafer/us | 5056 | cost 0.00139 → 0.00102 |
| kimi-k3.1-pro @ together | 4992 | |
| kimi-k3.1-pro @ fireworks | 5101 | |
| kimi-k3.1-pro @ deepinfra/bf16 | 4224 | 429 first |
| kimi-k3.1-pro @ inference-net/mxfp4/us | **0** | listed cache price, no caching |
| deepseek-v4.1-flash @ wafer/us, inference-net/us, together | 4992 | together TTFT 157–217ms |
| inkling @ together | **0** | |

OpenRouter non-thinking sweep (visible p50): deepseek-v4.1-flash @ inference-net/us 232ms, @ wafer/us 314ms;
deepseek-v4-pro-0813 @ wafer/us 339ms; inkling @ together 250ms; kimi-k3.1-pro @ wafer/us 361ms.
glm-5.3 / minimax-m3.1-flash / beam reject reasoning off.

jarvis-flows (26 flows, judge gpt-6-sol, 1 run each):

| model | gates pass | judge mean | ≤3 turns | top issues | firstMs p50 / p90 |
|---|---|---|---|---|---|
| claude-haiku-5-5 (default) | 8/26 | 3.77 | 29/65 | verbose 26, narration 21, wrong_tool 6 | 934 / 2335 |
| kimi-k3.1-pro @ wafer/us,together,fireworks (off) | 11/26 | 3.75 | 31/65 | verbose 29, **extra_tool 17**, other 9 | 785 / 2672 |

Wafer alone 429'd 6/26 flows → backend `openrouter/<model>@a,b,c` now takes a provider fallback list.

## 2026-11-18 — DeepSeek V4.1 Flash in production (Tod), off vs low

Prod default: `openrouter/deepseek/deepseek-v4.1-flash@together,wafer/us:low`, Haiku 5.5 fallback (backend c66e5f79).

jarvis-flows (26 flows, local backend → OpenRouter, gates only):

| Variant | Runs (pass) | Mean | firstMs p50 / p90 |
|---|---|---|---|
| Flash low @together,coreweave,wafer | 21 | 21 | 636 / 2492 |
| Flash low (cloud shim, 3 runs) | 19, 17, 16 | 17.3 | ~700 / 2400 |
| Flash off @together,wafer | 17, 17, 14 | 16.0 | 653–722 / 1581–1855 |

Off is not faster at p50 on Together (low thinks only ~137 tokens there) and is weaker: it fails delegation
(does the work itself with bash instead of dispatching), catch-up, and card flows in every run. Stay on low.

Per-provider low-effort thinking (6 calls, ~5k prompt): Together 137 tok → first word 796 ms; Wafer 425 tok → 2244 ms;
CoreWeave 373 tok, 0 cached → 3236 ms; inference-net 297 tok at 113 tok/s → 3462 ms (max 8.2 s).
`reasoning.max_tokens` (64/128) and `effort: minimal` are not honored by Wafer / inference-net (up to 1518 thinking tokens at max 128).
Together also returned 429 on 11/16 calls in one burst, so the fallback chain matters.

## 2026-12-11 — JARVIS talker: provider sweep + jarvis-flows (fixed harness)

Voice prompt TTFT (first visible word, n=5) over every OpenRouter endpoint of the candidates; finalists
then ran jarvis-flows (26 flows) 5× each, after the harness fixes (bash threw on every call, list_todos
"not signed in", card flows only accepted `tfa-cli show`) and `required` tool params. $/1k turns ≈
12k prompt tokens at 90% cache hit + 60 out.

| Route (DeepSeek V4.1 Flash) | jarvis-flows pass (5 runs) | first word p50/p90 (Tod prompt) | $/1M in/out | ~$/1k turns | HQ |
|---|---|---|---|---|---|
| **1017 @relace/fp4 off** ← JARVIS_MODEL | 15,19,18,17,16 = 17.0 | 840 / 1545 | 0.08 / 0.33 | 0.14 | US |
| 1017 @particle-ai/us/flex off (fallback) | 16,17,19,16,15 = 16.6 | 823 / 1743 | 0.04 / 0.75 | 0.13 | US |
| 1017 @nebius/fp4 off — **EU option** | 18,13,18,17,17 = 16.6 | 696 / 1325 | 0.3 / 1.2 | 0.50 | NL |
| 1017 @nebius/fp4 low | 16,17,16,17,18 = 16.8 | 722 / 2221 | 0.3 / 1.2 | 0.50 | NL |
| 1017 @cohere/fp8 off | 17,19,18,19,18 = 18.2 | 1644 / 3469 | 0.045 / 0.27 | 0.10 | CA |
| @together,wafer/us low (previous) | 17,16,18,17,19 = 17.4 | 761 / 2734 | 0.3 / 1.2 | 0.50 | US |
| @together off | 15,16,16,16,18 = 16.2 | 691 / 1385 | 0.3 / 1.2 | 0.50 | US |

Off vs low: same pass within noise (±1–2), low adds ~1s to p90 → off.
Other models (3 runs each): MiMo-V2.6-Pro off @primalabs 20.7 (616/1220 ms, $2.64/5.28, ~$3.7/1k turns, US only;
@deepinfra 11.3, @xiaomi 13.0 — provider changes quality), Inkling 2 Small minimal @fireworks 16.4 (5 runs,
1214/2868, $0.3/1.0), Step 5 low 15.3, Qwen4 35B off 13.0, GLM-5.3 Flash low 12.0, Kimi K3.1 Pro off 9.0, Ling 3.2 Flash off 5.0.
Open: 8 flows fail for nearly every model (never-says-cant, show-a-card, schedule-card, weather-card, …) — not yet checked
whether flow/persona or model; Hungarian quality unmeasured.

## 2026-12-14 — DeepSeek V4.1 Flash 1214 (released today) vs 1017, both @relace/fp4, thinking off

jarvis-flows, 26 flows × 5 runs, both models in parallel at the same time. Raw speed: direct OpenRouter stream,
"300 words about bridges", 8 runs each, provider pinned (`allow_fallbacks:false`).
$/1k turns uses the same formula as above; Relace now charges 0.08 / 0.10, cache read 0.006, for both versions.

| | pass (5 runs) | first word p50/p90 (Tod) | turn total p50/p90 | raw TTFT p50 | tok/s p50 | $/1M in/out | ~$/1k turns |
|---|---|---|---|---|---|---|---|
| **1017** | 20,20,21,22,21 = **20.8** | **867 / 1615** | 931 / 1781 | **249 ms** | **161** | 0.08 / 0.10 | 0.17 |
| 1214 | 19,19,16,17,18 = 17.8 | 1045 / 2180 | 1143 / 2316 | 505 ms | 123 | 0.08 / 0.10 | 0.17 |

1214 is worse on every axis at the same price → stay on 1017. It launched hours earlier; Relace capacity may
still be ramping, so re-check speed in a few days. The 1017 baseline (20.8) is higher than on 12-11 (17.0)
because flows/harness changed after that run: only compare runs taken at the same time.
Where 1214 loses (fails out of 5, 1214 vs 1017): background-finish-is-quiet 5 vs 1, show-a-card 5 vs 2,
ear-style-no-narration 3 vs 1, weather-card 5 vs 4. Equal on both: garbled-problem-report 4, never-says-cant 3.

## 2026-12-17 — re-run: 1214 vs 1017 @relace/fp4, thinking off

Same method as 12-14 (both in parallel, 26 flows × 5, then raw stream 8× pinned to the provider).
Relace now charges 0.10 / 0.40 (cache read 0.002) for both versions → ~$0.26 per 1k turns (formula above).

| | pass (5 runs) | first word p50/p90 (Tod) | raw TTFT p50 | tok/s p50 |
|---|---|---|---|---|
| **1017** | 19,17,16,18,20 = **18.0** | **412 / 806** | **316 ms** (one 3.5 s outlier) | 150 |
| 1214 | 16,18,13,14,16 = 15.4 | 437 / 831 | 523 ms | 147 |

- Speed: 1214 caught up on throughput (123 → 147 tok/s); first word is now equal within noise. Raw TTFT still ~200 ms behind.
- Accuracy: still ~2.6–3 flows behind (12-14: 17.8 vs 20.8). Repeated across two days → the model, not Relace capacity.
  Biggest gaps: lifecycle-dispatch-to-outcome 5 vs 3, answer-it-myself 3 vs 0, dispatch-new-todo 4 vs 2.
- Both baselines moved vs 12-14 (first word ~1 s → ~0.4 s, 1017 pass 20.8 → 18.0), so the harness or backend changed in between:
  only compare same-time pairs.
- 1214 on other providers now (raw, 8×): together 375 ms / 110 tok/s ($0.24/0.96, together/spot $0.06/0.24),
  particle-ai/us 373 ms / 86 tok/s ($0.05/0.90), baseten/us 429 rate-limited ($0.25/1.0). Nebius: still no 1214.
- Decision: stay on 1017.

### 2026-12-22 — Sonnet 5.6 / Opus 5.6, voice-turn prompt, on prod (`hm` proxy), n=15, visible p50 / p90 ms
| model | no context | ~8k tok context (cached) |
|---|---|---|
| haiku-4.5(none) | 641 / 852 | 531 / 605 |
| haiku-5.5(none) | 621 / 831 | 678 / 765 |
| haiku-5.5(low) | 3267 / 3772 | 3747 / 4670 |
| sonnet-5.5(none) | 539 / 596 | 1338 / 1460 |
| sonnet-5.6(default) | 1292 / 1488 | 1334 / 2245 |
| sonnet-5.6(low) | 1997 / 2229 | 1363 / 2978 |
| opus-5.6(default) | 1356 / 1531 | 2690 / 2792 |
| opus-5.6(low) | 2273 / 2487 | 2783 / 3385 |
| or/deepseek-v4.1-flash-1017@relace(off) | 286 / 464 | — |
| or/deepseek-v4.1-flash-1017@nebius/fp4(off) | 158 / 340 | — |

- **5.6 cannot switch thinking off**: `(none)` and `thinking.type: disabled` are accepted by the proxy but Sonnet 5.6 still
  thought on 5–9 of 10 calls (~2 s to the first word, ~0.6 s when it didn't). Catalog says `zero_allowed: false`; OpenRouter
  answers 400 "Reasoning is mandatory". Opus 5.6 thought on every call. Hence `(default)` / `(low)` rows only.
- Haiku 5.5 with thinking off stays the fastest Claude with context; `(low)` costs it ~3 s.
- Relace and Particle renamed their endpoint tags: `relace/fp4` and `particle-ai/us/flex` (the JARVIS default) now return 404
  "No allowed providers"; `relace` and `nebius/fp4` work.
