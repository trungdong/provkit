import ProvConstraints.Agree
import ProvConstraints.Terminate

/-!
# The end-to-end theorem

`SpecValid I` is the procedure of section 7.1 of PROV-CONSTRAINTS with all of its clauses: apply the
definitions, normalize, and check constraints 30 to 56 on the normal form. `fastValid I` is the function
that `provcheck` runs.
-/

namespace Prov

/-- Every well-formed instance has a normal form, or its normalization fails. -/
theorem normalForm_or_fails {I : Inst} (hw : wellFormed I = true) :
    (∃ N, NormalFormOf I N) ∨ ∃ J, Steps (expand I) J ∧ Fails J := by
  obtain ⟨N, hN, h | h⟩ := terminates fun s hs => (wellFormed_expand hw s hs).length
  · exact .inl ⟨N, hN, h⟩
  · exact .inr ⟨N, hN, h⟩

/-- **Layer (c).** Merging fails exactly when normalization can reach a failure, and exactly when there is
no normal form. -/
theorem merge_fails_iff {I : Inst} (hw : wellFormed I = true) :
    (mergeAll (core (expand I)) = none ↔ ∃ J, Steps (expand I) J ∧ Fails J) ∧
    (mergeAll (core (expand I)) = none ↔ ¬ ∃ N, NormalFormOf I N) := by
  have h1 : mergeAll (core (expand I)) = none → ¬ ∃ N, NormalFormOf I N := merge_none hw
  have h2 : (∃ J, Steps (expand I) J ∧ Fails J) → mergeAll (core (expand I)) = none := by
    rintro ⟨J, hJ, hf⟩
    cases hB : mergeAll (core (expand I)) with
    | none => rfl
    | some B => exact absurd hf ((merge_some hw hB).1 J hJ)
  refine ⟨⟨fun h => (normalForm_or_fails hw).resolve_left (h1 h), h2⟩, h1, fun h =>
    h2 ((normalForm_or_fails hw).resolve_left h)⟩

/-- **The fast method decides validity.** For every well-formed instance, the fast method accepts exactly
when the instance is valid by section 7.1 of the specification. -/
theorem fast_valid_iff_spec_valid {I : Inst} (hw : wellFormed I = true) :
    fastValid I = true ↔ SpecValid I := by
  refine ⟨fun h => ?_, fast_of_spec hw⟩
  rcases normalForm_or_fails hw with ⟨N, hN⟩ | ⟨J, hJ, hf⟩
  · exact ⟨N, hN, (fast_iff_checks hw hN).1 h⟩
  · exact absurd hf (fast_not_fails hw h hJ)

/-- Validity does not depend on the order of the steps: if one normal form passes the checks, all do. -/
theorem spec_valid_all {I N : Inst} (hw : wellFormed I = true) (h : SpecValid I)
    (hN : NormalFormOf I N) : ChecksPass N :=
  (fast_iff_checks hw hN).1 (fast_of_spec hw h)

/-- **Documents** (section 7.2): the toplevel instance and every bundle by itself, and no bundle named
twice. -/
theorem doc_fast_valid_iff_spec_valid {D : Doc} (hw : wellFormed D.top = true)
    (hb : ∀ b ∈ D.bundles, wellFormed b.2 = true) : docFastValid D = true ↔ DocSpecValid D := by
  simp only [docFastValid, DocSpecValid, Bool.and_eq_true, List.all_eq_true, decide_eq_true_eq]
  constructor
  · rintro ⟨⟨h1, h2⟩, h3⟩
    exact ⟨(fast_valid_iff_spec_valid hw).1 h1,
      fun b h => (fast_valid_iff_spec_valid (hb b h)).1 (h2 b h), h3⟩
  · rintro ⟨h1, h2, h3⟩
    exact ⟨⟨(fast_valid_iff_spec_valid hw).2 h1,
      fun b h => (fast_valid_iff_spec_valid (hb b h)).2 (h2 b h)⟩, h3⟩

end Prov
