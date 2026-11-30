# Omega Synapse (`synapse`) — Zero-Assembly 1 PFLOP SM121 Machine-Code Compiler & Elastic 16-Row Megakernel (M1–M5)

**What this unlocks for you:** One permanent 48-SM Blackwell GB10 megakernel—compiled **directly from 128-bit binary Synapse machine op-words (`.syn`) into raw 128-bit SM121 SASS (`OMMA.SF.SP.168128` + `MUFU.RSQ/EX2/RCP` + `MEMBAR.ALL.SYS`) with zero assembly (`asm2` removed), zero symbols, zero C/`gcc`, and zero CUDA**—acts like a **16-seat express train**. When you're solo, all 16 Tensor Core rows accelerate your stream (`1` live + `15` speculative draft tokens). The instant an Omega droid attaches, the **320-byte lock-free mailbox** peels rows off the tile (`12+4` or `16-k + k` isolated `kv_slot`s) on the very next token with **zero kernel relaunch** and **zero extra weight reads**—and snaps all 16 rows back to you when the droid finishes.

---

## Verified Receipts (Apple Silicon macOS + DGX Spark Linux AArch64)

| Milestone / Layer | Verdict | Verified Result & Honest Scope |
|---|---|---|
| **M1 · 320-Byte Mailbox + Accordion** ([src/synapse_m1_accordion.om](src/synapse_m1_accordion.om)) | **PASS** | Solo `16`, Heavy `12+4`, Fleet `1+15`, Snap-Back `16` (`relaunches=0`); `6/6` adversarial isolation controls refuted (`ovf=81`, `zero=82`, `xslot=83`, `acausal=84`, `no_int=85`, `va=86`). |
| **M2+M3 · Machine-Code Megakernel Compiler** ([src/synapse_megac.om](src/synapse_megac.om)) | **PASS (`nvdisasm SM121 bad=0`)** | `16,008 B` static ELF compiles `272 B` `.syn` → `1,232 B` `elastic_16row_megakernel.sass.bin` (`77` SM121 insns, `32× OMMA.SF.SP.168128`, `5× MUFU RSQ/EX2/RCP`, `4× MEMBAR.ALL.SYS`, aligned `LDG.E.STRONG.SYS`/`STG.E`). **`nvdisasm -b SM121`: `bad=0`, `XID_DELTA=0`**. M3 Poison Control: `+1000.0` droid KV poison → **`0/96` diff on interactive rows `0..11` (`ZERO_LEAK`)**. Companion `elastic16/` adds 48-SM `k_mega16_full.sass` (`2,000` insns, `bad=0`), `k_mega16_t175.sass` (`1.75 bpw` ternary → `OMMA.SF.16864`, `bad=0`), and 48-SM cooperative simulator (`M2_SIM_48SM_MEGA_SHELL: PASS`). |
| **M4 · `OMZ1` Ultra-Compressed Slab Packer** ([src/synapse_slab_pack.om](src/synapse_slab_pack.om)) | **PASS (Live Spark Models)** | `9,464 B` static ELF + `elastic16/src/omz_pack_{golden,bonsai}.om`: lossless Ternary `{-1,0,+1}` → NVFP4 `E2M1` (`3/3`, `err=0`), `OM4` 2:4-sparse (`0.375 B/w` = `5.33×` vs BF16). Compressed real Spark `omega-llm-golden` (`380.0 MB OLLMCK02`) → `15.56 MB` NVFP4 (`24.4×`) & `3.86 MB` `1.75 bpw` ternary (`98.4×`) and `Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf` (`5.9 GB GGUF v3`, `866` tensors, `209,920,000` `1.75 bpw` blocks = `26.87B` ternary weights, `21.6 ms/pass`). |
| **M5 · Zero-Stack Elastic HTTP/SSE + Droid Gateway** ([src/synapse_gateway.om](src/synapse_gateway.om)) | **PASS (Live HTTP/SSE)** | `24,132 B` (`23.6 KiB`) static Linux AArch64 ELF running live on Spark `:18195` (`GET /` 16-row Studio UI, `GET /health`, `GET /mailbox`, `POST /droid/attach`, `POST /droid/detach`, `POST /v1/chat/completions` JSON + SSE). Verified live Solo `16` → Heavy `12+4` → Snap-Back `16` (`relaunches=0`, `extra_weight_reads=0`). |
| **Direct 1P Kernel Compiler (`synapsec`)** ([src/synapsec.om](src/synapsec.om)) | **PASS (`nvdisasm SM121 bad=0`)** | `22,568 B` static ELF: `176 B` `.syn` → `1,728 B` `gemm_1p_dram.sass.bin` (**bit-identical** to `omega-crystal-1p/build/gtrain4sp_live.sass.bin`), `2,976 B` `gemm_1p_unroll4` (`64× OMMA`), `2,256 B` `gemm_1p_burst` (`64× OMMA`); `nvdisasm -b SM121` `bad=0`, `XID_DELTA=0`, `8/8` negative controls refuted. |
| **Omega Principia `OMSC01` Capsule** ([src/synapse_capsule.om](src/synapse_capsule.om)) | **PASS (2-Node Bit-Exact)** | `672 B` sealed Goldilocks $\mathbb{F}_p$ capsule (`root=0x1d06cdfd32d73f92`, `10` stages `S0..S9`, `6/6` tamper/audit controls refuted `rc=61..66`). |
| **Lean 4 Formal Proofs** ([SynapseProofs.lean](proofs/SynapseProofs.lean) + [ElasticAccordionProofs.lean](proofs/ElasticAccordionProofs.lean) + [ElasticAccordion16.lean](elastic16/proofs/ElasticAccordion16.lean)) | **PASS (`30/30` Theorems)** | Spark Lean 4: `30/30` theorems (`8/8` broken-model negative controls refuted), `sorry_count=0`, `native_decide_count=0`, `#print axioms: [propext, Classical.choice, Quot.sound]` only. |
| **Live GB10 VFIO Silicon Dispatch** ([src/synapse_live.om](src/synapse_live.om) + [src/synapse_mega_live.om](src/synapse_mega_live.om)) | **`FULL_WORKLOAD_GPU_PASS`** | Live DGX Spark GB10 VFIO (`workload_kind=gemm`, `gemm_shape=4096x4096x4096`, `payload_bytes=262144`, `NVIDIA_MODS=0`, `XID_DELTA=0`, `32 GiB` persistent VFIO arena via `omega-vfio-elastic-32g`): peak `OMMA.SF.SP.168128` **`1,000.32 TFLOP/s` (`1.0003 PFLOP/s`)**; `synapse_live` (`zero_asm=1`) **`gemm_1p_burst` = `931.15 TFLOP/s`**, **`gemm_1p_unroll4` = `922.82 TFLOP/s`**, **`gemm_1p_dram` = `883.28 TFLOP/s`** (`checked=1552 bad=0`); `synapse_mega_live` **`elastic_16row_megakernel.sass.bin`** PASS live (`solo16=168.9 µs`, `split12_4=163.4 µs`, `snapback16=160.7 µs`, `fault=0x00000000`) + **`1.75 bpw` Ternary → `OMMA.SF.16864`** (`19.2 µs`, `fault=0x00000000`). |
| **`OMZ-VQ05-S64` Sub-1-Bit Native Tensor Core Kernel** ([src/emit_mega16_vq05_s64.om](src/emit_mega16_vq05_s64.om) + [src/test_vq05_s64_live.om](src/test_vq05_s64_live.om) + [src/omz_vq05_real_bonsai.om](src/omz_vq05_real_bonsai.om)) | **`FULL_WORKLOAD_GPU_PASS`** | True physical **`0.625 bpw`** in DRAM (`0.50 bpw` L1 `VQ256` codebook indices + `0.125 bpw` shared-64 UE4M3 scale = **`25.6×` smaller than BF16**, `2.10 GB` for all `26.87B` params of Bonsai-27B) executing **4× pipelined `OMMA.SF.16864` Tensor Cores** natively (`workload_kind=gemm`, `gemm_shape=16x17408x5120`, `payload_bytes=6963200`, `NVIDIA_MODS=0`, `XID_DELTA=0`, `fault=0x00000000`): **`16×5120×5120`** (`2.05 MB` DRAM) in **`25.22 µs`** (**`33.27 TFLOP/s`**, **`2,079 GB/s` BF16-eq**); **`16×17408×5120`** (`6.96 MB` DRAM, `89.1M` params) in **`82.13 µs`** (**`34.73 TFLOP/s`**, **`2,171 GB/s` BF16-eq**, `7.95×` LPDDR5X bus); real `Ternary-Bonsai-2.5-27B` `512×5120` slice (`2.62M` real weights compressed `5,242,880` → `206,848` bytes = `0.631 bpw` / `25.35×`, `cos_sim=0.654`) verified **`8,192 / 8,192` BIT-EXACT (`bad=0`)** vs CPU FP32 on live GB10 silicon. Companion [src/synapse_e_extreme.om](src/synapse_e_extreme.om) compresses 1-PFLOP `.syn` apps lossless to `23-byte`–`26-byte` bitstreams (`53×`–`114×` vs SASS, `BIT_EXACT_PASS`). |

---

## Quick Start

```sh
# Run the full 6-stage verification gate (M1..M5 + OMSC01 + nvdisasm + 19/19 Lean 4 theorems)
sh gate.sh

# Launch the 24 KB Elastic 16-Row HTTP/SSE + Droid Gateway on Spark (:18195)
./build/synapse_gateway
```

## License

Licensed under **Apache-2.0 WITH LLVM-exception** (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).
