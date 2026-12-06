# Qwen4-35B-A3B on RTX 4070 12GB via Strata + llama-swap

This is a **documentation + config snapshot** of a working setup that ran
`unsloth/Qwen4-35B-A3B-GGUF` **UD-IQ4_XS** at 64K context with **8-bit KV**
(`--kv int8`) on a 12 GB RTX 4070 and a 32 GB RAM Windows machine, with the
browser/VS Code also open.

It is **not** a bundle of model weights or a compiled engine. Those are
downloaded/rebuilt from the links below. The point of this repo is that the
whole setup can be recreated later from these instructions.

## Why this setup existed

- The model is ~32 GB and cannot fit in 12 GB VRAM.
- Qwen4 has a **20B-parameter n-gram / Engram (PLE) table** (~11.5 GB). Strata
  reads it from SSD with **`--ple-io direct`** (unbuffered), so it never sits in
  RAM or VRAM. This is the "minimal RAM" part.
- Experts that do not fit in VRAM are handled by a pinned CPU arena whose size
  is controlled by **`--ram-keep-gib`**, so you can leave RAM for other apps.
- The MTP draft layer (built from the original Qwen4 checkpoint) adds ~20–27%
  decode speed.
- 12 GB+ VRAM users can take this as a starting point and raise resident
  experts, `--kv-resident`, context, or MTP settings further.

## Measured results (64K, q8 KV, same quant)

| Setup | Median decode |
|---|---:|
| llama.cpp (baseline, `--n-cpu-moe 27`, q8 KV) | 57–61 t/s |
| Strata, no MTP | 83–90 t/s |
| Strata + MTP, full expert arena ("max") | 106–110 t/s (user saw up to 135) |
| Strata + MTP, `--ram-keep-gib 8 --pool-workers 8` ("normal") | 95–100 t/s |

Speed moves with the greedy path and expert hit rate, so repeated identical
prompts can vary by 20%+. MTP and adaptive expert placement can also change
greedy output at near ties — if you need bit-identical llama.cpp behaviour,
stay on llama.cpp.

## What is in this repo vs what must be downloaded

| Path | Size | In repo? | How to restore |
|---|---:|---|---|
| `config.yaml`, `config_max.yaml` | tiny | yes | launch configs for llama-swap |
| `Launch_normal.bat`, `Launch_max.bat`, `Stop.bat` | tiny | yes | server launchers |
| `profiles\normal.json`, `profiles\max.json` | tiny | yes | engine settings; paths need rewriting |
| `SETUP.md`, `test\README.md` | tiny | yes | short operating notes |
| `test\*.ps1`, `test\*.bat` | tiny | yes | one-click benchmarks |
| `llama-swap.exe` (44 MB) | 44 MB | optional | copy from your llama-swap install |
| `engines\strata\control\` (213 MB) | 213 MB | **no** | download release zip below |
| `engines\strata\data\packs\...\dense.bin` (772 MB) | 772 MB | **no** | rebuilt by `strata install` |
| `engines\strata\data\models\qwen4-35b-a3b` | junction | **no** | recreate with `mklink /J` |
| Compiled engine `strata-q4-lite 0.1.74` (~563 MB) | ~563 MB | **no** | downloaded by `strata install` into `%LOCALAPPDATA%\Strata\components\...` |
| GGUF shards (~32 GB), `trunk40` (~19 GB), `mtp-rt` (~0.9 GB) | ~52 GB | **no** | download / build as below |

GitHub rejects single files over 100 MB, so `dense.bin`, `trunk40`, and the
GGUFs must never be committed. `.gitignore` in this repo excludes them.

## Restore from scratch (Windows)

1. **Get the model GGUFs** from
   `https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF` into
   `H:\Models\Qwen_4_35b\` (or change paths later):

   | File | Bytes | SHA-256 |
   |---|---:|---|
   | `Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf` | 20,516,282,464 | `513d029c8c267ee07c9d6742dd9958629bb73d4046604524ce3a6734b813120c` |
   | `Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf` | 11,520,258,240 | `419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4` |
   | `mmproj-BF16.gguf` | 902,822,144 | `db3ccef727493272bd338ca87a3e186caaf5fe442118de1c561f7e07ac15a70e` |

   Shard 2 is the shared PLE/n-gram table and is byte-identical across quants;
   its filename in Strata is `...UD-Q4_K_XL-00002...` even for the IQ4_XS build.

2. **Create a staging folder with hardlinks** (no extra disk usage):
   ```cmd
   mkdir H:\Models\Qwen_4_35b\_strata_stage
   mklink /H H:\Models\Qwen_4_35b\_strata_stage\Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf H:\Models\Qwen_4_35b\Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf
   mklink /H H:\Models\Qwen_4_35b\_strata_stage\Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf H:\Models\Qwen_4_35b\Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf
   mklink /H H:\Models\Qwen_4_35b\_strata_stage\mmproj-BF16.gguf H:\Models\Qwen_4_35b\mmproj-BF16.gguf
   ```

3. **Get the portable Strata control** (own Python, no PATH change):
   ```powershell
   $u='https://github.com/Niko1221/Strata/releases/download/v0.2.27/strata-control-0.1.74.2-windows-x86_64.zip'
   Invoke-WebRequest $u -OutFile strata-control.zip
   # SHA-256 must be d276e3808096570eb619d5606c9ffed5950d02c0406032919428f429a54b4728
   Expand-Archive strata-control.zip -DestinationPath engines\strata\control
   ```

4. **Recreate the junction** from the engine data folder to the stage:
   ```cmd
   mklink /J "<this repo>\engines\strata\data\models\qwen4-35b-a3b" H:\Models\Qwen_4_35b\_strata_stage
   ```

5. **Prepare the model with Strata** (downloads the engine ~563 MB, builds
   `trunk40-UD-IQ4_XS.gguf`, `pack`, `mtp-rt`, expert profile; the MTP step
   fetches ~5 GB from the pinned Qwen4 checkpoint and packs it to q8_0):
   ```bat
   engines\strata\control\bin\strata.cmd install --setup --family qwen4-35b-a3b --model UD-IQ4_XS --context 65536 --mtp on --vision no --data-dir "<this repo>\engines\strata\data" --yes
   ```
   The engine lands in `%LOCALAPPDATA%\Strata\components\shapes\q4_lite\engine\`.

6. **Point the profiles at this checkout.** `profiles\normal.json` and
   `profiles\max.json` contain absolute paths from the original machine. Either
   copy the generated config from `%LOCALAPPDATA%\Strata\install\strata-qwen4-35b-a3b-ud-iq4_xs.json` into `profiles\`, or replace the old root
   `D:\My_Developments\Tools\Qwen4_Strata_Final` with your clone path.

7. **Run** `Launch_normal.bat` (~95–100 t/s, RAM left for other apps) or
   `Launch_max.bat` (~106+ t/s, idle PC). API: `http://127.0.0.1:8080/v1`,
   model names `qwen4-strata` / `qwen4-strata-max`. Stop with `Stop.bat`.

## Config differences

| | normal | max |
|---|---|---|
| KV | `--kv int8` (8-bit) | same |
| Context | 65536 | same |
| MTP | on, `--spec 3` | same |
| Vision | off | off |
| CPU workers | `--pool-workers 8` | default (15) |
| RAM | `--ram-keep-gib 8` | full expert arena |
| Use case | PC used for other things | idle PC |

`--ram-keep-gib 12` was tested and dropped to ~63 t/s — don't go that far.

## Hardlinks and junctions — important

- `H:\Models\Qwen_4_35b\_strata_stage` contains **hardlinks** to your original
  GGUFs: two filenames, one physical copy. Explorer reports ~80 GB for the
  folder, but real disk usage is ~50 GB. Deleting the originals does **not**
  free space while the links exist; deleting both names frees it.
- `engines\strata\data\models\qwen4-35b-a3b` is a **junction** to that stage
  folder. It also adds no space.
- `trunk40-UD-IQ4_XS.gguf` is a **real separate file** (~19 GB), built from
  shard 1 by `tools/qwen4_split_gguf.py`. The engine actually reads experts
  and dense tensors from it at runtime (`--native trunk40...`), so it is
  required. Original shard 1 is kept for rebuilds/context changes.
- `mtp-rt\dense.bin` (66 MB) + `experts.bin` (816 MB) are the packed draft
  layer. Required for the speed gain.
- `mmproj-BF16.gguf` is 0.84 GB; Explorer shows 1.7 GB only because it counts
  the original and its hardlink separately. It is already BF16, and vision is
  off in both configs.

## Changing context / vision later

```bat
engines\strata\control\bin\strata.cmd install --setup --family qwen4-35b-a3b --model UD-IQ4_XS --context 128k --mtp on --vision no --data-dir "<this repo>\engines\strata\data" --yes
```

Then regenerate/copy the profile and update the config `.yaml`. Keep
`--kv int8`. Expect lower decode at 128K/256K because KV grows (~0.64 GB pinned
RAM per 64K). For vision, use `--vision yes`; `mmproj-BF16.gguf` is already
present and costs ~1 GB RAM and some VRAM.

No model weights, no compiled engine, and no generated pack are included here
by design.

Replace My Folder locations to yours. I kept mine here just for my convinience.
