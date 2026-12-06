# Qwen4-35B-A3B — final Strata setup (64K, q8 KV)

Both modes use the **same Unsloth UD-IQ4_XS GGUF** (verified byte-identical to
Strata's pinned files), `--kv int8` (8-bit KV), 64K context, MTP sidecar on, vision off.

## Run

| Bat | Use | Measured |
|---|---|---|
| `Launch_normal.bat` | daily driver, browser/VS Code open | ~100 t/s, 8 GiB RAM kept free, 8 CPU workers |
| `Launch_max.bat` | PC otherwise idle | ~135 t/s, full expert arena |

Only one at a time. API: `http://127.0.0.1:8080/v1`, model name
`qwen4-strata` (normal) or `qwen4-strata-max` (max). Stop with `Stop.bat`.
Tests are in `test\` (`ONE_CLICK_NORMAL.bat`, `ONE_CLICK_MAX.bat`).

## What is where

- `llama-swap.exe` + `config.yaml` / `config_max.yaml` — model switching, Ollama-like usage.
- `engines\strata\control\` — portable Strata control (carries its own Python).
- `profiles\normal.json` / `profiles\max.json` — engine settings, paths rewritten to this folder.
- `engines\strata\data\` — pack, tokenizer, conversation spill. `data\models\qwen4-35b-a3b`
  is a **junction** to `H:\Models\Qwen_4_35b\_strata_stage`, which holds the two
  GGUF shards, `trunk40-UD-IQ4_XS.gguf`, `mtp-rt`, `expert-profile-40x256.bin`
  and `mmproj-BF16.gguf`. **Do not delete or move that folder** — the junction
  and the shards are hard-linked to your originals.
- The compiled engine (`component:strata-q4-lite`, 0.1.74 CUDA 13) was installed
  by `strata install` under `%LOCALAPPDATA%\Strata\components\shapes\q4_lite\engine\`.
  The MTP runtime was built from the original Qwen4 checkpoint's BF16 `mtp.*`
  tensors (~5 GB download) and packed to q8_0 into `mtp-rt` (~900 MB).

Goal of the max/normal split: keep 90–100+ t/s while leaving RAM for other apps.
`--ram-keep-gib 12` was tested and dropped to ~63 t/s; avoid it.

## If you change context later (e.g. 128K)

```bat
engines\strata\control\bin\strata.cmd install --setup --family qwen4-35b-a3b --model UD-IQ4_XS --context 128k --mtp on --vision no --data-dir "D:\My_Developments\Tools\Qwen4_Strata_Final\engines\strata\data" --no-start --yes
```

Then copy the new run config from `%LOCALAPPDATA%\Strata\install\` into `profiles\`,
fix its paths to this folder, and point the config `.yaml` at it. Keep `--kv int8`.
Expect lower decode at 128K/256K because KV grows (pinned RAM ~0.64 GB per 64K).

Vision: `mmproj-BF16.gguf` is already present; enable with `--vision yes` in the
install command above and use a separate config. It costs ~1 GB RAM and some VRAM.
