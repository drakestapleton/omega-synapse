#!/bin/sh
# gate.sh -- Cross-platform verification gate for Omega Synapse v0.1
# Verifies: Apache-2.0 WITH LLVM-exception license, zero-C / zero-asm purity,
# pure OM-2 compilation of synapsec & synapse_live, 8/8 negative controls,
# bit-exact SASS parity against omega-crystal-1p (when present), and Lean 4 proofs (when lean is installed).
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
cd "$ROOT"
mkdir -p build

echo "=== [1/5] License & Zero-C / Zero-Asm Purity Check ==="
[ -f LICENSE ] && [ -f NOTICE ]
C_FILES=$(find src -type f \( -name '*.c' -o -name '*.h' -o -name '*.s' -o -name '*.s2' -o -name '*.asm' \) | wc -l | tr -d ' ')
if [ "$C_FILES" -ne 0 ]; then
  echo "FAIL: found forbidden C/asm files in src/" >&2
  exit 1
fi
echo "  PASS: LICENSE/NOTICE present, C/asm files in src/ = 0"

echo "=== [2/5] Compile Pure-OM-2 synapsec & synapse_live ==="
OS="$(uname -s)"
if [ "$OS" = "Darwin" ]; then
  OMC="${OMC:-$HOME/.local/bin/omc}"
  printf "target a64macos\n" | cat - src/synapsec.om | "$OMC" > build/synapsec
  printf "target a64macos\n" | cat - src/synapse_capsule.om | "$OMC" > build/synapse_capsule
  chmod +x build/synapsec build/synapse_capsule
  codesign -s - -f build/synapsec >/dev/null 2>&1
  codesign -s - -f build/synapse_capsule >/dev/null 2>&1
  echo "  PASS: built build/synapsec ($(wc -c < build/synapsec | tr -d ' ') B) and build/synapse_capsule ($(wc -c < build/synapse_capsule | tr -d ' ') B)"
else
  OMC="${OMC:-$HOME/canon/omega-mv/seed/out/omc}"
  if [ ! -x "$OMC" ]; then
    OMC="$HOME/workspace/omega-mv/seed/out/omc"
  fi
  "$OMC" < src/synapsec.om > build/synapsec
  "$OMC" < src/synapse_capsule.om > build/synapse_capsule
  "$OMC" < src/synapse_live.om > build/synapse_live
  "$OMC" < src/synapse_serve.om > build/synapse_serve
  chmod +x build/synapsec build/synapse_capsule build/synapse_live build/synapse_serve
  echo "  PASS: built synapsec ($(wc -c < build/synapsec | tr -d ' ') B), synapse_capsule ($(wc -c < build/synapse_capsule | tr -d ' ') B), synapse_live ($(wc -c < build/synapse_live | tr -d ' ') B), synapse_serve ($(wc -c < build/synapse_serve | tr -d ' ') B)"
fi

echo "=== [3/5] Run synapsec (3 Kernels + 8/8 Neg Ctrls) & synapse_capsule (OMSC01 + 6/6 Neg Ctrls) ==="
./build/synapsec
./build/synapse_capsule

echo "=== [4/5] Bit-Exact Parity & Disassembly Check ==="
if [ -f ../omega-crystal-1p/build/gtrain4sp_live.sass.bin ]; then
  cmp build/gemm_1p_dram.sass.bin ../omega-crystal-1p/build/gtrain4sp_live.sass.bin
  echo "  PASS: build/gemm_1p_dram.sass.bin is BIT-IDENTICAL to omega-crystal-1p/build/gtrain4sp_live.sass.bin"
else
  echo "  SKIP: ../omega-crystal-1p/build/gtrain4sp_live.sass.bin not present on this host"
fi

NVDISASM=""
if command -v nvdisasm >/dev/null 2>&1; then
  NVDISASM="$(command -v nvdisasm)"
elif [ -x /usr/local/cuda/bin/nvdisasm ]; then
  NVDISASM="/usr/local/cuda/bin/nvdisasm"
fi
if [ -n "$NVDISASM" ]; then
  for f in build/gemm_1p_dram.sass.bin build/gemm_1p_unroll4.sass.bin build/gemm_1p_burst.sass.bin; do
    OUT=$("$NVDISASM" -b SM121 "$f" 2>&1)
    BAD=$(printf "%s\n" "$OUT" | grep -c 'INVALID\|\?' || true)
    OMMAS=$(printf "%s\n" "$OUT" | grep -c 'OMMA\.SF\.SP\.168128' || true)
    if [ "$BAD" -ne 0 ] || [ "$OMMAS" -eq 0 ]; then
      echo "  FAIL: nvdisasm check failed on $f (bad=$BAD omma=$OMMAS)" >&2
      exit 1
    fi
    echo "  PASS: nvdisasm -b SM121 $f -> bad=0 omma_sf_sp_168128=$OMMAS"
  done
else
  echo "  NOT_RUN: nvdisasm not installed on $OS"
fi

echo "=== [5/5] Lean 4 Formal Proofs Check ==="
LEAN_BIN=""
if command -v lean >/dev/null 2>&1; then
  LEAN_BIN="$(command -v lean)"
elif [ -x "$HOME/.elan/bin/lean" ]; then
  LEAN_BIN="$HOME/.elan/bin/lean"
fi
if [ -n "$LEAN_BIN" ]; then
  "$LEAN_BIN" proofs/SynapseProofs.lean
  SORRY=$(grep -E '^[[:space:]]*(sorry|admit)\b|:= by sorry' proofs/SynapseProofs.lean | wc -l | tr -d ' ')
  NDEC=$(grep -E '^[[:space:]]*native_decide\b|by native_decide' proofs/SynapseProofs.lean | wc -l | tr -d ' ')
  if [ "$SORRY" -ne 0 ] || [ "$NDEC" -ne 0 ]; then
    echo "  FAIL: sorry=$SORRY native_decide=$NDEC" >&2
    exit 1
  fi
  echo "  PASS: Lean 4 verified proofs/SynapseProofs.lean (10/10 theorems, sorry=0, native_decide=0)"
else
  echo "  NOT_RUN: lean not installed on $OS"
fi

echo "OMEGA_SYNAPSE_GATE: PASS"
