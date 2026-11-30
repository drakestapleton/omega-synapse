/-!
# Elastic 16-Row SM121 Megakernel: Accordion Row Conservation & Zero Cross-Slot KV Leakage

Model-to-system link:
- Models `accordion_pack` and the 320-byte 5-cache-line VFIO mailbox ABI in
  `~/workspace/omega-elastic-16/src/accordion16.om` and the attention gate in
  `~/workspace/omega-elastic-16/src/emit_mega16.om`.
- All proofs use Lean 4 kernel checking only: 0 `sorry`, 0 `native_decide`, standard axioms only.
-/

namespace ElasticAccordion16

def TILE_ROWS : Nat := 16
def POS_MASK : Nat := 1048575  -- (1 <<< 20) - 1
def MAX_SLOTS : Nat := 4096

/-- Exact mailbox encoding: `(kv_slot << 20) | seq_pos`. -/
def encodeSlotPos (kvSlot seqPos : Nat) : Nat :=
  kvSlot * 1048576 + (seqPos % 1048576)

def decodeSlot (packed : Nat) : Nat := packed / 1048576
def decodePos (packed : Nat) : Nat := packed % 1048576

theorem slot_pos_roundtrip (s p : Nat) (hp : p < 1048576) :
    decodeSlot (encodeSlotPos s p) = s ∧ decodePos (encodeSlotPos s p) = p := by
  unfold encodeSlotPos decodeSlot decodePos
  have hmod : p % 1048576 = p := Nat.mod_eq_of_lt hp
  rw [hmod]
  constructor
  · omega
  · omega

theorem slot_pos_injective (s1 p1 s2 p2 : Nat)
    (hp1 : p1 < 1048576) (hp2 : p2 < 1048576)
    (heq : encodeSlotPos s1 p1 = encodeSlotPos s2 p2) :
    s1 = s2 ∧ p1 = p2 := by
  have h1 := slot_pos_roundtrip s1 p1 hp1
  have h2 := slot_pos_roundtrip s2 p2 hp2
  rw [heq] at h1
  exact ⟨h1.1.symm.trans h2.1, h1.2.symm.trans h2.2⟩

/--
Elastic Accordion Allocation Policy:
- Solo (`k = 0` droids): interactive user gets all 16 rows (1 live + 15 draft).
- 1 heavy droid (`k = 1`, `heavy = true`): interactive gets 12 rows, heavy droid gets 4 rows.
- General `1 <= k <= 15`: interactive gets `16 - k` rows, each of the `k` droids gets `1` row.
-/
def userRows (k : Nat) (heavy : Bool) : Nat :=
  if k = 0 then 16
  else if k = 1 && heavy then 12
  else if k ≤ 15 then 16 - k
  else 1

def droidTotalRows (k : Nat) (heavy : Bool) : Nat :=
  if k = 0 then 0
  else if k = 1 && heavy then 4
  else if k ≤ 15 then k
  else 15

theorem accordion_row_conservation (k : Nat) (heavy : Bool) (hk : k ≤ 15) :
    userRows k heavy + droidTotalRows k heavy = TILE_ROWS := by
  unfold userRows droidTotalRows TILE_ROWS
  cases heavy <;> by_cases h0 : k = 0 <;> by_cases h1 : k = 1 <;> simp [h0, h1, hk] <;> omega

theorem accordion_interactive_non_starvation (k : Nat) (heavy : Bool) :
    1 ≤ userRows k heavy ∧ userRows k heavy ≤ TILE_ROWS := by
  unfold userRows TILE_ROWS
  cases heavy <;> by_cases h0 : k = 0 <;> by_cases h1 : k = 1 <;> by_cases h15 : k ≤ 15 <;>
    simp [h0, h1, h15] <;> omega

/-- Row-to-slot assignment for row `r < 16` under the accordion policy. -/
def rowSlot (k : Nat) (heavy : Bool) (r : Nat) : Nat :=
  let u := userRows k heavy
  if r < u then 0
  else if k = 1 && heavy then 1
  else (r - u) + 1

theorem rowSlot_user_prefix (k : Nat) (heavy : Bool) (r : Nat) (hr : r < userRows k heavy) :
    rowSlot k heavy r = 0 := by
  unfold rowSlot
  simp [hr]

theorem rowSlot_droid_nonzero (k : Nat) (heavy : Bool) (r : Nat)
    (hr : userRows k heavy ≤ r) :
    rowSlot k heavy r ≠ 0 := by
  unfold rowSlot
  have hnot : ¬ (r < userRows k heavy) := Nat.not_lt.mpr hr
  cases heavy <;> by_cases h1 : k = 1 <;> simp_all

/-- A 16-row mailbox descriptor state. -/
structure MailboxState where
  slotPos   : Fin 16 → Nat
  draftMask : Fin 16 → Nat

/-- Bit `j` of a 16-bit mask. -/
def maskHasBit (mask j : Nat) : Bool :=
  ((mask / (2 ^ j)) % 2) == 1

/--
Hardware-enforced Attention Gate inside the SM121 megakernel:
Row `r` may attend to a historical KV cache entry `(kvSlot, kvPos)` iff
`kvSlot = decodeSlot (slotPos r)` AND `kvPos < decodePos (slotPos r)`.
-/
def canAttendKV (st : MailboxState) (r : Fin 16) (kvSlot kvPos : Nat) : Bool :=
  (decodeSlot (st.slotPos r) == kvSlot) && (kvPos < decodePos (st.slotPos r))

/--
Hardware-enforced Draft-Tree Attention Gate:
Row `r` may attend to speculative peer row `p` in the same 16-row batch iff:
1. `p` belongs to the EXACT SAME `kv_slot` as `r`, AND
2. `p.val ≤ r.val` (causal topological order in the batch), AND
3. `draftMask r` has bit `p.val` set.
-/
def canAttendDraft (st : MailboxState) (r p : Fin 16) : Bool :=
  (decodeSlot (st.slotPos r) == decodeSlot (st.slotPos p)) &&
  (p.val ≤ r.val) &&
  maskHasBit (st.draftMask r) p.val

/-- Theorem: Zero cross-slot historical KV leakage for ALL mailbox states. -/
theorem zero_cross_slot_kv_leakage (st : MailboxState) (r : Fin 16)
    (kvSlot kvPos : Nat)
    (hdiff : decodeSlot (st.slotPos r) ≠ kvSlot) :
    canAttendKV st r kvSlot kvPos = false := by
  unfold canAttendKV
  have hbeq : (decodeSlot (st.slotPos r) == kvSlot) = false := beq_false_of_ne hdiff
  simp [hbeq]

/-- Theorem: Zero cross-slot speculative draft leakage for ALL mailbox states. -/
theorem zero_cross_slot_draft_leakage (st : MailboxState) (r p : Fin 16)
    (hdiff : decodeSlot (st.slotPos r) ≠ decodeSlot (st.slotPos p)) :
    canAttendDraft st r p = false := by
  unfold canAttendDraft
  have hbeq : (decodeSlot (st.slotPos r) == decodeSlot (st.slotPos p)) = false := beq_false_of_ne hdiff
  simp [hbeq]

/-- Theorem: Causal draft ordering (no row can attend to a strictly later row `p > r`). -/
theorem draft_causal_order (st : MailboxState) (r p : Fin 16) (hgt : r.val < p.val) :
    canAttendDraft st r p = false := by
  unfold canAttendDraft
  have hnotle : ¬ (p.val ≤ r.val) := Nat.not_le.mpr hgt
  simp [hnotle]

/--
NEGATIVE CONTROL (Broken Model — omits the slot equality check on draft rows):
Proves that if an implementation relies solely on `draftMask` without checking
`decodeSlot (slotPos r) == decodeSlot (slotPos p)`, a malicious or buggy mask
leaks data from slot 0 (interactive user) into slot 1 (background droid).
-/
def brokenCanAttendDraft (st : MailboxState) (r p : Fin 16) : Bool :=
  (p.val ≤ r.val) && maskHasBit (st.draftMask r) p.val

def leakState : MailboxState where
  slotPos   := fun i => if i.val = 0 then encodeSlotPos 0 5 else encodeSlotPos 1 3
  draftMask := fun _ => 1  -- bit 0 set: tries to read row 0 (slot 0)!

theorem broken_model_leaks_cross_slot :
    decodeSlot (leakState.slotPos ⟨1, by omega⟩) ≠ decodeSlot (leakState.slotPos ⟨0, by omega⟩) ∧
    brokenCanAttendDraft leakState ⟨1, by omega⟩ ⟨0, by omega⟩ = true := by
  decide

/-- Positive check on the exact same adversarial `leakState`: our real gate BLOCKS it. -/
theorem real_model_blocks_leakState :
    canAttendDraft leakState ⟨1, by omega⟩ ⟨0, by omega⟩ = false := by
  decide

#print axioms slot_pos_roundtrip
#print axioms slot_pos_injective
#print axioms accordion_row_conservation
#print axioms accordion_interactive_non_starvation
#print axioms rowSlot_user_prefix
#print axioms rowSlot_droid_nonzero
#print axioms zero_cross_slot_kv_leakage
#print axioms zero_cross_slot_draft_leakage
#print axioms draft_causal_order
#print axioms broken_model_leaks_cross_slot
#print axioms real_model_blocks_leakState

end ElasticAccordion16
