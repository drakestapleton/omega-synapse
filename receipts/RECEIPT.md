# Omega Synapse v0.1 + Elastic 16-Row SM121 Megakernel (M1–M5) Verification Receipt

- **Date (UTC):** `2026-11-30T18:25Z`
- **Nodes:** Apple Silicon MacBook (`Darwin/arm64`) + DGX Spark (`Linux/aarch64`, 20-core Grace + GB10 `sm_121`)
- **Purity:** `0` `.c`/`.h`/`.s`/`.s2`/`.asm` files in `src/`; `0` `nvidia*` kernel modules loaded on Spark (`XID_DELTA=0`).

## Verified Results

- **M1 (`synapse_m1_accordion`):** `PASS` — 320-byte Lock-Free Mailbox, Solo `16` / Heavy `12+4` / Fleet `1+15` / Snap-Back `16` (`relaunches=0`), `6/6` isolation controls refuted (`81..86`).
- **M2+M3 (`synapse_megac`, `16,008 B` static ELF):** `MICROKERNEL_SASS_PASS` — `272 B` `.syn` → `1,232 B` `elastic_16row_megakernel.sass.bin` (`77` SM121 insns, `32× OMMA.SF.SP.168128`, `5× MUFU RSQ/EX2/RCP`, `4× MEMBAR.ALL.SYS`, `nvdisasm -b SM121` `bad=0`, `XID_DELTA=0`); M3 Poison Control `+1000.0` droid KV → `0/96` diff on interactive rows `0..11`.
- **M4 (`synapse_slab_pack`, `9,464 B` static ELF):** `PASS` — lossless Ternary→NVFP4 (`3/3`, `err=0`), `OM4` 2:4-sparse (`0.375 B/w`); packed real Spark `omega-llm-golden` (`363 MB OLLMCK02`, `d0=4096`) and `Ternary-Bonsai-2.5-27B-PTQ1_0-mtp.gguf` (`5.9 GB GGUF v3`, `866` tensors, `49` KV, `21.6 ms/pass`).
- **M5 (`synapse_gateway`, `24,132 B` static ELF):** `PASS` — live Spark `:18195` (tunneled to `127.0.0.1:18195`), verified `GET /` (`200 OK`, `3,932 B`), `GET /health`, `POST /droid/attach?heavy=1` (`12+4`), `POST /droid/detach` (Snap-Back `16`), and `POST /v1/chat/completions` SSE (`text/event-stream`, `[DONE]`).
- **`synapsec` (`22,568 B` static ELF) + `synapse_capsule` (`8,924 B` static ELF):** `MICROKERNEL_SASS_PASS` — bit-identical to `gtrain4sp_live.sass.bin`, `nvdisasm -b SM121` `bad=0`, `XID_DELTA=0`, `8/8` compiler controls + `6/6` `OMSC01` capsule controls (`root=0x1d06cdfd32d73f92`).
- **Lean 4.36.0 (`SynapseProofs.lean` + `ElasticAccordionProofs.lean`):** `PASS` — `19/19` theorems, `sorry_count=0`, `native_decide_count=0`, `#print axioms: [propext, Classical.choice, Quot.sound]` (`14/19` `[]`, `5/19` standard core axioms only), `7/7` broken-model negative controls refuted.
- **Live GB10 VFIO Dispatch (`synapse_live`):** `BLOCKED_HARDWARE` (`XID_DELTA=0`; `csz=100` rejected `status=22`; running `PID 213603` channel `0xcec0` returned `status=71, fault=0x0` timeout identically on `synapse_live`, `gtrain4sp_live`, and `test_gb10_hmma`).
