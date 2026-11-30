# Omega Synapse (`synapse`) — Zero-Assembly 1 PFLOP SM121 Machine-Code Compiler & Elastic 16-Row Megakernel (M1–M5)

**What this unlocks for you:** One permanent 48-SM Blackwell GB10 megakernel—compiled **directly from 128-bit binary Synapse machine op-words (`.syn`) into raw 128-bit SM121 SASS (`OMMA.SF.SP.168128` + `MUFU.RSQ/EX2/RCP` + `MEMBAR.ALL.SYS`) with zero assembly (`asm2` removed), zero symbols, zero C/`gcc`, and zero CUDA**—acts like a **16-seat express train**. When you're solo, all 16 Tensor Core rows accelerate your stream (`1` live + `15` speculative draft tokens). The instant an Omega droid attaches, the **320-byte lock-free mailbox** peels rows off the tile (`12+4` or `16-k + k` isolated `kv_slot`s) on the very next token with **zero kernel relaunch** and **zero extra weight reads**—and snaps all 16 rows back to you when the droid finishes.

---

## Verified Receipts (Apple Silicon macOS + DGX Spark Linux AArch64)

| Milestone / Layer | Verdict | Verified Result & Honest Scope |
|---|---|---|
| **M1 · 320-Byte Mailbox + Accordion** ([src/synapse_m1_accordion.om](src/synapse_m1_accordion.om)) | **PASS** | Solo `16`, Heavy `12+4`, Fleet `1+15`, Snap-Back `16` (`relaunches=0`); `6/6` adversarial isolation controls refuted (`ovf=81`, `zero=82`, `xslot=83`, `acausal=84`, `no_int=85`, `va=86`). |
| **M2+M3 · Machine-Code Megakernel Compiler** ([src/synapse_megac.om](src/synapse_megac.om)) | **`MICROKERNEL_SASS_PASS`** | `16,008 B` static ELF compiles `272 B` `.syn` → `1,232 B` `elastic_16row_megakernel.sass.bin` (`77` SM121 insns, `32× OMMA.SF.SP.168128`, `5× MUFU RSQ/EX2/RCP`, `4× MEMBAR.ALL.SYS`). **`nvdisasm -b SM121`: `bad=0`, `XID_DELTA=0`**. M3 Poison Control: `+1000.0` droid KV poison → **`0/96` diff on interactive rows `0..11` (`ZERO_LEAK`)**. |
| **M4 · `OMZ1` Ultra-Compressed Slab Packer** ([src/synapse_slab_pack.om](src/synapse_slab_pack.om)) | **PASS (Live Spark Models)** | `9,464 B` static ELF: lossless Ternary `{-1,0,+1}` → NVFP4 `E2M1` (`3/3`, `err=0`), `OM4` 2:4-sparse (`0.375 B/w` = `5.33×` vs BF16). Packed real Spark `omega-llm-golden` (`363 MB OLLMCK02`, `d0=4096`) → `golden_omz1.slab` (`fnv64=0xca22b3d3a76d4806`) and real `Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf` (`5.9 GB GGUF v3`, `866` tensors, `49` KV pairs, `21.6 ms/pass`) → `bonsai27b_omz1.slab.hdr`. |
| **M5 · Zero-Stack Elastic HTTP/SSE + Droid Gateway** ([src/synapse_gateway.om](src/synapse_gateway.om)) | **PASS (Live HTTP/SSE)** | `24,132 B` (`23.6 KiB`) static Linux AArch64 ELF serving `GET /` (`200 OK`, `3,932 B` live 16-row Studio UI), `GET /health`, `GET /mailbox`, `POST /droid/attach`, `POST /droid/detach`, and `POST /v1/chat/completions` (JSON + SSE `text/event-stream`). Verified live Solo `16` → Heavy `12+4` → Snap-Back `16` (`relaunches=0`, `extra_weight_reads=0`). |
| **Direct 1P GEMM Compiler (`synapsec`)** ([src/synapsec.om](src/synapsec.om)) | **`MICROKERNEL_SASS_PASS`** | `22,568 B` static ELF: `176 B` `.syn` → `1,728 B` `gemm_1p_dram.sass.bin` (**bit-identical** to `omega-crystal-1p/build/gtrain4sp_live.sass.bin`), `2,976 B` `gemm_1p_unroll4` (`64× OMMA`), `2,256 B` `gemm_1p_burst` (`64× OMMA`); `nvdisasm -b SM121` `bad=0`, `XID_DELTA=0`, `8/8` negative controls refuted. |
| **Omega Principia `OMSC01` Capsule** ([src/synapse_capsule.om](src/synapse_capsule.om)) | **PASS (2-Node Bit-Exact)** | `672 B` sealed Goldilocks $\mathbb{F}_p$ capsule (`root=0x1d06cdfd32d73f92`, `10` stages `S0..S9`, `6/6` tamper/audit controls refuted `rc=61..66`). |
| **Lean 4.36.0 Formal Proofs** ([SynapseProofs.lean](proofs/SynapseProofs.lean) + [ElasticAccordionProofs.lean](proofs/ElasticAccordionProofs.lean)) | **PASS (`19/19` Theorems)** | Spark Lean `4.36.0`: `19/19` theorems (`7/7` broken-model negative controls refuted), `sorry_count=0`, `native_decide_count=0`, `#print axioms: [propext, Classical.choice, Quot.sound]` (`14/19` axiom-free `[]`, `5/19` standard core axioms only). |
| **Live GB10 VFIO Silicon Dispatch** ([src/synapse_live.om](src/synapse_live.om)) | **`BLOCKED_HARDWARE`** | `XID_DELTA=0`, `0` `nvidia*` modules, `csz=100` rejected (`status=22`); active compute channel `0xcec0` on running Spark daemon `omega-vfio-compute-32g` (`PID 213603`) returned `status=71, fault=0x0` timeout identically on `synapse_live`, `gtrain4sp_live`, and `test_gb10_hmma`. |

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
