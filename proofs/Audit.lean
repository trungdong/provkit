import ProvConstraints

/-!
# What is proved, and from which axioms

`check.sh` compares the output of this file with `Audit.expected`. The two headline statements are
written out again, so that a change of either shows here.
-/

namespace Prov.Audit

/-- One instance. -/
theorem instances : ∀ I : Inst, wellFormed I = true → (fastValid I = true ↔ SpecValid I) :=
  fun _ h => fast_valid_iff_spec_valid h

/-- A document with bundles. -/
theorem documents : ∀ D : Doc, wellFormed D.top = true → (∀ b ∈ D.bundles, wellFormed b.2 = true) →
    (docFastValid D = true ↔ DocSpecValid D) :=
  fun _ h1 h2 => doc_fast_valid_iff_spec_valid h1 h2

/-! The hypothesis can be met, and both verdicts occur. -/

def e (n : String) : Term := .const n
def loop (declared : Bool) : Inst :=
  ⟨.wasDerivedFrom, [.ph, e "a", e "b", .ph, .ph, .ph], []⟩ ::
  ⟨.wasDerivedFrom, [.ph, e "b", e "a", .ph, .ph, .ph], []⟩ ::
  if declared then [⟨.entity, [e "a"], []⟩, ⟨.entity, [e "b"], []⟩] else []

#guard wellFormed (loop true) && !fastValid (loop true)
#guard wellFormed (loop false) && fastValid (loop false)

end Prov.Audit

-- the end-to-end theorems
#print axioms Prov.Audit.instances
#print axioms Prov.Audit.documents
#print axioms Prov.fast_valid_iff_spec_valid
#print axioms Prov.doc_fast_valid_iff_spec_valid
#print axioms Prov.spec_valid_all
-- (a) ordering
#print axioms Prov.collapse_iff
#print axioms Prov.stmtEdges_length
#print axioms Prov.decisive_iff
-- (b) skipped inferences, and (d) typing and impossibility, against every normal form
#print axioms Prov.saturation_sat
#print axioms Prov.fast_iff_checks
-- (c) merging
#print axioms Prov.merge_some
#print axioms Prov.merge_none
#print axioms Prov.merge_fails_iff
-- normalization
#print axioms Prov.normal_sat
#print axioms Prov.terminates
