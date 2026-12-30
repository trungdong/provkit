import ProvConstraints.Core

/-!
# Constraint 50, one constructor per conclusion
-/

namespace Prov

set_option linter.unusedSimpArgs false

variable {D : Type}

/-- `Model.TypeOf` with the rules of constraint 50 spelt out: `rK_J` is conclusion `J` of rule `K`. -/
inductive Model.HasType (M : Model D) : D → PType → Prop
  | r1_1 {e : D} (h0 : M.stmt .entity [e]) :
      HasType M e .entity
  | r2_1 {ag : D} (h0 : M.stmt .agent [ag]) :
      HasType M ag .agent
  | r3_1 {a t1 t2 : D} (h0 : M.stmt .activity [a, t1, t2]) :
      HasType M a .activity
  | r4_1 {u a e t : D} (h0 : M.stmt .used [u, a, e, t]) :
      HasType M a .activity
  | r4_2 {u a e t : D} (h0 : M.stmt .used [u, a, e, t]) :
      HasType M e .entity
  | r5_1 {g e a t : D} (h0 : M.stmt .wasGeneratedBy [g, e, a, t]) :
      HasType M e .entity
  | r5_2 {g e a t : D} (h0 : M.stmt .wasGeneratedBy [g, e, a, t]) :
      HasType M a .activity
  | r6_1 {id a2 a1 : D} (h0 : M.stmt .wasInformedBy [id, a2, a1]) :
      HasType M a2 .activity
  | r6_2 {id a2 a1 : D} (h0 : M.stmt .wasInformedBy [id, a2, a1]) :
      HasType M a1 .activity
  | r7_1 {id a2 e a1 t : D} (h0 : M.stmt .wasStartedBy [id, a2, e, a1, t]) :
      HasType M a2 .activity
  | r7_2 {id a2 e a1 t : D} (h0 : M.stmt .wasStartedBy [id, a2, e, a1, t]) :
      HasType M e .entity
  | r7_3 {id a2 e a1 t : D} (h0 : M.stmt .wasStartedBy [id, a2, e, a1, t]) :
      HasType M a1 .activity
  | r8_1 {id a2 e a1 t : D} (h0 : M.stmt .wasEndedBy [id, a2, e, a1, t]) :
      HasType M a2 .activity
  | r8_2 {id a2 e a1 t : D} (h0 : M.stmt .wasEndedBy [id, a2, e, a1, t]) :
      HasType M e .entity
  | r8_3 {id a2 e a1 t : D} (h0 : M.stmt .wasEndedBy [id, a2, e, a1, t]) :
      HasType M a1 .activity
  | r9_1 {id e a t : D} (h0 : M.stmt .wasInvalidatedBy [id, e, a, t]) :
      HasType M e .entity
  | r9_2 {id e a t : D} (h0 : M.stmt .wasInvalidatedBy [id, e, a, t]) :
      HasType M a .activity
  | r10_1 {id e2 e1 a g2 u1 : D} (h0 : a ≠ M.ph) (h1 : g2 ≠ M.ph) (h2 : u1 ≠ M.ph) (h3 : M.stmt .wasDerivedFrom [id, e2, e1, a, g2, u1]) :
      HasType M e2 .entity
  | r10_2 {id e2 e1 a g2 u1 : D} (h0 : a ≠ M.ph) (h1 : g2 ≠ M.ph) (h2 : u1 ≠ M.ph) (h3 : M.stmt .wasDerivedFrom [id, e2, e1, a, g2, u1]) :
      HasType M e1 .entity
  | r10_3 {id e2 e1 a g2 u1 : D} (h0 : a ≠ M.ph) (h1 : g2 ≠ M.ph) (h2 : u1 ≠ M.ph) (h3 : M.stmt .wasDerivedFrom [id, e2, e1, a, g2, u1]) :
      HasType M a .activity
  | r11_1 {id e2 e1 : D} (h0 : M.stmt .wasDerivedFrom [id, e2, e1, M.ph, M.ph, M.ph]) :
      HasType M e2 .entity
  | r11_2 {id e2 e1 : D} (h0 : M.stmt .wasDerivedFrom [id, e2, e1, M.ph, M.ph, M.ph]) :
      HasType M e1 .entity
  | r12_1 {id e ag : D} (h0 : M.stmt .wasAttributedTo [id, e, ag]) :
      HasType M e .entity
  | r12_2 {id e ag : D} (h0 : M.stmt .wasAttributedTo [id, e, ag]) :
      HasType M ag .agent
  | r13_1 {id a ag pl : D} (h0 : pl ≠ M.ph) (h1 : M.stmt .wasAssociatedWith [id, a, ag, pl]) :
      HasType M a .activity
  | r13_2 {id a ag pl : D} (h0 : pl ≠ M.ph) (h1 : M.stmt .wasAssociatedWith [id, a, ag, pl]) :
      HasType M ag .agent
  | r13_3 {id a ag pl : D} (h0 : pl ≠ M.ph) (h1 : M.stmt .wasAssociatedWith [id, a, ag, pl]) :
      HasType M pl .entity
  | r14_1 {id a ag : D} (h0 : M.stmt .wasAssociatedWith [id, a, ag, M.ph]) :
      HasType M a .activity
  | r14_2 {id a ag : D} (h0 : M.stmt .wasAssociatedWith [id, a, ag, M.ph]) :
      HasType M ag .agent
  | r15_1 {id ag2 ag1 a : D} (h0 : M.stmt .actedOnBehalfOf [id, ag2, ag1, a]) :
      HasType M ag2 .agent
  | r15_2 {id ag2 ag1 a : D} (h0 : M.stmt .actedOnBehalfOf [id, ag2, ag1, a]) :
      HasType M ag1 .agent
  | r15_3 {id ag2 ag1 a : D} (h0 : M.stmt .actedOnBehalfOf [id, ag2, ag1, a]) :
      HasType M a .activity
  | r16_1 {e2 e1 : D} (h0 : M.stmt .alternateOf [e2, e1]) :
      HasType M e2 .entity
  | r16_2 {e2 e1 : D} (h0 : M.stmt .alternateOf [e2, e1]) :
      HasType M e1 .entity
  | r17_1 {e2 e1 : D} (h0 : M.stmt .specializationOf [e2, e1]) :
      HasType M e2 .entity
  | r17_2 {e2 e1 : D} (h0 : M.stmt .specializationOf [e2, e1]) :
      HasType M e1 .entity
  | r18_1 {c e : D} (h0 : M.stmt .hadMember [c, e]) :
      HasType M c .collection
  | r18_2 {c e : D} (h0 : M.stmt .hadMember [c, e]) :
      HasType M c .entity
  | r18_3 {c e : D} (h0 : M.stmt .hadMember [c, e]) :
      HasType M e .entity
  | r19_1 {c : D} (h0 : M.stmt .entity [c]) (h1 : M.attr .entity [c] Prov.emptyCollection) :
      HasType M c .entity
  | r19_2 {c : D} (h0 : M.stmt .entity [c]) (h1 : M.attr .entity [c] Prov.emptyCollection) :
      HasType M c .collection
  | r19_3 {c : D} (h0 : M.stmt .entity [c]) (h1 : M.attr .entity [c] Prov.emptyCollection) :
      HasType M c .emptyCollection

theorem typeOf_iff {M : Model D} {x : D} {T : PType} : M.TypeOf x T ↔ M.HasType x T := by
  constructor
  · rintro ⟨r, hr, θ, A, ⟨hn, hf⟩, c, hc, rfl, rfl⟩
    simp only [Spec.constraint50, List.mem_cons, List.not_mem_nil, or_false] at hr
    have h := hf _ (.head _)
    rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      · exact .r1_1 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      · exact .r2_1 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl
      · exact .r3_1 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r4_1 h.1
      · exact .r4_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r5_1 h.1
      · exact .r5_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r6_1 h.1
      · exact .r6_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r7_1 h.1
      · exact .r7_2 h.1
      · exact .r7_3 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r8_1 h.1
      · exact .r8_2 h.1
      · exact .r8_3 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r9_1 h.1
      · exact .r9_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r10_1 (hn "a" (by simp)) (hn "g2" (by simp)) (hn "u1" (by simp)) h.1
      · exact .r10_2 (hn "a" (by simp)) (hn "g2" (by simp)) (hn "u1" (by simp)) h.1
      · exact .r10_3 (hn "a" (by simp)) (hn "g2" (by simp)) (hn "u1" (by simp)) h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r11_1 h.1
      · exact .r11_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r12_1 h.1
      · exact .r12_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r13_1 (hn "pl" (by simp)) h.1
      · exact .r13_2 (hn "pl" (by simp)) h.1
      · exact .r13_3 (hn "pl" (by simp)) h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r14_1 h.1
      · exact .r14_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r15_1 h.1
      · exact .r15_2 h.1
      · exact .r15_3 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r16_1 h.1
      · exact .r16_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl
      · exact .r17_1 h.1
      · exact .r17_2 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r18_1 h.1
      · exact .r18_2 h.1
      · exact .r18_3 h.1
    · simp only [List.mem_cons, List.not_mem_nil, or_false] at hc
      rcases hc with rfl | rfl | rfl
      · exact .r19_1 h.1 h.2
      · exact .r19_2 h.1 h.2
      · exact .r19_3 h.1 h.2
  · intro h
    cases h with
    | @r1_1 _ h0 =>
      refine ⟨Spec.constraint50[0]'(by decide), by simp [Spec.constraint50], look [("e", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r2_1 _ h0 =>
      refine ⟨Spec.constraint50[1]'(by decide), by simp [Spec.constraint50], look [("ag", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("ag", .agent), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r3_1 _ t1 t2 h0 =>
      refine ⟨Spec.constraint50[2]'(by decide), by simp [Spec.constraint50], look [("a", x), ("t1", t1), ("t2", t2)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r4_1 u _ e t h0 =>
      refine ⟨Spec.constraint50[3]'(by decide), by simp [Spec.constraint50], look [("u", u), ("a", x), ("e", e), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r4_2 u a _ t h0 =>
      refine ⟨Spec.constraint50[3]'(by decide), by simp [Spec.constraint50], look [("u", u), ("a", a), ("e", x), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r5_1 g _ a t h0 =>
      refine ⟨Spec.constraint50[4]'(by decide), by simp [Spec.constraint50], look [("gen", g), ("e", x), ("a", a), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r5_2 g e _ t h0 =>
      refine ⟨Spec.constraint50[4]'(by decide), by simp [Spec.constraint50], look [("gen", g), ("e", e), ("a", x), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r6_1 id _ a1 h0 =>
      refine ⟨Spec.constraint50[5]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", x), ("a1", a1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a2", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r6_2 id a2 _ h0 =>
      refine ⟨Spec.constraint50[5]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", a2), ("a1", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a1", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r7_1 id _ e a1 t h0 =>
      refine ⟨Spec.constraint50[6]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", x), ("e", e), ("a1", a1), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a2", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r7_2 id a2 _ a1 t h0 =>
      refine ⟨Spec.constraint50[6]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", a2), ("e", x), ("a1", a1), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r7_3 id a2 e _ t h0 =>
      refine ⟨Spec.constraint50[6]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", a2), ("e", e), ("a1", x), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a1", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r8_1 id _ e a1 t h0 =>
      refine ⟨Spec.constraint50[7]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", x), ("e", e), ("a1", a1), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a2", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r8_2 id a2 _ a1 t h0 =>
      refine ⟨Spec.constraint50[7]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", a2), ("e", x), ("a1", a1), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r8_3 id a2 e _ t h0 =>
      refine ⟨Spec.constraint50[7]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a2", a2), ("e", e), ("a1", x), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a1", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r9_1 id _ a t h0 =>
      refine ⟨Spec.constraint50[8]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e", x), ("a", a), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r9_2 id e _ t h0 =>
      refine ⟨Spec.constraint50[8]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e", e), ("a", x), ("t", t)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r10_1 id _ e1 a g2 u1 h0 h1 h2 h3 =>
      refine ⟨Spec.constraint50[9]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e2", x), ("e1", e1), ("a", a), ("g2", g2), ("u1", u1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e2", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint50, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl | rfl
        · exact h0
        · exact h1
        · exact h2
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h3, trivial⟩
    | @r10_2 id e2 _ a g2 u1 h0 h1 h2 h3 =>
      refine ⟨Spec.constraint50[9]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e2", e2), ("e1", x), ("a", a), ("g2", g2), ("u1", u1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e1", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint50, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl | rfl
        · exact h0
        · exact h1
        · exact h2
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h3, trivial⟩
    | @r10_3 id e2 e1 _ g2 u1 h0 h1 h2 h3 =>
      refine ⟨Spec.constraint50[9]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e2", e2), ("e1", e1), ("a", x), ("g2", g2), ("u1", u1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint50, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl | rfl
        · exact h0
        · exact h1
        · exact h2
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h3, trivial⟩
    | @r11_1 id _ e1 h0 =>
      refine ⟨Spec.constraint50[10]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e2", x), ("e1", e1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e2", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r11_2 id e2 _ h0 =>
      refine ⟨Spec.constraint50[10]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e2", e2), ("e1", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e1", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r12_1 id _ ag h0 =>
      refine ⟨Spec.constraint50[11]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e", x), ("ag", ag)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r12_2 id e _ h0 =>
      refine ⟨Spec.constraint50[11]'(by decide), by simp [Spec.constraint50], look [("id", id), ("e", e), ("ag", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("ag", .agent), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r13_1 id _ ag pl h0 h1 =>
      refine ⟨Spec.constraint50[12]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a", x), ("ag", ag), ("pl", pl)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint50, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl
        · exact h0
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h1, trivial⟩
    | @r13_2 id a _ pl h0 h1 =>
      refine ⟨Spec.constraint50[12]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a", a), ("ag", x), ("pl", pl)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("ag", .agent), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint50, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl
        · exact h0
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h1, trivial⟩
    | @r13_3 id a ag _ h0 h1 =>
      refine ⟨Spec.constraint50[12]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a", a), ("ag", ag), ("pl", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("pl", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint50, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl
        · exact h0
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h1, trivial⟩
    | @r14_1 id _ ag h0 =>
      refine ⟨Spec.constraint50[13]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a", x), ("ag", ag)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r14_2 id a _ h0 =>
      refine ⟨Spec.constraint50[13]'(by decide), by simp [Spec.constraint50], look [("id", id), ("a", a), ("ag", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("ag", .agent), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r15_1 id _ ag1 a h0 =>
      refine ⟨Spec.constraint50[14]'(by decide), by simp [Spec.constraint50], look [("id", id), ("ag2", x), ("ag1", ag1), ("a", a)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("ag2", .agent), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r15_2 id ag2 _ a h0 =>
      refine ⟨Spec.constraint50[14]'(by decide), by simp [Spec.constraint50], look [("id", id), ("ag2", ag2), ("ag1", x), ("a", a)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("ag1", .agent), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r15_3 id ag2 ag1 _ h0 =>
      refine ⟨Spec.constraint50[14]'(by decide), by simp [Spec.constraint50], look [("id", id), ("ag2", ag2), ("ag1", ag1), ("a", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("a", .activity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r16_1 _ e1 h0 =>
      refine ⟨Spec.constraint50[15]'(by decide), by simp [Spec.constraint50], look [("e2", x), ("e1", e1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e2", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r16_2 e2 _ h0 =>
      refine ⟨Spec.constraint50[15]'(by decide), by simp [Spec.constraint50], look [("e2", e2), ("e1", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e1", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r17_1 _ e1 h0 =>
      refine ⟨Spec.constraint50[16]'(by decide), by simp [Spec.constraint50], look [("e2", x), ("e1", e1)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e2", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r17_2 e2 _ h0 =>
      refine ⟨Spec.constraint50[16]'(by decide), by simp [Spec.constraint50], look [("e2", e2), ("e1", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e1", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r18_1 _ e h0 =>
      refine ⟨Spec.constraint50[17]'(by decide), by simp [Spec.constraint50], look [("c", x), ("e", e)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("c", .collection), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r18_2 _ e h0 =>
      refine ⟨Spec.constraint50[17]'(by decide), by simp [Spec.constraint50], look [("c", x), ("e", e)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("c", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r18_3 c _ h0 =>
      refine ⟨Spec.constraint50[17]'(by decide), by simp [Spec.constraint50], look [("c", c), ("e", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("e", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, trivial⟩
    | @r19_1 _ h0 h1 =>
      refine ⟨Spec.constraint50[18]'(by decide), by simp [Spec.constraint50], look [("c", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("c", .entity), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, h1⟩
    | @r19_2 _ h0 h1 =>
      refine ⟨Spec.constraint50[18]'(by decide), by simp [Spec.constraint50], look [("c", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("c", .collection), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, h1⟩
    | @r19_3 _ h0 h1 =>
      refine ⟨Spec.constraint50[18]'(by decide), by simp [Spec.constraint50], look [("c", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, ("c", .emptyCollection), by simp [Spec.constraint50], rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨h0, h1⟩

end Prov
