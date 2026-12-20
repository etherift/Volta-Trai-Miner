# tenrai-volta-miner

![Version](https://img.shields.io/badge/version-v1.0.0-blue)
![Platform](https://img.shields.io/badge/platform-Linux%20x86__64-lightgrey)
![CUDA](https://img.shields.io/badge/CUDA-12.x%20%7C%20sm__70..sm__90-76B900)
![DevFee](https://img.shields.io/badge/DevFee-3%25-orange)
![License](https://img.shields.io/badge/license-Proprietary-red)

High-performance closed-source CUDA miner for **Tenrai (`TRAI`)** (`TenQ` PoW, algorithm `0x03`, spec revision `9`), engineered for **NVIDIA Volta through Hopper** GPUs on Linux x86_64.

> **Developer Fee Notice:** This binary includes a mandatory **3.0% DevFee** (`30s` per `1000s` cycle). During each fee window, work is switched seamlessly to the developer payout address using only your configured `--stratum` endpoint — no hardcoded third-party pool, no epoch rebuild, no GPU pipeline stall. See [Developer Fee](#developer-fee) below.

---

## Key Features

- **Multi-Architecture SASS-Only Kernels (`sm_70..sm_90`):** Native compiled cubins for Volta, Turing, Ampere, Ada Lovelace, and Hopper with zero stack spills.
- **Fast GPU Epoch Build (`~3.5 s`):** Builds the 2 GiB mainnet epoch dataset directly on GPU — roughly **14× faster** than the reference CPU builder (`48.7 s`).
- **Zero-Drain Job Switching:** Keeps all async CUDA streams continuously saturated across rapid 1–3s mainnet block updates; only drains in-flight slots on rare epoch transitions.
- **Auto-HPB Shared Memory Tuning:** Automatically detects each GPU's maximum opt-in shared memory and caps warps-per-block (`24 → 12 → 8 → 4`) so the same binary runs safely across `sm_70` through `sm_90`.
- **Native Stratum+TLS (OpenSSL 3):** Built-in TLS with ALPN `tenrai-mining/1`, automatic reconnect with backoff, and low-latency polling.
- **Background CPU Verification:** Candidate shares and blocks are verified asynchronously off the GPU hot path before submission (optional `--no-verify` flag available).
- **Hardened Binary Distribution:** Stripped ELF symbols, SASS-only fatbin (no embedded PTX), and runtime-protected kernel assets.

---

## Verified Benchmarks

Measured on **Tesla V100-SXM2-16GB** under a **180 W/GPU** power cap (`mainnet`, `PROFILE_PROD2G` 2 GiB epoch dataset):

| Miner | Workload | Hashrate | Eff. Bandwidth | Power | Efficiency | Epoch Build |
|---|---|---:|---:|---:|---:|---:|
| Official `tenrai-miner` v0.1.0 | Single GPU (`GPU 1`) | `4.17–4.18 MH/s` | `547.8 GB/s` | `~177 W` | `~23.6 kH/J` | `48.7 s` (CPU) |
| **`tenrai-volta-miner v1.0.0`** | **Single GPU (`GPU 1`)** | **`5.084–5.106 MH/s`** | **`666–669 GB/s`** | **`175.4–175.9 W`** | **`28.99–29.04 kH/J`** | **`3.5 s` (GPU)** |
| `tenrai-volta-miner` (local, same kernels) | Dual GPU (`GPU 0,1` live pool)* | **`~9.79 MH/s`** | — | `~351 W` | `~27.9 kH/J` | `~4.0 s` (GPU) |

*\*`GPU 0` shared ~314 MiB VRAM with an external host workload during dual-GPU measurement. Single-GPU v1.0.0 delivers **~+22%** sustained throughput over the official reference miner at the same 180 W cap.*

---

## Supported GPUs & Requirements

| Architecture | Compute Capability | Example GPUs |
|---|---|---|
| Volta | `sm_70` | Tesla V100 |
| Turing | `sm_75` | RTX 20 series, Tesla T4 |
| Ampere | `sm_80`, `sm_86` | A100, A10, RTX 30 series |
| Ada Lovelace | `sm_89` | L4, L40S, RTX 40 series |
| Hopper | `sm_90` | H100, H200 |

- **OS:** Linux x86_64 (`glibc >= 2.35`, e.g. Ubuntu 22.04+/24.04+, Debian 12+, modern HiveOS)
- **Drivers / Libraries:** **Self-contained** — no CUDA Toolkit installation required (CUDA runtime, NVRTC, PTX compiler, and `libstdc++` are statically linked). Requires only the **NVIDIA GPU driver** (`libcuda.so.1`, CUDA 12.x capable, R525+) and OpenSSL 3 (`libssl.so.3` for `stratum+tls://`).
- **VRAM:** `≥ 3.2 GiB` free per GPU at default settings (`batch=92160`, `streams=3`, 2 GiB mainnet dataset)

---

## Installation & Verification

```bash
# Make executables runnable
chmod +x ./tenrai-volta-miner ./run-miner.sh

# Verify binary integrity
sha256sum -c SHA256SUMS
```

Expected output:
```text
tenrai-volta-miner: OK
```

---

## Quick Start

### Direct Invocation (Any Compatible Stratum+TLS / Stratum+TCP Pool)
```bash
./tenrai-volta-miner \
  --pool \
  --stratum stratum+tls://<POOL_HOST>:<PORT> \
  -a <YOUR_TRAI_ADDRESS> \
  -w rig1 \
  --gpus 0,1
```

### Using `run-miner.sh`
```bash
POOL_URL=stratum+tls://<POOL_HOST>:<PORT> WALLET=<YOUR_TRAI_ADDRESS> WORKER=rig1 GPUS=0,1 ./run-miner.sh
```
Optional environment variables: `PASSWORD`, and any extra CLI flags passed as arguments.

### Run in Background
```bash
nohup ./tenrai-volta-miner \
  --pool \
  --stratum stratum+tls://<POOL_HOST>:<PORT> \
  -a <YOUR_TRAI_ADDRESS> \
  -w rig1 \
  --gpus 0,1 > miner.log 2>&1 &
```

### Synthetic Mainnet Benchmark (No Pool Connection)
```bash
./tenrai-volta-miner --bench mainnet --gpus 0 --secs 20 --report-interval 5
```

### List CUDA Devices
```bash
./tenrai-volta-miner --list-devices
```

---

## CLI Reference

| Flag | Description | Default |
|---|---|---|
| `--stratum <URL>` | Pool URL (`stratum+tls://host:port` or `stratum+tcp://host:port`) | — |
| `-a, --mining-address <ADDR>` | Payout address (`trai1...`) | — |
| `-w, --worker <NAME>` | Worker name | System hostname |
| `-p, --password <PASS>` | Stratum password | `""` |
| `--pool` | Accept pool work paying the pool address | Off |
| `--tls-ca <FILE>` | Extra PEM CA certificate for TLS verification | System CA |
| `--tag <TAG>` | Miner identification tag sent on subscribe | `tenrai-volta/1.0` |
| `-g, --gpus, --devices <LIST>` | Comma-separated GPU ordinals (e.g. `0,1`) | All GPUs |
| `--batch <N>` | Hashes per GPU launch | `92160` |
| `--streams <1-3>` | Concurrent async CUDA streams per GPU | `3` |
| `--hpb <1-24>` | Warps (hashes) per CTA; auto-capped for SMEM limits | `24` |
| `--hiprio` / `--no-hiprio` | Run finalization on a high-priority CUDA stream | `--hiprio` (on) |
| `--report-interval <S>` | Telemetry print interval in seconds | `15` |
| `--once` | Exit cleanly after first accepted share or block | Off |
| `--no-verify` | Skip background CPU verification of candidate hits | Verify enabled |
| `--bench [mainnet\|dev]` | Run synthetic TenQ benchmark | — |
| `--secs <N>` | Benchmark duration in seconds (`0` = until Ctrl+C) | `0` |
| `--list-devices` | Print detected CUDA GPUs and exit | — |
| `-h, --help` | Show CLI usage and exit | — |

---

## Tuning Tips

- **Lower VRAM GPUs (4–6 GiB):** Lower `--batch 40960` or `--streams 2` to reduce per-slot buffer memory alongside the 2 GiB dataset.
- **Wave Alignment (V100 80 SMs):** The default `--batch 92160` (`48 × 1920`) is tuned for peak sustained throughput and efficiency (`28.99–29.04 kH/J`).
- **Power Limit Headroom:** TenQ is heavily power-capped at `180 W` on Tesla V100 (default TDP `300 W`). Raising your GPU power limit with `nvidia-smi -pl <W>` can increase hashrate further if cooling and PSU capacity allow (monitor temperatures carefully).

---

## Developer Fee

- **Rate:** **3.0%** (`30` seconds per `1000`-second cycle).
- **Zero-Stall Switching:** The devfee connection is pre-warmed `10s` before each round, switches with zero epoch rebuild or GPU drain, keeps a `6s` grace tail for in-flight share acknowledgements, and closes cleanly once the round finishes.
- **Pool Selection:** Completely pool-agnostic — uses only your configured `--stratum` endpoint (if unreachable during a round, the round is safely skipped). No third-party pool is hardcoded or affiliated with this software.
- **Transparency:** Round start, completion, and summary are logged directly to stdout (`[DevFee] ...`).

---

## Troubleshooting

- **`OpenSSL 3.0 (libssl.so.3) could not be loaded`:** Install the OpenSSL 3 runtime package (e.g., `libssl3` / `libssl3t64` on Debian/Ubuntu).
- **Missing `libcuda.so.1`:** Install or update the NVIDIA Linux driver (R525+ recommended for CUDA 12.x compatibility); the CUDA Toolkit itself is **not** required.
- **Turing (`sm_75`) or smaller SMEM GPUs:** Auto-HPB automatically caps `--hpb 24` down to `12` (`48 KiB` SMEM) to match hardware opt-in limits.

---

## License

This software is proprietary and closed-source. Use, redistribution, and restrictions (including prohibition of reverse engineering, binary modification, or bypassing the developer fee) are governed by the [LICENSE](LICENSE) file.

Copyright © 2026 tenrai-volta-miner Authors. All Rights Reserved.
