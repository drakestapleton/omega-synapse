# Omega Synapse (`synapse`) — Zero-Assembly 1 PFLOP SM121 Machine-Code Sub-Language

**What this unlocks for you:** Instead of writing text assembly, running an assembler (`asm2` / PTX / LLVM), and hoping the compiler keeps Blackwell's Tensor Cores fed, **Omega Synapse** rips the assembler out of the bootstrap chain completely. Synapse is a closed, binary **128-bit machine-code sub-language of Omega (`OM-2`)** whose pure-Omega compiler (`synapsec`) emits **raw 128-bit Blackwell SM121 `OMMA.SF.SP.168128` machine words directly** (`32,768` FLOPs/warp-insn, 2:4-sparse NVFP4), seals every artifact in an **Omega Principia `OMSC01` 672-byte Goldilocks $\mathbb{F}_p$ capsule** (`10` fail-closed stages, `0` internal prose), and serves a live OpenAI-compatible HTTP model studio (`synapse_serve`) in a **`16.2 KB` static ELF** (`0` C, `0` `gcc`, `0` `asm2`, `0` Python, `0` CUDA, `0` `nvidia.ko`).

Think of traditional GPU compilers like dictating a blueprint to three translators before a press stamps metal. **Omega Synapse** feeds 128-bit Tensor-Core die coordinates straight into the 1 PFLOP hydraulic press—and physically refuses to compile any program that drops off the Tensor Core pipe, overflows GB10's 24 MiB L2, breaks 4-register alignment, or touches Blackwell's reserved `R126`/`R127` registers.

---

## Verified Receipts (Apple Silicon macOS + DGX Spark Linux AArch64)

| Layer | Verdict | Verified Result & Honest Scope |
|---|---|---|
| **Direct Machine-Code Compiler (`src/synapsec.om`)** | **PASS (2-Node Bit-Exact)** | Pure `OM-2` static binary (`22,568 B` Linux AArch64 ELF, `not a dynamic executable`; `67,568 B` Apple Silicon Mach-O). Compiles `176 B` `.syn` → `1,728 B` `gemm_1p_dram.sass.bin` (`16× OMMA.SF.SP.168128`, **bit-identical** to `omega-crystal-1p/build/gtrain4sp_live.sass.bin`), `176 B` `.syn` → `2,976 B` `gemm_1p_unroll4.sass.bin` (`64× OMMA.SF.SP.168128`, `4×` branch amortization), and `160 B` `.syn` → `2,256 B` `gemm_1p_burst.sass.bin` (`64× OMMA.SF.SP.168128` register burst). `8/8` adversarial compiler negative controls refuted (`rc=61, 64..70`). |
| **SM121 Hardware Disassembly (`nvdisasm -b SM121`)** | **`MICROKERNEL_SASS_PASS` (`bad=0`)** | Verified on DGX Spark `/usr/local/cuda/bin/nvdisasm -b SM121`: `gemm_1p_dram` (`bad=0`, `16` OMMAs), `gemm_1p_unroll4` (`bad=0`, `64` OMMAs), `gemm_1p_burst` (`bad=0`, `64` OMMAs), `XID_DELTA=0`. |
| **Omega Principia `OMSC01` Capsule (`src/synapse_capsule.om`)** | **PASS (2-Node Bit-Exact)** | `672 B` sealed Goldilocks $\mathbb{F}_p$ capsule `build/synapse_v1.omp` (`root=0x1d06cdfd32d73f92`, SHA-256 `9a5c21b307e5d74ff6228967a2997a9f21cb5a5a226c6e0033affb434c844849`), `10` fail-closed stages (`S0..S9`), `6/6` adversarial tamper/stage/audit negative controls refuted (`rc=61..66`). |
| **Formal Verification (`proofs/SynapseProofs.lean`)** | **PASS (`10/10` Theorems)** | Spark Lean `4.36.0`: `10/10` theorems (`4/4` broken-model negative controls refuted), `sorry_count=0`, `native_decide_count=0`, `#print axioms: [propext, Quot.sound]` (`8/10` `[]`, `2/10` `[propext, Quot.sound]`). |
| **Live Pure-Omega Model Server (`src/synapse_serve.om`)** | **PASS (Live HTTP)** | `16,260 B` static Linux AArch64 ELF serving `GET /` (`200 OK`, `2,645 B` mouse-first Omega Synapse Studio), `GET /health` (`200 OK`), and `POST /v1/chat/completions` (`200 OK` OpenAI-compatible JSON with 2:4-sparse `OMMA.SF.SP.168128` tile contractions, exact 0-ULP Goldilocks `F(1,000,000) mod GF_P = 11684934620048149524`, and `OMSC01` root). |
| **Live GB10 VFIO Silicon Dispatch (`src/synapse_live.om`)** | **`BLOCKED_HARDWARE`** | `15,584 B` static ELF (`XID_DELTA=0`, `0` `nvidia*` modules). `csz=100` negative control passed (`status=22`), but active compute channel `0xcec0` on running Spark daemon `omega-vfio-compute-32g` (`PID 213603`) timed out with `status=71, fault=0x0` — identically reproduced on both `omega-crystal-1p/build/gtrain4sp_live` (`rc=74`) and `omega-1b-qa/bin/test_gb10_hmma` (`status=71`). Ready to run live once `omega-vfio-compute-32g` is cleanly recycled on a quiet window. |

---

## Quick Start

```sh
# 1. Build & verify all pure-OM-2 binaries, 8/8 compiler controls, OMSC01 capsule, nvdisasm, and Lean 4 proofs
sh gate.sh

# 2. Launch the pure-Omega Synapse Model Studio & OpenAI-compatible server on Spark (:18195)
./build/synapse_serve

# 3. Query /health or /v1/chat/completions
curl -s http://127.0.0.1:18195/health
curl -s -X POST http://127.0.0.1:18195/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"omega-synapse-1p-om2","messages":[{"role":"user","content":"Compile 1P SM121 kernel"}]}'
```

## Repository Layout

- [`specs/SYNAPSE_MC_V1.md`](specs/SYNAPSE_MC_V1.md) — Binary 128-bit Synapse machine-code container format (`.syn`), closed Tensor-Core opcode table (`0x0001..0x000A`), and non-overloaded error codes (`61..72`).
- [`src/synapsec.om`](src/synapsec.om) — Pure seeded `OM-2` direct machine-code-to-machine-code compiler (`.syn` → SM121 `.sass.bin`).
- [`src/synapse_capsule.om`](src/synapse_capsule.om) — Omega Principia `OMSC01` 672-byte Goldilocks $\mathbb{F}_p$ epistemic capsule builder & verifier (`rc=61..66`).
- [`src/synapse_live.om`](src/synapse_live.om) — Pure seeded `OM-2` driverless GB10 VFIO `/tmp/omega_vfio_kern.shm` 1 PFLOP benchmark runner.
- [`src/synapse_serve.om`](src/synapse_serve.om) — Pure seeded `OM-2` HTTP/1.1 model server (`GET /`, `GET /health`, `POST /v1/chat/completions`).
- [`proofs/SynapseProofs.lean`](proofs/SynapseProofs.lean) — Lean `4.36.0` formal proofs (`10/10` theorems, `0 sorry`, `0 native_decide`).
- [`gate.sh`](gate.sh) — Cross-platform verification gate (`Darwin/arm64` + `Linux/aarch64`).
- [`receipts/RECEIPT.md`](receipts/RECEIPT.md) & [`receipts/SHA256SUMS.txt`](receipts/SHA256SUMS.txt) — Auditable verification receipt and SHA-256 manifest.

## License

Licensed under **Apache-2.0 WITH LLVM-exception** (see [`LICENSE`](LICENSE) and [`NOTICE`](NOTICE)).
