# Elastic 16-Row SM121 Megakernel ABI (`SYNAPSE-ACCORDION v1.0`)

**SPDX-License-Identifier:** `Apache-2.0 WITH LLVM-exception`

## 1. 320-Byte Lock-Free Mailbox (5 Cache Lines in VFIO SHM)

| Cache Line | Byte Range | Fields | Purpose |
|---:|---|---|---|
| **CL0** | `0..63` | `doorbell_seq (u64)`, `done_seq (u64)`, `active_rows (u32)`, `flags (u32)`, `slab_va (u64)`, `kv_va (u64)`, `n_layers (u32)`, `d_model (u32)`, `reserved (16 B)` | Atomic wake/done handshake (`ld.global.cv` spin-poll) + static arena pointers |
| **CL1** | `64..127` | `token_id[16]` (`u32 × 16`) | Input token ID for each of the 16 Tensor Core rows |
| **CL2** | `128..191` | `slot_pos[16]` (`u32 × 16`, `(kv_slot << 20) | seq_pos`) | Hardware isolation — each row reads/writes strictly its own `kv_slot` (`0..4095`) |
| **CL3** | `192..255` | `draft_mask[16]` (`u16 × 16` at `192..223`) + `temp_q8[16]` (`u16 × 16` at `224..255`) | Causal parent bitmask for speculative draft rows sharing a `kv_slot` |
| **CL4** | `256..319` | `out_token[16]` (`u32 × 16`) | Winning next token per row, selected on-chip by SM 0 |

## 2. Elastic "Accordion" Row Allocation Policy

- **Solo (`k = 0` droids):** Interactive user gets all **16 rows** (`1` live + `15` speculative MTP/tree draft tokens).
- **Interactive + `k` droids (`1 <= k <= 15`):** Interactive stream gets `16 - k` rows (or weighted `12 + 4` for 1 heavy droid); each droid executes in its own isolated `kv_slot` on the exact same weight read (`0` extra LPDDR5x traffic).
- **Hardware Isolation Gate:**
  - `slot_pos[r] >> 20` identifies `kv_slot[r]`.
  - For every bit `j` set in `draft_mask[r]`: **`j < r`** (strictly causal) AND **`kv_slot[j] == kv_slot[r]`** (strictly zero cross-slot KV leakage).
  - Non-overloaded error codes: `81` (`ERR_ROW_OVERFLOW`), `82` (`ERR_ZERO_ROWS`), `83` (`ERR_CROSS_SLOT_MASK`), `84` (`ERR_ACAUSAL_MASK`), `85` (`ERR_NO_INTERACTIVE`), `86` (`ERR_UNALIGNED_VA`).

## 3. Ultra-Compressed `OMZ1` (`model.slab`) Weight Container

- **Header (`64 B`):** `magic = "OMZ1SLAB"`, `version = 1`, `src_format` (`1 = OLLMCK02`, `2 = GGUF_PTQ1_0`), `quant_mode` (`1 = NVFP4_E2M1_TERNARY`, `2 = OM4_2OF4_SPARSE`), `n_layers`, `d_model`, `n_heads`, `n_kv_heads`, `d_ff`, `vocab_size`, `raw_bytes`, `slab_bytes`, `fnv64_digest`.
- **Compression:** Ternary `{-1, 0, +1}` maps losslessly to `NVFP4 E2M1` (`0x0`, `0x2`, `0xA`) or 2:4-sparse `OM4` (`3 bits/weight` active + `1 bit/weight` metadata = `0.375 B/weight`), fitting **Ternary-Bonsai-2.5-27B** (`5.9 GB` → `21.6 ms` per weight pass on GB10's `273 GB/s` LPDDR5x) and **omega-llm-golden** (`363 MB` → `1.33 ms` per pass).
