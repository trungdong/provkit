import ProvConstraints.Edges

/-!
# The inferences, one definition each

`Model.I5` to `Model.I21` restate `Model.SatInference` without the rule data; `inferences_iff` shows
that they are the same.
-/

namespace Prov

set_option linter.unusedSimpArgs false

variable {D : Type}

/-- Spells out patterns in a hypothesis. -/
macro "unpat" "[" ts:Lean.Parser.Tactic.simpLemma,* "]" "at" ls:(ppSpace colGt ident)* : tactic =>
  `(tactic| simp only [Model.Holds, Pat.entity, Pat.activity, Pat.agent, Pat.wasGeneratedBy,
    Pat.used, Pat.wasInformedBy, Pat.wasStartedBy, Pat.wasEndedBy, Pat.wasInvalidatedBy,
    Pat.wasDerivedFrom, Pat.wasAttributedTo, Pat.wasAssociatedWith, Pat.actedOnBehalfOf,
    Pat.wasInfluencedBy, Pat.alternateOf, Pat.specializationOf, List.map_cons, List.map_nil,
    PTerm.eval, and_true, $ts,*] at $ls*)

/-- Spells out patterns in the goal. -/
macro "unpat_goal" : tactic =>
  `(tactic| simp only [Pat.entity, Pat.activity, Pat.agent, Pat.wasGeneratedBy,
    Pat.used, Pat.wasInformedBy, Pat.wasStartedBy, Pat.wasEndedBy, Pat.wasInvalidatedBy,
    Pat.wasDerivedFrom, Pat.wasAttributedTo, Pat.wasAssociatedWith, Pat.actedOnBehalfOf,
    Pat.wasInfluencedBy, Pat.alternateOf, Pat.specializationOf, List.map_cons, List.map_nil])

def Model.I5 (M : Model D) (strong : Bool) : Prop :=
  ∀ {id_ a2 a1 : D}, M.stmt .wasInformedBy [id_, a2, a1] →
    ∃ gen_ e t1_ use_ t2_, (strong = true → gen_ ≠ M.ph ∧ e ≠ M.ph ∧ t1_ ≠ M.ph ∧ use_ ≠ M.ph ∧ t2_ ≠ M.ph) ∧ M.stmt .wasGeneratedBy [gen_, e, a1, t1_] ∧ M.stmt .used [use_, a2, e, t2_]

theorem I5_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference5 ↔ M.I5 strong := by
  constructor
  · intro h id_ a2 a1 h0
    have hF : M.Fires Spec.inference5.nonPh Spec.inference5.hyps (look [("_id", id_), ("a2", a2), ("a1", a1)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference5, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_id" = id_ := h' "_id" (by decide)
    have eq1 : η "a2" = a2 := h' "a2" (by decide)
    have eq2 : η "a1" = a1 := h' "a1" (by decide)
    have c0 := hc _ (.head _)
    have c1 := hc _ (.tail _ (.head _))
    unpat [eq0, eq1, eq2] at c0 c1
    exact ⟨η "_gen", η "e", η "_t1", η "_use", η "_t2", fun hb => ⟨hs hb "_gen" (by decide) (by decide), hs hb "e" (by decide) (by decide), hs hb "_t1" (by decide) (by decide), hs hb "_use" (by decide) (by decide), hs hb "_t2" (by decide) (by decide)⟩, c0, c1⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, v2, v3, v4, hs, c0, c1⟩ := h f0
    refine ⟨fun x => if x = "_gen" then v0 else if x = "e" then v1 else if x = "_t1" then v2 else if x = "_use" then v3 else if x = "_t2" then v4 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_gen" ∧ x ≠ "e" ∧ x ≠ "_t1" ∧ x ≠ "_use" ∧ x ≠ "_t2" := by
        refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_gen" ∨ x = "e" ∨ x = "_t1" ∨ x = "_use" ∨ x = "_t2" := by
        have : ∀ x ∈ patVars Spec.inference5.concl, x ∉ patVars Spec.inference5.hyps → x = "_gen" ∨ x = "e" ∨ x = "_t1" ∨ x = "_use" ∨ x = "_t2" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl | rfl | rfl | rfl
      · simpa using hs.1
      · simpa using hs.2.1
      · simpa using hs.2.2.1
      · simpa using hs.2.2.2.1
      · simpa using hs.2.2.2.2
    · intro c hc
      simp only [Spec.inference5, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c1, trivial⟩

def Model.I6 (M : Model D) (strong : Bool) : Prop :=
  ∀ {gen_ e a1 t1_ use_ a2 t2_ : D}, M.stmt .wasGeneratedBy [gen_, e, a1, t1_] → M.stmt .used [use_, a2, e, t2_] →
    ∃ id_, (strong = true → id_ ≠ M.ph) ∧ M.stmt .wasInformedBy [id_, a2, a1]

theorem I6_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference6 ↔ M.I6 strong := by
  constructor
  · intro h gen_ e a1 t1_ use_ a2 t2_ h0 h1
    have hF : M.Fires Spec.inference6.nonPh Spec.inference6.hyps (look [("_gen", gen_), ("e", e), ("a1", a1), ("_t1", t1_), ("_use", use_), ("a2", a2), ("_t2", t2_)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference6, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_gen" = gen_ := h' "_gen" (by decide)
    have eq1 : η "e" = e := h' "e" (by decide)
    have eq2 : η "a1" = a1 := h' "a1" (by decide)
    have eq3 : η "_t1" = t1_ := h' "_t1" (by decide)
    have eq4 : η "_use" = use_ := h' "_use" (by decide)
    have eq5 : η "a2" = a2 := h' "a2" (by decide)
    have eq6 : η "_t2" = t2_ := h' "_t2" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4, eq5, eq6] at c0
    exact ⟨η "_id", fun hb => hs hb "_id" (by decide) (by decide), c0⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    obtain ⟨v0, hs, c0⟩ := h f0 f1
    refine ⟨fun x => if x = "_id" then v0 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_id" := by rintro rfl; revert hx; decide
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_id" := by
        have : ∀ x ∈ patVars Spec.inference6.concl, x ∉ patVars Spec.inference6.hyps → x = "_id" := by decide
        exact this x hx hx'
      rcases this with rfl
      · simpa using hs
    · intro c hc
      simp only [Spec.inference6, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩

def Model.I7 (M : Model D) (strong : Bool) : Prop :=
  ∀ {e : D}, M.stmt .entity [e] →
    ∃ gen_ a1_ t1_ inv_ a2_ t2_, (strong = true → gen_ ≠ M.ph ∧ a1_ ≠ M.ph ∧ t1_ ≠ M.ph ∧ inv_ ≠ M.ph ∧ a2_ ≠ M.ph ∧ t2_ ≠ M.ph) ∧ M.stmt .wasGeneratedBy [gen_, e, a1_, t1_] ∧ M.stmt .wasInvalidatedBy [inv_, e, a2_, t2_]

theorem I7_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference7 ↔ M.I7 strong := by
  constructor
  · intro h e h0
    have hF : M.Fires Spec.inference7.nonPh Spec.inference7.hyps (look [("e", e)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference7, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e" = e := h' "e" (by decide)
    have c0 := hc _ (.head _)
    have c1 := hc _ (.tail _ (.head _))
    unpat [eq0] at c0 c1
    exact ⟨η "_gen", η "_a1", η "_t1", η "_inv", η "_a2", η "_t2", fun hb => ⟨hs hb "_gen" (by decide) (by decide), hs hb "_a1" (by decide) (by decide), hs hb "_t1" (by decide) (by decide), hs hb "_inv" (by decide) (by decide), hs hb "_a2" (by decide) (by decide), hs hb "_t2" (by decide) (by decide)⟩, c0, c1⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, v2, v3, v4, v5, hs, c0, c1⟩ := h f0
    refine ⟨fun x => if x = "_gen" then v0 else if x = "_a1" then v1 else if x = "_t1" then v2 else if x = "_inv" then v3 else if x = "_a2" then v4 else if x = "_t2" then v5 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_gen" ∧ x ≠ "_a1" ∧ x ≠ "_t1" ∧ x ≠ "_inv" ∧ x ≠ "_a2" ∧ x ≠ "_t2" := by
        refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_gen" ∨ x = "_a1" ∨ x = "_t1" ∨ x = "_inv" ∨ x = "_a2" ∨ x = "_t2" := by
        have : ∀ x ∈ patVars Spec.inference7.concl, x ∉ patVars Spec.inference7.hyps → x = "_gen" ∨ x = "_a1" ∨ x = "_t1" ∨ x = "_inv" ∨ x = "_a2" ∨ x = "_t2" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl | rfl | rfl | rfl | rfl
      · simpa using hs.1
      · simpa using hs.2.1
      · simpa using hs.2.2.1
      · simpa using hs.2.2.2.1
      · simpa using hs.2.2.2.2.1
      · simpa using hs.2.2.2.2.2
    · intro c hc
      simp only [Spec.inference7, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c1, trivial⟩

def Model.I8 (M : Model D) (strong : Bool) : Prop :=
  ∀ {a t1 t2 : D}, M.stmt .activity [a, t1, t2] →
    ∃ start_ e1_ a1_ end_ e2_ a2_, (strong = true → start_ ≠ M.ph ∧ e1_ ≠ M.ph ∧ a1_ ≠ M.ph ∧ end_ ≠ M.ph ∧ e2_ ≠ M.ph ∧ a2_ ≠ M.ph) ∧ M.stmt .wasStartedBy [start_, a, e1_, a1_, t1] ∧ M.stmt .wasEndedBy [end_, a, e2_, a2_, t2]

theorem I8_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference8 ↔ M.I8 strong := by
  constructor
  · intro h a t1 t2 h0
    have hF : M.Fires Spec.inference8.nonPh Spec.inference8.hyps (look [("a", a), ("t1", t1), ("t2", t2)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference8, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "a" = a := h' "a" (by decide)
    have eq1 : η "t1" = t1 := h' "t1" (by decide)
    have eq2 : η "t2" = t2 := h' "t2" (by decide)
    have c0 := hc _ (.head _)
    have c1 := hc _ (.tail _ (.head _))
    unpat [eq0, eq1, eq2] at c0 c1
    exact ⟨η "_start", η "_e1", η "_a1", η "_end", η "_e2", η "_a2", fun hb => ⟨hs hb "_start" (by decide) (by decide), hs hb "_e1" (by decide) (by decide), hs hb "_a1" (by decide) (by decide), hs hb "_end" (by decide) (by decide), hs hb "_e2" (by decide) (by decide), hs hb "_a2" (by decide) (by decide)⟩, c0, c1⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, v2, v3, v4, v5, hs, c0, c1⟩ := h f0
    refine ⟨fun x => if x = "_start" then v0 else if x = "_e1" then v1 else if x = "_a1" then v2 else if x = "_end" then v3 else if x = "_e2" then v4 else if x = "_a2" then v5 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_start" ∧ x ≠ "_e1" ∧ x ≠ "_a1" ∧ x ≠ "_end" ∧ x ≠ "_e2" ∧ x ≠ "_a2" := by
        refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_start" ∨ x = "_e1" ∨ x = "_a1" ∨ x = "_end" ∨ x = "_e2" ∨ x = "_a2" := by
        have : ∀ x ∈ patVars Spec.inference8.concl, x ∉ patVars Spec.inference8.hyps → x = "_start" ∨ x = "_e1" ∨ x = "_a1" ∨ x = "_end" ∨ x = "_e2" ∨ x = "_a2" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl | rfl | rfl | rfl | rfl
      · simpa using hs.1
      · simpa using hs.2.1
      · simpa using hs.2.2.1
      · simpa using hs.2.2.2.1
      · simpa using hs.2.2.2.2.1
      · simpa using hs.2.2.2.2.2
    · intro c hc
      simp only [Spec.inference8, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c1, trivial⟩

def Model.I9 (M : Model D) (strong : Bool) : Prop :=
  ∀ {id_ a_ e1 a1 t_ : D}, M.stmt .wasStartedBy [id_, a_, e1, a1, t_] →
    ∃ gen_ t1_, (strong = true → gen_ ≠ M.ph ∧ t1_ ≠ M.ph) ∧ M.stmt .wasGeneratedBy [gen_, e1, a1, t1_]

theorem I9_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference9 ↔ M.I9 strong := by
  constructor
  · intro h id_ a_ e1 a1 t_ h0
    have hF : M.Fires Spec.inference9.nonPh Spec.inference9.hyps (look [("_id", id_), ("_a", a_), ("e1", e1), ("a1", a1), ("_t", t_)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference9, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_id" = id_ := h' "_id" (by decide)
    have eq1 : η "_a" = a_ := h' "_a" (by decide)
    have eq2 : η "e1" = e1 := h' "e1" (by decide)
    have eq3 : η "a1" = a1 := h' "a1" (by decide)
    have eq4 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4] at c0
    exact ⟨η "_gen", η "_t1", fun hb => ⟨hs hb "_gen" (by decide) (by decide), hs hb "_t1" (by decide) (by decide)⟩, c0⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, hs, c0⟩ := h f0
    refine ⟨fun x => if x = "_gen" then v0 else if x = "_t1" then v1 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_gen" ∧ x ≠ "_t1" := by
        refine ⟨?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_gen" ∨ x = "_t1" := by
        have : ∀ x ∈ patVars Spec.inference9.concl, x ∉ patVars Spec.inference9.hyps → x = "_gen" ∨ x = "_t1" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl
      · simpa using hs.1
      · simpa using hs.2
    · intro c hc
      simp only [Spec.inference9, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩

def Model.I10 (M : Model D) (strong : Bool) : Prop :=
  ∀ {id_ a_ e1 a1 t_ : D}, M.stmt .wasEndedBy [id_, a_, e1, a1, t_] →
    ∃ gen_ t1_, (strong = true → gen_ ≠ M.ph ∧ t1_ ≠ M.ph) ∧ M.stmt .wasGeneratedBy [gen_, e1, a1, t1_]

theorem I10_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference10 ↔ M.I10 strong := by
  constructor
  · intro h id_ a_ e1 a1 t_ h0
    have hF : M.Fires Spec.inference10.nonPh Spec.inference10.hyps (look [("_id", id_), ("_a", a_), ("e1", e1), ("a1", a1), ("_t", t_)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference10, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_id" = id_ := h' "_id" (by decide)
    have eq1 : η "_a" = a_ := h' "_a" (by decide)
    have eq2 : η "e1" = e1 := h' "e1" (by decide)
    have eq3 : η "a1" = a1 := h' "a1" (by decide)
    have eq4 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4] at c0
    exact ⟨η "_gen", η "_t1", fun hb => ⟨hs hb "_gen" (by decide) (by decide), hs hb "_t1" (by decide) (by decide)⟩, c0⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, hs, c0⟩ := h f0
    refine ⟨fun x => if x = "_gen" then v0 else if x = "_t1" then v1 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_gen" ∧ x ≠ "_t1" := by
        refine ⟨?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_gen" ∨ x = "_t1" := by
        have : ∀ x ∈ patVars Spec.inference10.concl, x ∉ patVars Spec.inference10.hyps → x = "_gen" ∨ x = "_t1" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl
      · simpa using hs.1
      · simpa using hs.2
    · intro c hc
      simp only [Spec.inference10, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩

def Model.I11 (M : Model D) (strong : Bool) : Prop :=
  ∀ {id_ e2 e1 a gen2 use1 : D}, a ≠ M.ph → gen2 ≠ M.ph → use1 ≠ M.ph → M.stmt .wasDerivedFrom [id_, e2, e1, a, gen2, use1] →
    ∃ t1_ t2_, (strong = true → t1_ ≠ M.ph ∧ t2_ ≠ M.ph) ∧ M.stmt .used [use1, a, e1, t1_] ∧ M.stmt .wasGeneratedBy [gen2, e2, a, t2_]

theorem I11_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference11 ↔ M.I11 strong := by
  constructor
  · intro h id_ e2 e1 a gen2 use1 h0 h1 h2 h3
    have hF : M.Fires Spec.inference11.nonPh Spec.inference11.hyps (look [("_id", id_), ("e2", e2), ("e1", e1), ("a", a), ("gen2", gen2), ("use1", use1)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        simp only [Spec.inference11, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl | rfl
        · exact h0
        · exact h1
        · exact h2
      · intro p hp
        simp only [Spec.inference11, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h3, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_id" = id_ := h' "_id" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have eq2 : η "e1" = e1 := h' "e1" (by decide)
    have eq3 : η "a" = a := h' "a" (by decide)
    have eq4 : η "gen2" = gen2 := h' "gen2" (by decide)
    have eq5 : η "use1" = use1 := h' "use1" (by decide)
    have c0 := hc _ (.head _)
    have c1 := hc _ (.tail _ (.head _))
    unpat [eq0, eq1, eq2, eq3, eq4, eq5] at c0 c1
    exact ⟨η "_t1", η "_t2", fun hb => ⟨hs hb "_t1" (by decide) (by decide), hs hb "_t2" (by decide) (by decide)⟩, c0, c1⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, hs, c0, c1⟩ := h (hn "a" (by decide)) (hn "gen2" (by decide)) (hn "use1" (by decide)) f0
    refine ⟨fun x => if x = "_t1" then v0 else if x = "_t2" then v1 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_t1" ∧ x ≠ "_t2" := by
        refine ⟨?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_t1" ∨ x = "_t2" := by
        have : ∀ x ∈ patVars Spec.inference11.concl, x ∉ patVars Spec.inference11.hyps → x = "_t1" ∨ x = "_t2" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl
      · simpa using hs.1
      · simpa using hs.2
    · intro c hc
      simp only [Spec.inference11, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c1, trivial⟩

def Model.I12 (M : Model D) : Prop :=
  ∀ {id_ e2 e1 a_ g_ u_ : D}, M.stmt .wasDerivedFrom [id_, e2, e1, a_, g_, u_] → M.attr .wasDerivedFrom [id_, e2, e1, a_, g_, u_] revision →
    M.stmt .alternateOf [e2, e1]

theorem I12_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference12 ↔ M.I12 := by
  constructor
  · intro h id_ e2 e1 a_ g_ u_ h0 h1
    have hF : M.Fires Spec.inference12.nonPh Spec.inference12.hyps (look [("_id", id_), ("e2", e2), ("e1", e1), ("_a", a_), ("_g", g_), ("_u", u_)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference12, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, h1⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_id" = id_ := h' "_id" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have eq2 : η "e1" = e1 := h' "e1" (by decide)
    have eq3 : η "_a" = a_ := h' "_a" (by decide)
    have eq4 : η "_g" = g_ := h' "_g" (by decide)
    have eq5 : η "_u" = u_ := h' "_u" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4, eq5] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1 f0.2
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference12.concl, x ∈ patVars Spec.inference12.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference12, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0, trivial⟩

def Model.I13 (M : Model D) (strong : Bool) : Prop :=
  ∀ {att_ e ag : D}, M.stmt .wasAttributedTo [att_, e, ag] →
    ∃ gen_ a t_ assoc_ pl_, (strong = true → gen_ ≠ M.ph ∧ a ≠ M.ph ∧ t_ ≠ M.ph ∧ assoc_ ≠ M.ph ∧ pl_ ≠ M.ph) ∧ M.stmt .wasGeneratedBy [gen_, e, a, t_] ∧ M.stmt .wasAssociatedWith [assoc_, a, ag, pl_]

theorem I13_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference13 ↔ M.I13 strong := by
  constructor
  · intro h att_ e ag h0
    have hF : M.Fires Spec.inference13.nonPh Spec.inference13.hyps (look [("_att", att_), ("e", e), ("ag", ag)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference13, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_att" = att_ := h' "_att" (by decide)
    have eq1 : η "e" = e := h' "e" (by decide)
    have eq2 : η "ag" = ag := h' "ag" (by decide)
    have c0 := hc _ (.head _)
    have c1 := hc _ (.tail _ (.head _))
    unpat [eq0, eq1, eq2] at c0 c1
    exact ⟨η "_gen", η "a", η "_t", η "_assoc", η "_pl", fun hb => ⟨hs hb "_gen" (by decide) (by decide), hs hb "a" (by decide) (by decide), hs hb "_t" (by decide) (by decide), hs hb "_assoc" (by decide) (by decide), hs hb "_pl" (by decide) (by decide)⟩, c0, c1⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, v2, v3, v4, hs, c0, c1⟩ := h f0
    refine ⟨fun x => if x = "_gen" then v0 else if x = "a" then v1 else if x = "_t" then v2 else if x = "_assoc" then v3 else if x = "_pl" then v4 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_gen" ∧ x ≠ "a" ∧ x ≠ "_t" ∧ x ≠ "_assoc" ∧ x ≠ "_pl" := by
        refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_gen" ∨ x = "a" ∨ x = "_t" ∨ x = "_assoc" ∨ x = "_pl" := by
        have : ∀ x ∈ patVars Spec.inference13.concl, x ∉ patVars Spec.inference13.hyps → x = "_gen" ∨ x = "a" ∨ x = "_t" ∨ x = "_assoc" ∨ x = "_pl" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl | rfl | rfl | rfl
      · simpa using hs.1
      · simpa using hs.2.1
      · simpa using hs.2.2.1
      · simpa using hs.2.2.2.1
      · simpa using hs.2.2.2.2
    · intro c hc
      simp only [Spec.inference13, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c1, trivial⟩

def Model.I14 (M : Model D) (strong : Bool) : Prop :=
  ∀ {id_ ag1 ag2 a : D}, M.stmt .actedOnBehalfOf [id_, ag1, ag2, a] →
    ∃ id1_ pl1_ id2_ pl2_, (strong = true → id1_ ≠ M.ph ∧ pl1_ ≠ M.ph ∧ id2_ ≠ M.ph ∧ pl2_ ≠ M.ph) ∧ M.stmt .wasAssociatedWith [id1_, a, ag1, pl1_] ∧ M.stmt .wasAssociatedWith [id2_, a, ag2, pl2_]

theorem I14_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference14 ↔ M.I14 strong := by
  constructor
  · intro h id_ ag1 ag2 a h0
    have hF : M.Fires Spec.inference14.nonPh Spec.inference14.hyps (look [("_id", id_), ("ag1", ag1), ("ag2", ag2), ("a", a)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference14, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "_id" = id_ := h' "_id" (by decide)
    have eq1 : η "ag1" = ag1 := h' "ag1" (by decide)
    have eq2 : η "ag2" = ag2 := h' "ag2" (by decide)
    have eq3 : η "a" = a := h' "a" (by decide)
    have c0 := hc _ (.head _)
    have c1 := hc _ (.tail _ (.head _))
    unpat [eq0, eq1, eq2, eq3] at c0 c1
    exact ⟨η "_id1", η "_pl1", η "_id2", η "_pl2", fun hb => ⟨hs hb "_id1" (by decide) (by decide), hs hb "_pl1" (by decide) (by decide), hs hb "_id2" (by decide) (by decide), hs hb "_pl2" (by decide) (by decide)⟩, c0, c1⟩
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    obtain ⟨v0, v1, v2, v3, hs, c0, c1⟩ := h f0
    refine ⟨fun x => if x = "_id1" then v0 else if x = "_pl1" then v1 else if x = "_id2" then v2 else if x = "_pl2" then v3 else θ x, ?_, ?_, ?_⟩
    · intro x hx
      have : x ≠ "_id1" ∧ x ≠ "_pl1" ∧ x ≠ "_id2" ∧ x ≠ "_pl2" := by
        refine ⟨?_, ?_, ?_, ?_⟩ <;> (rintro rfl; revert hx; decide)
      simp [this]
    · intro hb x hx hx'
      have hs := hs hb
      have : x = "_id1" ∨ x = "_pl1" ∨ x = "_id2" ∨ x = "_pl2" := by
        have : ∀ x ∈ patVars Spec.inference14.concl, x ∉ patVars Spec.inference14.hyps → x = "_id1" ∨ x = "_pl1" ∨ x = "_id2" ∨ x = "_pl2" := by decide
        exact this x hx hx'
      rcases this with rfl | rfl | rfl | rfl
      · simpa using hs.1
      · simpa using hs.2.1
      · simpa using hs.2.2.1
      · simpa using hs.2.2.2
    · intro c hc
      simp only [Spec.inference14, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c0, trivial⟩
      · exact ⟨by unpat_goal; simpa [PTerm.eval] using c1, trivial⟩

def Model.I16 (M : Model D) : Prop :=
  ∀ {e : D}, M.stmt .entity [e] →
    M.stmt .alternateOf [e, e]

theorem I16_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference16 ↔ M.I16 := by
  constructor
  · intro h e h0
    have hF : M.Fires Spec.inference16.nonPh Spec.inference16.hyps (look [("e", e)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference16, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e" = e := h' "e" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference16.concl, x ∈ patVars Spec.inference16.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference16, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0, trivial⟩

def Model.I17 (M : Model D) : Prop :=
  ∀ {e1 e2 e3 : D}, M.stmt .alternateOf [e1, e2] → M.stmt .alternateOf [e2, e3] →
    M.stmt .alternateOf [e1, e3]

theorem I17_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference17 ↔ M.I17 := by
  constructor
  · intro h e1 e2 e3 h0 h1
    have hF : M.Fires Spec.inference17.nonPh Spec.inference17.hyps (look [("e1", e1), ("e2", e2), ("e3", e3)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference17, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e1" = e1 := h' "e1" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have eq2 : η "e3" = e3 := h' "e3" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    have c0 := h f0 f1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference17.concl, x ∈ patVars Spec.inference17.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference17, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0, trivial⟩

def Model.I18 (M : Model D) : Prop :=
  ∀ {e1 e2 : D}, M.stmt .alternateOf [e1, e2] →
    M.stmt .alternateOf [e2, e1]

theorem I18_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference18 ↔ M.I18 := by
  constructor
  · intro h e1 e2 h0
    have hF : M.Fires Spec.inference18.nonPh Spec.inference18.hyps (look [("e1", e1), ("e2", e2)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference18, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e1" = e1 := h' "e1" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference18.concl, x ∈ patVars Spec.inference18.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference18, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0, trivial⟩

def Model.I19 (M : Model D) : Prop :=
  ∀ {e1 e2 e3 : D}, M.stmt .specializationOf [e1, e2] → M.stmt .specializationOf [e2, e3] →
    M.stmt .specializationOf [e1, e3]

theorem I19_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference19 ↔ M.I19 := by
  constructor
  · intro h e1 e2 e3 h0 h1
    have hF : M.Fires Spec.inference19.nonPh Spec.inference19.hyps (look [("e1", e1), ("e2", e2), ("e3", e3)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference19, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e1" = e1 := h' "e1" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have eq2 : η "e3" = e3 := h' "e3" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    have c0 := h f0 f1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference19.concl, x ∈ patVars Spec.inference19.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference19, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0, trivial⟩

def Model.I20 (M : Model D) : Prop :=
  ∀ {e1 e2 : D}, M.stmt .specializationOf [e1, e2] →
    M.stmt .alternateOf [e1, e2]

theorem I20_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference20 ↔ M.I20 := by
  constructor
  · intro h e1 e2 h0
    have hF : M.Fires Spec.inference20.nonPh Spec.inference20.hyps (look [("e1", e1), ("e2", e2)] M.ph) (fun _ => False) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference20, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e1" = e1 := h' "e1" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference20.concl, x ∈ patVars Spec.inference20.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference20, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0, trivial⟩

def Model.I21 (M : Model D) : Prop :=
  ∀ {e1 e2 : D}, M.stmt .entity [e1] → M.stmt .specializationOf [e2, e1] →
    M.stmt .entity [e2] ∧ (∀ a', M.attr .entity [e1] a' → M.attr .entity [e2] a')

theorem I21_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference21 ↔ M.I21 := by
  constructor
  · intro h e1 e2 h0 h1
    have hF : M.Fires Spec.inference21.nonPh Spec.inference21.hyps (look [("e1", e1), ("e2", e2)] M.ph) (M.attr .entity [e1]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference21, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, fun _ h => h⟩
        · exact ⟨h1, trivial⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "e1" = e1 := h' "e1" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    have c0 := h f0.1 f1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference21.concl, x ∈ patVars Spec.inference21.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference21, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 1. -/
def Spec.inference15_1 : Inference := Spec.inference15[0]'(by decide)

def Model.I15_1 (M : Model D) : Prop :=
  ∀ {id e a t_ : D}, M.stmt .wasGeneratedBy [id, e, a, t_] →
    M.stmt .wasInfluencedBy [id, e, a] ∧ (∀ a', M.attr .wasGeneratedBy [id, e, a, t_] a' → M.attr .wasInfluencedBy [id, e, a] a')

theorem I15_1_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_1 ↔ M.I15_1 := by
  constructor
  · intro h id e a t_ h0
    have hF : M.Fires Spec.inference15_1.nonPh Spec.inference15_1.hyps (look [("id", id), ("e", e), ("a", a), ("_t", t_)] M.ph) (M.attr .wasGeneratedBy [id, e, a, t_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_1, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "e" = e := h' "e" (by decide)
    have eq2 : η "a" = a := h' "a" (by decide)
    have eq3 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_1.concl, x ∈ patVars Spec.inference15_1.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_1, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 2. -/
def Spec.inference15_2 : Inference := Spec.inference15[1]'(by decide)

def Model.I15_2 (M : Model D) : Prop :=
  ∀ {id a e t_ : D}, M.stmt .used [id, a, e, t_] →
    M.stmt .wasInfluencedBy [id, a, e] ∧ (∀ a', M.attr .used [id, a, e, t_] a' → M.attr .wasInfluencedBy [id, a, e] a')

theorem I15_2_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_2 ↔ M.I15_2 := by
  constructor
  · intro h id a e t_ h0
    have hF : M.Fires Spec.inference15_2.nonPh Spec.inference15_2.hyps (look [("id", id), ("a", a), ("e", e), ("_t", t_)] M.ph) (M.attr .used [id, a, e, t_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_2, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "a" = a := h' "a" (by decide)
    have eq2 : η "e" = e := h' "e" (by decide)
    have eq3 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_2.concl, x ∈ patVars Spec.inference15_2.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_2, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 3. -/
def Spec.inference15_3 : Inference := Spec.inference15[2]'(by decide)

def Model.I15_3 (M : Model D) : Prop :=
  ∀ {id a2 a1 : D}, M.stmt .wasInformedBy [id, a2, a1] →
    M.stmt .wasInfluencedBy [id, a2, a1] ∧ (∀ a', M.attr .wasInformedBy [id, a2, a1] a' → M.attr .wasInfluencedBy [id, a2, a1] a')

theorem I15_3_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_3 ↔ M.I15_3 := by
  constructor
  · intro h id a2 a1 h0
    have hF : M.Fires Spec.inference15_3.nonPh Spec.inference15_3.hyps (look [("id", id), ("a2", a2), ("a1", a1)] M.ph) (M.attr .wasInformedBy [id, a2, a1]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_3, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "a2" = a2 := h' "a2" (by decide)
    have eq2 : η "a1" = a1 := h' "a1" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_3.concl, x ∈ patVars Spec.inference15_3.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_3, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 4. -/
def Spec.inference15_4 : Inference := Spec.inference15[3]'(by decide)

def Model.I15_4 (M : Model D) : Prop :=
  ∀ {id a2 e a1_ t_ : D}, M.stmt .wasStartedBy [id, a2, e, a1_, t_] →
    M.stmt .wasInfluencedBy [id, a2, e] ∧ (∀ a', M.attr .wasStartedBy [id, a2, e, a1_, t_] a' → M.attr .wasInfluencedBy [id, a2, e] a')

theorem I15_4_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_4 ↔ M.I15_4 := by
  constructor
  · intro h id a2 e a1_ t_ h0
    have hF : M.Fires Spec.inference15_4.nonPh Spec.inference15_4.hyps (look [("id", id), ("a2", a2), ("e", e), ("_a1", a1_), ("_t", t_)] M.ph) (M.attr .wasStartedBy [id, a2, e, a1_, t_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_4, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "a2" = a2 := h' "a2" (by decide)
    have eq2 : η "e" = e := h' "e" (by decide)
    have eq3 : η "_a1" = a1_ := h' "_a1" (by decide)
    have eq4 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_4.concl, x ∈ patVars Spec.inference15_4.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_4, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 5. -/
def Spec.inference15_5 : Inference := Spec.inference15[4]'(by decide)

def Model.I15_5 (M : Model D) : Prop :=
  ∀ {id a2 e a1_ t_ : D}, M.stmt .wasEndedBy [id, a2, e, a1_, t_] →
    M.stmt .wasInfluencedBy [id, a2, e] ∧ (∀ a', M.attr .wasEndedBy [id, a2, e, a1_, t_] a' → M.attr .wasInfluencedBy [id, a2, e] a')

theorem I15_5_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_5 ↔ M.I15_5 := by
  constructor
  · intro h id a2 e a1_ t_ h0
    have hF : M.Fires Spec.inference15_5.nonPh Spec.inference15_5.hyps (look [("id", id), ("a2", a2), ("e", e), ("_a1", a1_), ("_t", t_)] M.ph) (M.attr .wasEndedBy [id, a2, e, a1_, t_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_5, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "a2" = a2 := h' "a2" (by decide)
    have eq2 : η "e" = e := h' "e" (by decide)
    have eq3 : η "_a1" = a1_ := h' "_a1" (by decide)
    have eq4 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_5.concl, x ∈ patVars Spec.inference15_5.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_5, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 6. -/
def Spec.inference15_6 : Inference := Spec.inference15[5]'(by decide)

def Model.I15_6 (M : Model D) : Prop :=
  ∀ {id e a t_ : D}, M.stmt .wasInvalidatedBy [id, e, a, t_] →
    M.stmt .wasInfluencedBy [id, e, a] ∧ (∀ a', M.attr .wasInvalidatedBy [id, e, a, t_] a' → M.attr .wasInfluencedBy [id, e, a] a')

theorem I15_6_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_6 ↔ M.I15_6 := by
  constructor
  · intro h id e a t_ h0
    have hF : M.Fires Spec.inference15_6.nonPh Spec.inference15_6.hyps (look [("id", id), ("e", e), ("a", a), ("_t", t_)] M.ph) (M.attr .wasInvalidatedBy [id, e, a, t_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_6, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "e" = e := h' "e" (by decide)
    have eq2 : η "a" = a := h' "a" (by decide)
    have eq3 : η "_t" = t_ := h' "_t" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_6.concl, x ∈ patVars Spec.inference15_6.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_6, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 7. -/
def Spec.inference15_7 : Inference := Spec.inference15[6]'(by decide)

def Model.I15_7 (M : Model D) : Prop :=
  ∀ {id e2 e1 a_ g_ u_ : D}, M.stmt .wasDerivedFrom [id, e2, e1, a_, g_, u_] →
    M.stmt .wasInfluencedBy [id, e2, e1] ∧ (∀ a', M.attr .wasDerivedFrom [id, e2, e1, a_, g_, u_] a' → M.attr .wasInfluencedBy [id, e2, e1] a')

theorem I15_7_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_7 ↔ M.I15_7 := by
  constructor
  · intro h id e2 e1 a_ g_ u_ h0
    have hF : M.Fires Spec.inference15_7.nonPh Spec.inference15_7.hyps (look [("id", id), ("e2", e2), ("e1", e1), ("_a", a_), ("_g", g_), ("_u", u_)] M.ph) (M.attr .wasDerivedFrom [id, e2, e1, a_, g_, u_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_7, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "e2" = e2 := h' "e2" (by decide)
    have eq2 : η "e1" = e1 := h' "e1" (by decide)
    have eq3 : η "_a" = a_ := h' "_a" (by decide)
    have eq4 : η "_g" = g_ := h' "_g" (by decide)
    have eq5 : η "_u" = u_ := h' "_u" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3, eq4, eq5] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_7.concl, x ∈ patVars Spec.inference15_7.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_7, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 8. -/
def Spec.inference15_8 : Inference := Spec.inference15[7]'(by decide)

def Model.I15_8 (M : Model D) : Prop :=
  ∀ {id e ag : D}, M.stmt .wasAttributedTo [id, e, ag] →
    M.stmt .wasInfluencedBy [id, e, ag] ∧ (∀ a', M.attr .wasAttributedTo [id, e, ag] a' → M.attr .wasInfluencedBy [id, e, ag] a')

theorem I15_8_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_8 ↔ M.I15_8 := by
  constructor
  · intro h id e ag h0
    have hF : M.Fires Spec.inference15_8.nonPh Spec.inference15_8.hyps (look [("id", id), ("e", e), ("ag", ag)] M.ph) (M.attr .wasAttributedTo [id, e, ag]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_8, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "e" = e := h' "e" (by decide)
    have eq2 : η "ag" = ag := h' "ag" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_8.concl, x ∈ patVars Spec.inference15_8.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_8, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 9. -/
def Spec.inference15_9 : Inference := Spec.inference15[8]'(by decide)

def Model.I15_9 (M : Model D) : Prop :=
  ∀ {id a ag pl_ : D}, M.stmt .wasAssociatedWith [id, a, ag, pl_] →
    M.stmt .wasInfluencedBy [id, a, ag] ∧ (∀ a', M.attr .wasAssociatedWith [id, a, ag, pl_] a' → M.attr .wasInfluencedBy [id, a, ag] a')

theorem I15_9_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_9 ↔ M.I15_9 := by
  constructor
  · intro h id a ag pl_ h0
    have hF : M.Fires Spec.inference15_9.nonPh Spec.inference15_9.hyps (look [("id", id), ("a", a), ("ag", ag), ("_pl", pl_)] M.ph) (M.attr .wasAssociatedWith [id, a, ag, pl_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_9, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "a" = a := h' "a" (by decide)
    have eq2 : η "ag" = ag := h' "ag" (by decide)
    have eq3 : η "_pl" = pl_ := h' "_pl" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_9.concl, x ∈ patVars Spec.inference15_9.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_9, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- Inference 15, rule 10. -/
def Spec.inference15_10 : Inference := Spec.inference15[9]'(by decide)

def Model.I15_10 (M : Model D) : Prop :=
  ∀ {id ag2 ag1 a_ : D}, M.stmt .actedOnBehalfOf [id, ag2, ag1, a_] →
    M.stmt .wasInfluencedBy [id, ag2, ag1] ∧ (∀ a', M.attr .actedOnBehalfOf [id, ag2, ag1, a_] a' → M.attr .wasInfluencedBy [id, ag2, ag1] a')

theorem I15_10_iff {M : Model D} {strong : Bool} :
    M.SatInference strong Spec.inference15_10 ↔ M.I15_10 := by
  constructor
  · intro h id ag2 ag1 a_ h0
    have hF : M.Fires Spec.inference15_10.nonPh Spec.inference15_10.hyps (look [("id", id), ("ag2", ag2), ("ag1", ag1), ("_a", a_)] M.ph) (M.attr .actedOnBehalfOf [id, ag2, ag1, a_]) := by
      refine ⟨?_, ?_⟩
      · intro x hx
        cases hx
      · intro p hp
        simp only [Spec.inference15_10, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h0, fun _ h => h⟩
    obtain ⟨η, h', hs, hc⟩ := h _ _ hF
    have eq0 : η "id" = id := h' "id" (by decide)
    have eq1 : η "ag2" = ag2 := h' "ag2" (by decide)
    have eq2 : η "ag1" = ag1 := h' "ag1" (by decide)
    have eq3 : η "_a" = a_ := h' "_a" (by decide)
    have c0 := hc _ (.head _)
    unpat [eq0, eq1, eq2, eq3] at c0
    exact c0
  · intro h θ A ⟨hn, hf⟩
    have f0 := hf _ (.head _)
    unpat [] at f0
    have c0 := h f0.1
    refine ⟨θ, fun _ _ => rfl, fun _ x hx hx' => absurd hx ?_, ?_⟩
    · have : ∀ x ∈ patVars Spec.inference15_10.concl, x ∈ patVars Spec.inference15_10.hyps := by decide
      exact fun hx => hx' (this x hx)
    · intro c hc
      simp only [Spec.inference15_10, Spec.inference15, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      exact ⟨c0.1, fun a ha => c0.2 a (f0.2 a ha)⟩

/-- All inferences, one field each. -/
structure Model.Shallow (M : Model D) (strong : Bool) : Prop where
  i5 : M.I5 strong
  i6 : M.I6 strong
  i7 : M.I7 strong
  i8 : M.I8 strong
  i9 : M.I9 strong
  i10 : M.I10 strong
  i11 : M.I11 strong
  i12 : M.I12
  i13 : M.I13 strong
  i14 : M.I14 strong
  i16 : M.I16
  i17 : M.I17
  i18 : M.I18
  i19 : M.I19
  i20 : M.I20
  i21 : M.I21
  i15_1 : M.I15_1
  i15_2 : M.I15_2
  i15_3 : M.I15_3
  i15_4 : M.I15_4
  i15_5 : M.I15_5
  i15_6 : M.I15_6
  i15_7 : M.I15_7
  i15_8 : M.I15_8
  i15_9 : M.I15_9
  i15_10 : M.I15_10

theorem inferences_iff {M : Model D} {strong : Bool} :
    (∀ r ∈ Spec.inferences, M.SatInference strong r) ↔ M.Shallow strong := by
  constructor
  · intro h
    exact {
      i5 := I5_iff.1 (h _ (by simp [Spec.inferences])),
      i6 := I6_iff.1 (h _ (by simp [Spec.inferences])),
      i7 := I7_iff.1 (h _ (by simp [Spec.inferences])),
      i8 := I8_iff.1 (h _ (by simp [Spec.inferences])),
      i9 := I9_iff.1 (h _ (by simp [Spec.inferences])),
      i10 := I10_iff.1 (h _ (by simp [Spec.inferences])),
      i11 := I11_iff.1 (h _ (by simp [Spec.inferences])),
      i12 := I12_iff.1 (h _ (by simp [Spec.inferences])),
      i13 := I13_iff.1 (h _ (by simp [Spec.inferences])),
      i14 := I14_iff.1 (h _ (by simp [Spec.inferences])),
      i16 := I16_iff.1 (h _ (by simp [Spec.inferences])),
      i17 := I17_iff.1 (h _ (by simp [Spec.inferences])),
      i18 := I18_iff.1 (h _ (by simp [Spec.inferences])),
      i19 := I19_iff.1 (h _ (by simp [Spec.inferences])),
      i20 := I20_iff.1 (h _ (by simp [Spec.inferences])),
      i21 := I21_iff.1 (h _ (by simp [Spec.inferences])),
      i15_1 := I15_1_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_1])),
      i15_2 := I15_2_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_2])),
      i15_3 := I15_3_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_3])),
      i15_4 := I15_4_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_4])),
      i15_5 := I15_5_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_5])),
      i15_6 := I15_6_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_6])),
      i15_7 := I15_7_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_7])),
      i15_8 := I15_8_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_8])),
      i15_9 := I15_9_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_9])),
      i15_10 := I15_10_iff.1 (h _ (by simp [Spec.inferences, Spec.inference15, Spec.inference15_10])) }
  · intro h r hr
    simp only [Spec.inferences, Spec.inference15, List.mem_append, List.mem_cons, List.not_mem_nil, or_false] at hr
    rcases hr with ((rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl) | (rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl)) | (rfl | rfl | rfl | rfl | rfl | rfl)
    · exact I5_iff.2 h.i5
    · exact I6_iff.2 h.i6
    · exact I7_iff.2 h.i7
    · exact I8_iff.2 h.i8
    · exact I9_iff.2 h.i9
    · exact I10_iff.2 h.i10
    · exact I11_iff.2 h.i11
    · exact I12_iff.2 h.i12
    · exact I13_iff.2 h.i13
    · exact I14_iff.2 h.i14
    · exact I15_1_iff.2 h.i15_1
    · exact I15_2_iff.2 h.i15_2
    · exact I15_3_iff.2 h.i15_3
    · exact I15_4_iff.2 h.i15_4
    · exact I15_5_iff.2 h.i15_5
    · exact I15_6_iff.2 h.i15_6
    · exact I15_7_iff.2 h.i15_7
    · exact I15_8_iff.2 h.i15_8
    · exact I15_9_iff.2 h.i15_9
    · exact I15_10_iff.2 h.i15_10
    · exact I16_iff.2 h.i16
    · exact I17_iff.2 h.i17
    · exact I18_iff.2 h.i18
    · exact I19_iff.2 h.i19
    · exact I20_iff.2 h.i20
    · exact I21_iff.2 h.i21

end Prov
