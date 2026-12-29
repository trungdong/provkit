import ProvConstraints.Checks
import ProvConstraints.NoPh

/-!
# The fast method agrees with every normal form

Everything here is about a given normal form; that there is one (or a failure) is `Terminate.lean`.
-/

namespace Prov

/-- The statements of the instance after the definitions are well-formed. -/
theorem wellFormed_expand {I : Inst} (h : wellFormed I = true) : ∀ s ∈ expand I, WF s :=
  fun s hs => wf_iff (List.all_eq_true.1 h s hs)

theorem map_app_inst {S : Subst} {B : Inst} {s : Stmt} (h : s ∈ B) : S.stmt s ∈ S.inst B :=
  List.mem_map.2 ⟨s, h, rfl⟩

/-- When merging succeeds, the instance maps into the saturated model. -/
theorem morph_saturation {E B : Inst} {S : Subst} (hS : Merged (core E) B S) (hn : S.NonPh) :
    (saturation B).Morph (fun t => .b (S.app t)) E ∧ (saturation B).NonPh (fun t => .b (S.app t)) E := by
  have hE : ∀ s ∈ E, S.stmt s ∈ B := fun s hs => by
    rw [hS.eq]
    exact map_app_inst (List.mem_append_left _ (List.mem_append_left _ hs))
  refine ⟨⟨⟨fun _ => rfl, rfl⟩, ?_, ?_⟩, ?_⟩
  · intro s hs
    exact .inl ⟨_, ⟨_, hE s hs⟩, by simp [List.map_map, Function.comp_def]⟩
  · intro s hs a ha
    exact .inl ⟨_, _, hE s hs, ha, by simp [List.map_map, Function.comp_def]⟩
  · intro t _ he
    apply Classical.byContradiction
    intro ht
    exact hn t ht (by injection he)

/-- **Merging (layer c), when it succeeds.** Normalization never fails, and in every normal form two
terms of the instance have become equal exactly when merging has made them equal. -/
theorem merge_some {I B : Inst} (hw : wellFormed I = true)
    (hB : mergeAll (core (expand I)) = some B) :
    (∀ J, Steps (expand I) J → ¬ Fails J) ∧ ∃ S : Subst, B = S.inst (core (expand I)) ∧
      ∀ N, NormalFormOf I N → ∃ ρ : Subst,
        (∀ s ∈ expand I, ∃ s' ∈ N, s'.rel = s.rel ∧ s'.args = s.args.map ρ.app ∧
          ∀ a ∈ s.attrs, a ∈ s'.attrs) ∧
        ∀ t u, (expand I).Has t → (expand I).Has u → (ρ.app t = ρ.app u ↔ S.app t = S.app u) := by
  obtain ⟨S, hS, hn, hr⟩ := ready_of_merged (wellFormed_expand hw) hB
  have hM := saturation_sat hr
  obtain ⟨hg, hgn⟩ := morph_saturation hS hn
  constructor
  · intro J hJ
    obtain ⟨_, _, hc⟩ := steps_carries hM hg hgn hJ
    exact not_fails hM hc.morph hc.nonPh
  · refine ⟨S, hS.eq, fun N hN => ?_⟩
    obtain ⟨ρ, g', hc⟩ := steps_carries hM hg hgn hN.1
    have hNn : Normal N := hN.2
    have h1 : (modelOf N).Morph ρ.app (expand I) := by
      refine ⟨⟨fun _ => rfl, rfl⟩, ?_, ?_⟩
      · intro s hs
        obtain ⟨s', h1, h2, h3, -⟩ := hc.sub s hs
        exact ⟨s', h1, h2, h3⟩
      · intro s hs a ha
        obtain ⟨s', h1, h2, h3, h4⟩ := hc.sub s hs
        exact ⟨s', h1, h2, h3, h4 a ha⟩
    have h2 : (modelOf N).NonPh ρ.app (expand I) := by
      intro t ht he
      have he : ρ.app t = .ph := he
      have := hc.agree t ht
      rw [he, hc.morph.ph] at this
      exact hgn t ht this.symm
    obtain ⟨h, hh, ha⟩ := core_morph (normal_sat hNn) (wellFormed_expand hw) h1 h2
    refine ⟨ρ, hc.sub, fun t u ht hu => ⟨fun e => ?_, fun e => ?_⟩⟩
    · have h3 := hc.agree t ht
      rw [e, hc.agree u hu] at h3
      injection h3 with h3
      exact h3.symm
    · rw [← ha t ht, ← ha u hu, ← hS.absorb (normal_sat hNn) hh t, e,
        hS.absorb (normal_sat hNn) hh u]

/-- **Merging (layer c), when it fails.** Then the instance has no normal form. -/
theorem merge_none {I : Inst} (hw : wellFormed I = true)
    (hB : mergeAll (core (expand I)) = none) : ¬ ∃ N, NormalFormOf I N := by
  rintro ⟨N, hN⟩
  have hNn : Normal N := hN.2
  obtain ⟨g, hg, hn⟩ := steps_morph (wellFormed_expand hw) hN.1
  obtain ⟨_, hh, -⟩ := core_morph (normal_sat hNn) (wellFormed_expand hw) hg hn
  exact mergeAll_none hB (normal_sat hNn) hh

/-- The merged statements map into every normal form, and no argument of a derivation becomes a
placeholder. -/
theorem merged_morph {I B N : Inst} {S : Subst} (hw : wellFormed I = true)
    (hS : Merged (core (expand I)) B S) (hN : NormalFormOf I N) :
    ∃ h : Term → Term, (modelOf N).Morph h B ∧
      ∀ args, B.In .wasDerivedFrom args → ∀ x ∈ args, h x = .ph → x = .ph := by
  have hNn : Normal N := hN.2
  obtain ⟨g, hg, hn⟩ := steps_morph (wellFormed_expand hw) hN.1
  obtain ⟨h, hh, ha⟩ := core_morph (normal_sat hNn) (wellFormed_expand hw) hg hn
  have ab := hS.absorb (normal_sat hNn) hh
  refine ⟨h, by rw [hS.eq]; exact hh.subst ab, ?_⟩
  rintro args ⟨A, hm⟩ x hx he
  rw [hS.eq] at hm
  obtain ⟨⟨r, args', A'⟩, hs, e⟩ := List.mem_map.1 hm
  simp only [Subst.stmt, Stmt.mk.injEq] at e
  obtain ⟨rfl, rfl, rfl⟩ := e
  obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hx
  obtain ⟨_, _, _, _, _, _, e, -⟩ := (core_wf (wellFormed_expand hw) _ hs).derivation rfl
  simp only at e
  subst e
  have hE : (expand I).Has t := ⟨_, core_derivation hs, ht⟩
  rw [ab, ha t hE] at he
  rw [hn t hE he]; rfl

/-- **Layers (b) and (d).** On every normal form, the fast method gives the verdict of constraints 30
to 56. -/
theorem fast_iff_checks {I N : Inst} (hw : wellFormed I = true) (hN : NormalFormOf I N) :
    fastValid I = true ↔ ChecksPass N := by
  have hNn : Normal N := hN.2
  cases hB : mergeAll (core (expand I)) with
  | none => exact absurd ⟨N, hN⟩ (merge_none hw hB)
  | some B =>
    obtain ⟨S, hS, hn, hr⟩ := ready_of_merged (wellFormed_expand hw) hB
    have : fastValid I = (failures B).all fun f => !f.2 := by simp only [fastValid, hB]
    rw [this, failures_iff hr]
    constructor
    · intro h
      obtain ⟨hg, hgn⟩ := morph_saturation hS hn
      obtain ⟨_, _, hc⟩ := steps_carries (saturation_sat hr) hg hgn hN.1
      exact checks_of_passes hc.morph hc.nonPh (passes_saturation hr h)
    · intro h
      obtain ⟨h', hh, hd⟩ := merged_morph hw hS hN
      exact fastPasses_of_model (normal_sat hNn) hr hh hd (passes_modelOf h)

/-- A valid verdict excludes a failure of normalization, in any order of steps. -/
theorem fast_not_fails {I J : Inst} (hw : wellFormed I = true) (h : fastValid I = true)
    (hJ : Steps (expand I) J) : ¬ Fails J := by
  cases hB : mergeAll (core (expand I)) with
  | none => simp [fastValid, hB] at h
  | some B => exact (merge_some hw hB).1 J hJ

/-- Completeness needs no termination: a valid instance is accepted. -/
theorem fast_of_spec {I : Inst} (hw : wellFormed I = true) (h : SpecValid I) : fastValid I = true := by
  obtain ⟨N, hN, hc⟩ := h
  exact (fast_iff_checks hw hN).2 hc

end Prov
