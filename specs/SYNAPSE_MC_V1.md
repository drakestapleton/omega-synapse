# Omega Synapse Machine-Code Sub-Language Specification (`SYNAPSE-MC v0.1`)

**SPDX-License-Identifier:** `Apache-2.0 WITH LLVM-exception`

## 1. Purpose: Zero Assembly, 100% Tensor Core

**Omega Synapse** is a closed, binary **machine-code sub-language of Omega (`OM-2`)** targeting the NVIDIA Blackwell GB10 (`sm_121`) **1 PFLOP 2:4-sparse NVFP4 Tensor Core pipe** (`OMMA.SF.SP.168128.F32.E2M1.E2M1.UE4M3.4X`).

- **Zero assembly (`asm2` removed):** Synapse programs are never written in text assembly, never parsed as mnemonics, and never resolved through a symbol table.
- **Machine-code-to-machine-code compiler (`synapsec.om`):** Reads fixed-width **128-bit binary Synapse op-words** (`.syn`) and emits **128-bit SM121 SASS machine words** (`.sass.bin`) directly for `/dev/vfio/20` (zero C, zero `gcc`, zero PTX, zero LLVM, zero CUDA, zero `nvidia.ko`).
- **Tensor-Core-only fast path:** Any program that emits zero `OMMA.SF.SP.168128` ops, violates 4-register alignment, exceeds Blackwell's reserved-register ceiling (`R125`), overflows GB10's 24 MiB L2 budget, or breaks `K % 128 == 0` alignment is rejected fail-closed at compile time.

---

## 2. Binary Container Format (`.syn` — Little-Endian)

### 2.1 Header (`32` bytes, offset `0..31`)

| Offset | Type | Field | Constraint |
|---:|---|---|---|
| `0` | `u64` | `magic` | Must equal `0x31303030504e5953` (`"SYNP0001"` LE); else `ERR_BAD_MAGIC (61)` |
| `8` | `u32` | `version` | Must equal `1`; else `ERR_BAD_VERSION (62)` |
| `12` | `u32` | `flags` | `bit 0`: DRAM-backed, `bit 1`: 2x unroll, `bit 2`: 4x unroll, `bit 3`: Reg burst |
| `16` | `u32` | `op_count` | Must satisfy `1 <= op_count <= 256`; else `ERR_ZERO_OPS (63)` |
| `20` | `u32` | `k_tiles` | Number of 128-element K-tiles (`K = k_tiles * 128`); must be `>= 1`, else `ERR_K_ALIGN (68)` |
| `24` | `u32` | `n_regs` | Declared warp GPR budget (`32 <= n_regs <= 128`); all emitted regs must be `< n_regs - 2` (`<= 125`), else `ERR_REG_CEILING (65)` |
| `28` | `u32` | `l2_kib` | Declared L2 working set in KiB; must be `<= 24576` (24 MiB GB10 L2), else `ERR_L2_BUDGET (67)` |

### 2.2 Fixed 128-Bit Machine Op-Words (`16` bytes each, offset `32 + 16*i`)

| Offset | Type | Field | Meaning |
|---:|---|---|---|
| `+0` | `u16` | `opcode` | Closed Tensor-Core opcode (`0x0001..0x000A`); any other value → `ERR_UNKNOWN_OP (64)` |
| `+2` | `u16` | `flags` | Unroll factor, scoreboard/wait mask, or predicate selector |
| `+4` | `u32` | `a0` | Primary register / buffer / tile operand |
| `+8` | `u32` | `a1` | Secondary packed operand (`lo16`, `hi16`) |
| `+12` | `u32` | `a2` | Tertiary packed operand (`lo16`, `hi16`) |

---

## 3. Closed Tensor-Core Opcode Table

| Opcode | Name | Direct SM121 SASS Lowering | Compile-Time Gate |
|---:|---|---|---|
| `0x0001` | `SYN_PROLOGUE_GB10` | `LDC` base + `S2R` `tid/ctaid` + `wid` + per-lane DRAM ptrs (`R52:53`, `R54:55`) + `ktiles` load (`R57`) + zero `R16..R47` | `n_regs >= 96` |
| `0x0002` | `SYN_PREFETCH_BUF` | Async `2 × LDG.E.128` + `3 × LDG.E.32` into ping-pong bank `a0 ∈ {0, 1}` (`sb0` or `sb2`) | `a0 <= 1`, 4-aligned regs |
| `0x0003` | `SYN_KLOOP_BEGIN` | Records numeric instruction index `loop_top` (no symbols) | Must not already be in a loop (`ERR_UNBALANCED_LOOP = 69`) |
| `0x0004` | `SYN_OMMA_SP_PAIR` | Emits `flags` (`1..8`) software-pipelined 2-K-tile ping-pong pairs (`16 × OMMA.SF.SP.168128` + `10 × LDG.E` per pair = `524,288 × flags` FLOPs/warp) | `1 <= flags <= 8` (`ERR_BAD_UNROLL = 72`) |
| `0x0005` | `SYN_OMMA_SP_BURST` | Emits `a0` (`1..16`) 8-acc interleaved `OMMA.SF.SP.168128` compute groups (zero DRAM stalls; `262,144 × a0` FLOPs/warp) | `1 <= a0 <= 16`, `a1 <= 1` |
| `0x0006` | `SYN_OMMA_SP_1` | Emits 1 raw `OMMA.SF.SP.168128` (`rd=a0`, `ra=a1&0xffff`, `rb=a1>>16`, `resa=a2&0xffff`, `rsb=a2>>16`, `wt=flags`) | `rd%4==0`, `ra%4==0`, `rb%2==0`, `resa%2==0`, all `<= n_regs - 3` (`ERR_ALIGN_LDG128 = 66` / `ERR_REG_CEILING = 65`) |
| `0x0007` | `SYN_KLOOP_END` | Emits `IADD3 R57, R57, -1` + `ISETP.GE P0, R57, 1` + `@P0 BRA loop_top` (pure numeric PC-relative delta) | Must match open `SYN_KLOOP_BEGIN` (`ERR_UNBALANCED_LOOP = 69`) |
| `0x0008` | `SYN_DRAIN_TC` | Drains `sb0 | sb2` + 29-cycle `OMMA.SF.SP.168128` writeback pipeline (`6 × NOP`) | — |
| `0x0009` | `SYN_EPILOGUE_STG` | Predicated `STG.E.128` (`lane 0` → `R16..19`, `lane 31` → `R44..47`) + `EXIT` + self-loop guard | — |
| `0x000A` | `SYN_GUARD_2OF4` | Validates 2:4 sparse metadata selector (`a0 < 4`), quad active count (`a1 <= 2`), and K alignment (`a2 % 128 == 0`) | `ERR_BAD_SEL (71)` / `ERR_K_ALIGN (68)` |

---

## 4. Non-Overloaded Compile-Time Error Codes

| Code | Name | Trigger |
|---:|---|---|
| `61` | `ERR_BAD_MAGIC` | Header magic != `"SYNP0001"` |
| `62` | `ERR_BAD_VERSION` | Header version != `1` |
| `63` | `ERR_ZERO_OPS` | `op_count == 0` or `op_count > 256` |
| `64` | `ERR_UNKNOWN_OP` | Opcode outside `0x0001..0x000A` (blocks non-TC scalar escape hatches) |
| `65` | `ERR_REG_CEILING` | Register `>= n_regs - 2` or `n_regs > 128` (Blackwell top-2 reserved GPR guard) |
| `66` | `ERR_ALIGN_LDG128` | Unaligned `OMMA` / `LDG.E.128` register (`rd%4!=0`, `ra%4!=0`, `rb%2!=0`, `resa%2!=0`) |
| `67` | `ERR_L2_BUDGET` | `l2_kib > 24576` (exceeds GB10 24 MiB L2) |
| `68` | `ERR_K_ALIGN` | `k_tiles == 0` or `K % 128 != 0` |
| `69` | `ERR_UNBALANCED_LOOP` | Unmatched or nested `SYN_KLOOP_BEGIN` / `SYN_KLOOP_END` |
| `70` | `ERR_NO_TC_OPS` | Program compiles with `0` `OMMA.SF.SP.168128` instructions |
| `71` | `ERR_BAD_SEL` | Invalid 2:4 sparse selector (`>= 4`) or dense quad (`nz > 2`) |
| `72` | `ERR_BAD_UNROLL` | Invalid unroll / burst count (`0` or out of range) |

---

## 5. GB10 1 PFLOP Roofline & Unroll Scaling

Each `OMMA.SF.SP.168128.F32.E2M1.E2M1.UE4M3.4X` executes $2 \times 16 \times 8 \times 128 = 32{,}768$ sparse FP4 FLOPs per warp instruction:
- **1× Ping-Pong Pair (`16` OMMAs/branch):** $16 \times 32{,}768 = 524{,}288$ FLOPs/warp/branch (`4,194,304` FLOPs/CTA/branch across 8 warps), paying `25` scalar loop-control cycles per `16` OMMAs.
- **4× Unrolled Ping-Pong (`64` OMMAs/branch):** $64 \times 32{,}768 = 2{,}097{,}152$ FLOPs/warp/branch (`16,777,216` FLOPs/CTA/branch), cutting branch/predicate overhead by **$4\times$** while keeping `n_regs = 96` (`<= 125`) and `LDG.E.128` fully overlapped on `sb0`/`sb2`.
- **Register-Resident Compute Burst (`8 × 8 = 64` OMMAs/branch, `0` DRAM loads inside loop):** Measures the pure GB10 `OMMA.SF.SP.168128` 1 PFLOP silicon ceiling with zero LPDDR5x/C2C stalls.
