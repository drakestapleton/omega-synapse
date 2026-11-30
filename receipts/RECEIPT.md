# Omega Synapse v0.1 Verification Receipt

- **Date (UTC):** `2026-11-30T18:15Z`
- **Nodes:** Apple Silicon MacBook (`Darwin/arm64`) + DGX Spark (`Linux/aarch64`, 20-core Grace + GB10 `sm_121`)
- **Zero-C / Zero-Asm Purity:** `0` `.c`/`.h`/`.s`/`.s2`/`.asm` files in `src/`; `0` `nvidia*` kernel modules loaded on Spark (`XID_DELTA=0`).

## 1. 2-Node Bit-Exact Artifact Checksums (`Darwin/arm64 == Linux/aarch64`)

| Artifact | Size (B) | SHA-256 |
|---|---:|---|
| `build/synapse_v1.omp` | `672` | `9a5c21b307e5d74ff6228967a2997a9f21cb5a5a226c6e0033affb434c844849` |
| `build/gemm_1p_dram.syn` | `176` | `b579f8ba20df14d54791fc5fed576990b6bf2c02ad27032ccd652fa884b1959a` |
| `build/gemm_1p_unroll4.syn` | `176` | `94ca20b313ed6b812cfcdfac43c3551589508a081c361152e9c111bc0f76d6be` |
| `build/gemm_1p_burst.syn` | `160` | `d1f31a250b0864d3b8d4e0255a1b925b1019262a3575cec8414c3e88ae7e4f5b` |
| `build/gemm_1p_dram.sass.bin` | `1,728` | `66cc6c9b10bc1df74ae0f79e42656531a70b9a6d1d2545e7232072f1883321af` |
| `build/gemm_1p_unroll4.sass.bin` | `2,976` | `233e3f8fc58412d5e17d0a73dfa20ff143ac7b2f0442336d248b6f17c058c0de` |
| `build/gemm_1p_burst.sass.bin` | `2,256` | `d80cedcf94c19a8ebfaf6864a431e63ff59d22fc240f4027d27d9d61f60ddfd8` |

## 2. Verification Summary

- **`synapsec` (`22,568 B` static ELF):** `PASS` (`3/3` kernels compiled, `8/8` adversarial negative controls refuted: `61, 64, 65, 66, 67, 68, 69, 70`, bit-identical to `omega-crystal-1p/build/gtrain4sp_live.sass.bin`).
- **`nvdisasm -b SM121`:** `MICROKERNEL_SASS_PASS` (`bad=0` across all 3 binaries: `16`, `64`, `64` `OMMA.SF.SP.168128` instructions, `XID_DELTA=0`).
- **`synapse_capsule` (`8,924 B` static ELF):** `PASS` (`672 B` `OMSC01` Goldilocks capsule, `root=0x1d06cdfd32d73f92`, `6/6` negative controls refuted: `61..66`).
- **Lean 4.36.0 (`proofs/SynapseProofs.lean`):** `PASS` (`10/10` theorems, `sorry_count=0`, `native_decide_count=0`, `#print axioms: [propext, Quot.sound]` with `8/10` `[]` and `2/10` `[propext, Quot.sound]`, `4/4` broken-model controls).
- **`synapse_serve` (`16,260 B` static ELF, Spark `:18195`):** `PASS` (`GET /` `200 OK` `2,645 B`, `GET /health` `200 OK`, `POST /v1/chat/completions` `200 OK` across compile/math/OMSC01 prompts).
- **Live GB10 VFIO Dispatch (`synapse_live`):** `BLOCKED_HARDWARE` (`XID_DELTA=0`; `csz=100` rejected with `status=22`, active compute channel `0xcec0` on `PID 213603` returned `status=71, fault=0x0` timeout identically on `synapse_live`, `gtrain4sp_live`, and `test_gb10_hmma`).
