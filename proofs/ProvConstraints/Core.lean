import ProvConstraints.Merge

/-!
# Layer (c), second half: what holds of the merged statements

`Ready B` collects what the later layers need: the statements are well-formed, nothing is left to
merge, and `B` is closed under inferences 11 and 15.
-/

namespace Prov

variable {D : Type}

/-! ## Well-formed statements -/

theorem length_one {α : Type} {l : List α} (h : l.length = 1) : ∃ a, l = [a] := by
  match l, h with | [a], _ => exact ⟨a, rfl⟩
theorem length_two {α : Type} {l : List α} (h : l.length = 2) : ∃ a b, l = [a, b] := by
  match l, h with | [a, b], _ => exact ⟨a, b, rfl⟩
theorem length_three {α : Type} {l : List α} (h : l.length = 3) : ∃ a b c, l = [a, b, c] := by
  match l, h with | [a, b, c], _ => exact ⟨a, b, c, rfl⟩
theorem length_four {α : Type} {l : List α} (h : l.length = 4) : ∃ a b c d, l = [a, b, c, d] := by
  match l, h with | [a, b, c, d], _ => exact ⟨a, b, c, d, rfl⟩
theorem length_five {α : Type} {l : List α} (h : l.length = 5) :
    ∃ a b c d e, l = [a, b, c, d, e] := by
  match l, h with | [a, b, c, d, e], _ => exact ⟨a, b, c, d, e, rfl⟩

/-- The arity of a relation. -/
def Rel.arity : Rel → Nat
  | .entity | .agent => 1
  | .alternateOf | .specializationOf | .hadMember => 2
  | .activity | .wasInformedBy | .wasAttributedTo | .wasInfluencedBy => 3
  | .wasGeneratedBy | .used | .wasInvalidatedBy | .actedOnBehalfOf | .wasAssociatedWith => 4
  | .wasStartedBy | .wasEndedBy => 5
  | .wasDerivedFrom => 6

def Term.isVar : Term → Prop
  | .var _ => True
  | _ => False

theorem isVar_iff {t : Term} : wellFormedStmt.isVar t = true ↔ t.isVar := by
  cases t <;> simp [wellFormedStmt.isVar, Term.isVar]

/-- `wellFormedStmt` as a proposition. -/
def WF (s : Stmt) : Prop :=
  (s.rel ≠ .wasDerivedFrom ∧ s.rel ≠ .wasAssociatedWith ∧ s.args.length = s.rel.arity ∧
    ∀ x ∈ s.args, x ≠ .ph) ∨
  (s.rel = .wasDerivedFrom ∧ ∃ id e2 e1 a g u, s.args = [id, e2, e1, a, g, u] ∧ id ≠ .ph ∧
    e2 ≠ .ph ∧ e1 ≠ .ph ∧ ¬ a.isVar ∧ (a = .ph → ¬ g.isVar ∧ ¬ u.isVar) ∧
    (a ≠ .ph → g ≠ .ph ∧ u ≠ .ph)) ∨
  (s.rel = .wasAssociatedWith ∧ ∃ id a ag pl, s.args = [id, a, ag, pl] ∧ id ≠ .ph ∧ a ≠ .ph ∧
    ag ≠ .ph ∧ ¬ pl.isVar)

theorem wf_iff {s : Stmt} : wellFormedStmt s = true → WF s := by
  obtain ⟨r, args, A⟩ := s
  intro h
  cases r
  case wasDerivedFrom =>
    right; left
    refine ⟨rfl, ?_⟩
    simp only [wellFormedStmt] at h
    split at h <;> try (simp_all; done)
    rename_i heq
    simp only [Stmt.mk.injEq, true_and] at heq
    obtain ⟨rfl, -⟩ := heq
    refine ⟨_, _, _, _, _, _, rfl, ?_⟩
    simp only [Bool.and_eq_true, decide_eq_true_eq, ne_eq, Bool.not_eq_true',
      ← Bool.not_eq_true, isVar_iff] at h
    obtain ⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩ := h
    refine ⟨h1, h2, h3, h4, ?_, ?_⟩
    · intro ha; rw [if_pos ha] at h5; simpa [isVar_iff, ← Bool.not_eq_true] using h5
    · intro ha; rw [if_neg ha] at h5; simpa using h5
  case wasAssociatedWith =>
    right; right
    refine ⟨rfl, ?_⟩
    simp only [wellFormedStmt] at h
    split at h <;> try (simp_all; done)
    rename_i heq
    simp only [Stmt.mk.injEq, true_and] at heq
    obtain ⟨rfl, -⟩ := heq
    refine ⟨_, _, _, _, rfl, ?_⟩
    simp only [Bool.and_eq_true, decide_eq_true_eq, ne_eq, Bool.not_eq_true',
      ← Bool.not_eq_true, isVar_iff] at h
    obtain ⟨⟨⟨h1, h2⟩, h3⟩, h4⟩ := h
    exact ⟨h1, h2, h3, h4⟩
  all_goals
    left
    simp only [wellFormedStmt, Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true] at h
    exact ⟨by simp, by simp, h.1, h.2⟩

section
variable {s : Stmt}

theorem WF.nonPh (h : WF s) (h1 : s.rel ≠ .wasDerivedFrom) (h2 : s.rel ≠ .wasAssociatedWith) :
    s.args.length = s.rel.arity ∧ ∀ x ∈ s.args, x ≠ .ph := by
  rcases h with h | h | h
  · exact h.2.2
  · exact absurd h.1 h1
  · exact absurd h.1 h2

theorem WF.derivation (h : WF s) (hr : s.rel = .wasDerivedFrom) :
    ∃ id e2 e1 a g u, s.args = [id, e2, e1, a, g, u] ∧ id ≠ .ph ∧
    e2 ≠ .ph ∧ e1 ≠ .ph ∧ ¬ a.isVar ∧ (a = .ph → ¬ g.isVar ∧ ¬ u.isVar) ∧
    (a ≠ .ph → g ≠ .ph ∧ u ≠ .ph) := by
  rcases h with h | h | h
  · exact absurd hr h.1
  · exact h.2
  · rw [hr] at h; simp at h

theorem WF.association (h : WF s) (hr : s.rel = .wasAssociatedWith) :
    ∃ id a ag pl, s.args = [id, a, ag, pl] ∧ id ≠ .ph ∧ a ≠ .ph ∧ ag ≠ .ph ∧ ¬ pl.isVar := by
  rcases h with h | h | h
  · exact absurd hr h.2.1
  · rw [hr] at h; simp at h
  · exact h.2
end

theorem WF.length {s : Stmt} (h : WF s) : s.args.length = s.rel.arity := by
  rcases h with h | ⟨hr, _, _, _, _, _, _, h, _⟩ | ⟨hr, _, _, _, _, h, _⟩
  · exact h.2.2.1
  · rw [h, hr]; rfl
  · rw [h, hr]; rfl

theorem eq_of_zip {α : Type} : ∀ {l m : List α}, l.length = m.length → (∀ p ∈ l.zip m, p.1 = p.2) →
    l = m
  | [], [], _, _ => rfl
  | a :: l, b :: m, hl, h => by
    have h1 : a = b := h (a, b) (by simp)
    have h2 : l = m := eq_of_zip (by simpa using hl) fun p hp => h p (by simp [hp])
    rw [h1, h2]

/-- The substitution keeps terms different from the placeholder. -/
def Subst.NonPh (S : Subst) : Prop := ∀ x, x ≠ .ph → S.app x ≠ .ph

theorem Subst.app_of_not_isVar {S : Subst} {t : Term} (h : ¬ t.isVar) : S.app t = t := by
  cases t <;> simp_all [Subst.app, Term.isVar]

theorem WF.subst {s : Stmt} (h : WF s) {S : Subst} (hS : S.NonPh) : WF (S.stmt s) := by
  rcases h with ⟨h1, h2, h3, h4⟩ | ⟨hr, id, e2, e1, a, g, u, ha, h1, h2, h3, h4, h5, h6⟩ |
    ⟨hr, id, a, ag, pl, ha, h1, h2, h3, h4⟩
  · refine .inl ⟨h1, h2, by simpa [Subst.stmt] using h3, ?_⟩
    intro x hx
    obtain ⟨y, hy, rfl⟩ := List.mem_map.1 hx
    exact hS y (h4 y hy)
  · refine .inr (.inl ⟨hr, S.app id, S.app e2, S.app e1, a, S.app g, S.app u, ?_, hS _ h1, hS _ h2,
      hS _ h3, h4, ?_, ?_⟩)
    · simp [Subst.stmt, ha, Subst.app_of_not_isVar h4]
    · intro ha
      obtain ⟨hg, hu⟩ := h5 ha
      rw [Subst.app_of_not_isVar hg, Subst.app_of_not_isVar hu]; exact ⟨hg, hu⟩
    · intro ha; exact ⟨hS _ (h6 ha).1, hS _ (h6 ha).2⟩
  · refine .inr (.inr ⟨hr, S.app id, S.app a, S.app ag, pl, ?_, hS _ h1, hS _ h2, hS _ h3, h4⟩)
    simp [Subst.stmt, ha, Subst.app_of_not_isVar h4]

/-! ## Merging never makes a term a placeholder -/

theorem not_unify_ph {l : List (Term × Term)} {S : Subst} (h : unifyAll l = some S) {p : Term × Term}
    (hp : p ∈ l) : ¬ (p.1 = .ph ∧ ¬ p.2.isVar ∧ p.2 ≠ .ph) ∧ ¬ (p.2 = .ph ∧ ¬ p.1.isVar ∧ p.1 ≠ .ph) := by
  have := unifyAll_unifies h p hp
  constructor
  · rintro ⟨h1, h2, h3⟩
    rw [h1, Subst.app_of_not_isVar h2] at this; exact h3 this.symm
  · rintro ⟨h1, h2, h3⟩
    rw [h1, Subst.app_of_not_isVar h2] at this; exact h3 this

theorem equations_nonPh {B : Inst} (hB : ∀ s ∈ B, WF s) {S : Subst}
    (h : unifyAll (equations B) = some S) : ∀ p ∈ equations B, p.1 ≠ .ph ∧ p.2 ≠ .ph := by
  intro p hp
  obtain ⟨s, hs, t, ht, hpE, hne⟩ := mem_equations.1 hp
  -- every pair of equal position that differs is an equation
  have key : s.rel = t.rel → s.rel ∈ Spec.keyRelations → s.args.head? = t.args.head? →
      ∀ q ∈ s.args.zip t.args, q.1 ≠ q.2 → q ∈ equations B := by
    intro h1 h2 h3 q hq hne
    refine mem_equations.2 ⟨s, hs, t, ht, ?_, hne⟩
    unfold pairEquations
    rw [if_pos ⟨h1, h2, h3⟩]
    exact List.mem_append_left _ hq
  have bad := fun q hq => not_unify_ph h (p := q) hq
  have hws := hB s hs
  have hwt := hB t ht
  have hmem := pairEquations_mem p hpE
  by_cases h1 : s.rel ≠ .wasDerivedFrom ∧ s.rel ≠ .wasAssociatedWith ∧
      t.rel ≠ .wasDerivedFrom ∧ t.rel ≠ .wasAssociatedWith
  · exact ⟨(hws.nonPh h1.1 h1.2.1).2 _ hmem.1, (hwt.nonPh h1.2.2.1 h1.2.2.2).2 _ hmem.2⟩
  · -- the statements are two derivations or two associations
    have hz : s.rel = t.rel ∧ s.rel ∈ Spec.keyRelations ∧ s.args.head? = t.args.head? ∧
        p ∈ s.args.zip t.args := by
      unfold pairEquations at hpE
      rcases List.mem_append.1 hpE with h' | h'
      · split at h'
        · rename_i hc; exact ⟨hc.1, hc.2.1, hc.2.2, h'⟩
        · simp at h'
      · exfalso; apply h1
        split at h' <;> first | (simp at h'; done) | skip
        all_goals
          rename_i e1 e2 e3 e4
          rw [e1, e3]; decide
    obtain ⟨hr, hk, hh, hz⟩ := hz
    have key := key hr hk hh
    by_cases hd : s.rel = .wasDerivedFrom
    · obtain ⟨i, x, y, a, g, u, ea, n1, n2, n3, n4, n5, n6⟩ := hws.derivation hd
      obtain ⟨i', x', y', a', g', u', ea', n1', n2', n3', n4', n5', n6'⟩ := hwt.derivation (hr ▸ hd)
      rw [ea, ea'] at key hz
      simp only [List.zip_cons_cons, List.zip_nil_left, List.mem_cons, List.not_mem_nil, or_false]
        at key hz
      -- the activities are both given or both left out
      have haA : a = .ph ↔ a' = .ph := by
        constructor
        · intro e
          apply Classical.byContradiction; intro e'
          exact (bad _ (key (a, a') (by simp) (fun h => e' (Eq.trans (Eq.symm h) e)))).1 ⟨e, n4', e'⟩
        · intro e
          apply Classical.byContradiction; intro e'
          exact (bad _ (key (a, a') (by simp) (fun h => e' (Eq.trans h e)))).2 ⟨e, n4, e'⟩
      have hb := bad p hp
      by_cases e : a = .ph
      · have e' := haA.1 e
        obtain ⟨m1, m2⟩ := n5 e
        obtain ⟨m1', m2'⟩ := n5' e'
        have : ∀ q : Term × Term, q ∈ equations B → ¬ q.1.isVar → ¬ q.2.isVar →
            q.1 ≠ q.2 → q.1 ≠ .ph ∧ q.2 ≠ .ph := by
          intro q hq v1 v2 hne
          have hb := bad q hq
          refine ⟨fun h => hb.1 ⟨h, v2, fun h' => hne (h.trans h'.symm)⟩,
            fun h => hb.2 ⟨h, v1, fun h' => hne (h'.trans h.symm)⟩⟩
        rcases hz with rfl | rfl | rfl | rfl | rfl | rfl
        · exact ⟨n1, n1'⟩
        · exact ⟨n2, n2'⟩
        · exact ⟨n3, n3'⟩
        · exact this _ hp n4 n4' hne
        · exact this _ hp m1 m1' hne
        · exact this _ hp m2 m2' hne
      · have e' := fun h => e (haA.2 h)
        rcases hz with rfl | rfl | rfl | rfl | rfl | rfl
        · exact ⟨n1, n1'⟩
        · exact ⟨n2, n2'⟩
        · exact ⟨n3, n3'⟩
        · exact ⟨e, e'⟩
        · exact ⟨(n6 e).1, (n6' e').1⟩
        · exact ⟨(n6 e).2, (n6' e').2⟩
    · have ha : s.rel = .wasAssociatedWith := by
        apply Classical.byContradiction; intro ha
        exact h1 ⟨hd, ha, hr ▸ hd, hr ▸ ha⟩
      obtain ⟨i, a, ag, pl, ea, n1, n2, n3, n4⟩ := hws.association ha
      obtain ⟨i', a', ag', pl', ea', n1', n2', n3', n4'⟩ := hwt.association (hr ▸ ha)
      rw [ea, ea'] at hz
      simp only [List.zip_cons_cons, List.zip_nil_left, List.mem_cons, List.not_mem_nil, or_false]
        at hz
      have hb := bad p hp
      rcases hz with rfl | rfl | rfl | rfl
      · exact ⟨n1, n1'⟩
      · exact ⟨n2, n2'⟩
      · exact ⟨n3, n3'⟩
      · exact ⟨fun h => hb.1 ⟨h, n4', fun h' => hne (h.trans h'.symm)⟩,
          fun h => hb.2 ⟨h, n4, fun h' => hne (h'.trans h.symm)⟩⟩

theorem mergeRounds_wf : ∀ {fuel : Nat} {B B' : Inst}, mergeRounds fuel B = some B' →
    (∀ s ∈ B, WF s) → ∃ S, Merged B B' S ∧ S.NonPh ∧ ∀ s ∈ B', WF s
  | 0, _, _, h, _ => by simp [mergeRounds] at h
  | fuel + 1, B, B', h, hB => by
    rw [mergeRounds] at h
    split at h
    · rename_i he
      cases h
      exact ⟨Subst.id, ⟨(inst_id B).symm, he, fun _ _ _ x => by rw [Subst.app_id]⟩,
        fun x hx => by rwa [Subst.app_id], hB⟩
    · split at h
      · cases h
      · rename_i S hS
        have hn : S.NonPh := fun x hx =>
          unifyAll_preserves (P := fun t => t ≠ .ph) hS (equations_nonPh hB hS) hx
        have hB1 : ∀ s ∈ S.inst B, WF s := by
          intro s hs
          obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
          exact (hB u hu).subst hn
        obtain ⟨T, hT, hTn, hw⟩ := mergeRounds_wf h hB1
        refine ⟨T.comp S, ⟨by rw [inst_comp]; exact hT.eq, hT.done, fun hM g hg x => ?_⟩, ?_, hw⟩
        · have h1 := unifyAll_absorb hS (equations_sound hM hg)
          rw [Subst.app_comp, hT.absorb hM (hg.subst h1), h1]
        · intro x hx; rw [Subst.app_comp]; exact hTn _ (hn x hx)

/-! ## The statements added before merging -/

/-- What `derivationEvents` adds. -/
theorem mem_derivationEvents : ∀ {n : Nat} {I : Inst} {s : Stmt}, s ∈ derivationEvents n I →
    ∃ id e2 e1 a g u A m, ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], A⟩ ∈ I ∧ a ≠ .ph ∧ g ≠ .ph ∧
      u ≠ .ph ∧ n ≤ m ∧ (s = ⟨.used, [u, a, e1, .var m], []⟩ ∨
        s = ⟨.wasGeneratedBy, [g, e2, a, .var m], []⟩)
  | n, [], s, h => by simp [derivationEvents] at h
  | n, x :: I, s, h => by
    rw [derivationEvents] at h
    rcases List.mem_append.1 h with h | h
    · unfold derivationEvents.ofStmt at h
      split at h
      · rename_i id e2 e1 a g u A _
        split at h
        · rename_i hn
          simp only [List.mem_cons, List.not_mem_nil, or_false] at h
          rcases h with rfl | rfl
          · exact ⟨id, e2, e1, a, g, u, A, n, by simp, hn.1, hn.2.1, hn.2.2, by omega, .inl rfl⟩
          · exact ⟨id, e2, e1, a, g, u, A, n + 1, by simp, hn.1, hn.2.1, hn.2.2, by omega, .inr rfl⟩
        · simp at h
      · simp at h
    · obtain ⟨id, e2, e1, a, g, u, A, m, h1, h2, h3, h4, h5, h6⟩ := mem_derivationEvents h
      exact ⟨id, e2, e1, a, g, u, A, m, List.mem_cons_of_mem _ h1, h2, h3, h4, by omega, h6⟩

/-- `derivationEvents` applies inference 11 to every derivation. -/
theorem derivationEvents_mem : ∀ {n : Nat} {I : Inst} {id e2 e1 a g u : Term} {A : List Attr},
    ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], A⟩ ∈ I → a ≠ .ph → g ≠ .ph → u ≠ .ph →
    ∃ m m', ⟨.used, [u, a, e1, .var m], []⟩ ∈ derivationEvents n I ∧
      ⟨.wasGeneratedBy, [g, e2, a, .var m'], []⟩ ∈ derivationEvents n I
  | n, [], _, _, _, _, _, _, _, h, _, _, _ => by simp at h
  | n, x :: I, id, e2, e1, a, g, u, A, h, ha, hg, hu => by
    rcases List.mem_cons.1 h with rfl | h
    · rw [derivationEvents, derivationEvents.ofStmt, if_pos ⟨ha, hg, hu⟩]
      exact ⟨n, n + 1, by simp, by simp⟩
    · rw [derivationEvents]
      obtain ⟨m, m', h1, h2⟩ := derivationEvents_mem (n := n + 2) h ha hg hu
      exact ⟨m, m', List.mem_append_right _ h1, List.mem_append_right _ h2⟩

theorem mem_influences {I : Inst} {s : Stmt} : s ∈ influences I ↔ ∃ t ∈ I, t.rel ∈ influencing ∧
    s = ⟨.wasInfluencedBy, t.args.take 3, t.attrs⟩ := by
  simp only [influences, List.mem_map, List.mem_filter, decide_eq_true_eq]
  constructor
  · rintro ⟨t, ⟨h1, h2⟩, rfl⟩; exact ⟨t, h1, h2, rfl⟩
  · rintro ⟨t, h1, h2, rfl⟩; exact ⟨t, ⟨h1, h2⟩, rfl⟩

theorem core_wf {E : Inst} (hE : ∀ s ∈ E, WF s) : ∀ s ∈ core E, WF s := by
  have hC : ∀ s ∈ E ++ derivationEvents E.bound E, WF s := by
    intro s hs
    rcases List.mem_append.1 hs with hs | hs
    · exact hE s hs
    · obtain ⟨id, e2, e1, a, g, u, A, m, h1, ha, hg, hu, -, h⟩ := mem_derivationEvents hs
      obtain ⟨_, _, _, _, _, _, he, n1, n2, n3, -⟩ := (hE _ h1).derivation rfl
      cases he
      rcases h with rfl | rfl
      · exact .inl ⟨by simp, by simp, rfl, by simp [*]⟩
      · exact .inl ⟨by simp, by simp, rfl, by simp [*]⟩
  intro s hs
  rcases List.mem_append.1 hs with hs | hs
  · exact hC s hs
  · obtain ⟨t, ht, hr, rfl⟩ := mem_influences.1 hs
    have hw := hC t ht
    refine .inl ⟨by simp, by simp, ?_, ?_⟩
    · rcases hw with ⟨h1, h2, h3, h4⟩ | ⟨-, _, _, _, _, _, _, ha, -⟩ | ⟨-, _, _, _, _, ha, -⟩
      · simp only [List.length_take, h3, Rel.arity]
        revert hr; cases t.rel <;> simp [influencing]
      · simp [ha, Rel.arity]
      · simp [ha, Rel.arity]
    · intro x hx
      rcases hw with ⟨h1, h2, h3, h4⟩ | ⟨-, _, _, _, _, _, _, ha, n1, n2, n3, -⟩ |
        ⟨-, _, _, _, _, ha, n1, n2, n3, -⟩
      · exact h4 x (List.mem_of_mem_take hx)
      · simp only [ha, List.take_succ_cons, List.take_zero, List.mem_cons, List.not_mem_nil,
          or_false] at hx
        rcases hx with rfl | rfl | rfl <;> assumption
      · simp only [ha, List.take_succ_cons, List.take_zero, List.mem_cons, List.not_mem_nil,
          or_false] at hx
        rcases hx with rfl | rfl | rfl <;> assumption

/-! ## `Ready` -/

/-- What the later layers use of the merged statements. -/
structure Ready (B : Inst) : Prop where
  wf : ∀ s ∈ B, WF s
  done : equations B = []
  derivation : ∀ {id e2 e1 a g u A}, ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], A⟩ ∈ B → a ≠ .ph →
    g ≠ .ph → u ≠ .ph → (∃ t A, ⟨.used, [u, a, e1, t], A⟩ ∈ B) ∧
      ∃ t A, ⟨.wasGeneratedBy, [g, e2, a, t], A⟩ ∈ B
  influence : ∀ s ∈ B, s.rel ∈ influencing → ⟨.wasInfluencedBy, s.args.take 3, s.attrs⟩ ∈ B

theorem core_derivation {E : Inst} {id e2 e1 a g u : Term} {A : List Attr}
    (h : ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], A⟩ ∈ core E) :
    ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], A⟩ ∈ E := by
  rcases List.mem_append.1 h with h | h
  · rcases List.mem_append.1 h with h | h
    · exact h
    · obtain ⟨_, _, _, _, _, _, _, _, -, -, -, -, -, h⟩ := mem_derivationEvents h
      rcases h with h | h <;> cases h
  · obtain ⟨_, _, _, h⟩ := mem_influences.1 h
    cases h

theorem ready_of_merged {E B : Inst} (hE : ∀ s ∈ E, WF s) (h : mergeAll (core E) = some B) :
    ∃ S, Merged (core E) B S ∧ S.NonPh ∧ Ready B := by
  obtain ⟨S, hS, hn, hw⟩ := mergeRounds_wf h (core_wf hE)
  refine ⟨S, hS, hn, hw, hS.done, ?_, ?_⟩
  · intro id e2 e1 a g u A hd ha hg hu
    rw [hS.eq] at hd ⊢
    obtain ⟨⟨r, args, A'⟩, hs, he⟩ := List.mem_map.1 hd
    simp only [Subst.stmt, Stmt.mk.injEq] at he
    obtain ⟨rfl, he, rfl⟩ := he
    obtain ⟨i, x, y, a', g', u', ha', -⟩ := (core_wf hE _ hs).derivation rfl
    simp only at ha'
    subst ha'
    simp only [List.map_cons, List.map_nil, List.cons.injEq, and_true] at he
    obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩ := he
    have np : ∀ t, S.app t ≠ .ph → t ≠ .ph := fun t h h' => h (by rw [h']; rfl)
    obtain ⟨m, m', h1, h2⟩ := derivationEvents_mem (n := E.bound) (core_derivation hs) (np _ ha)
      (np _ hg) (np _ hu)
    refine ⟨⟨_, _, List.mem_map.2 ⟨_, List.mem_append_left _ (List.mem_append_right _ h1), rfl⟩⟩,
      ⟨_, _, List.mem_map.2 ⟨_, List.mem_append_left _ (List.mem_append_right _ h2), rfl⟩⟩⟩
  · intro s hs hr
    rw [hS.eq] at hs ⊢
    obtain ⟨t, ht, rfl⟩ := List.mem_map.1 hs
    refine List.mem_map.2 ⟨⟨.wasInfluencedBy, t.args.take 3, t.attrs⟩, ?_, ?_⟩
    · refine List.mem_append_right _ (mem_influences.2 ⟨t, ?_, hr, rfl⟩)
      rcases List.mem_append.1 ht with h | h
      · exact h
      · obtain ⟨_, _, _, rfl⟩ := mem_influences.1 h
        simp [Subst.stmt, influencing] at hr
    · simp [Subst.stmt, List.map_take]

/-! ## The added statements hold in every model -/

/-- A homomorphism of the expanded instance extends to what the fast method adds. -/
theorem core_morph {M : Model D} {b : Bool} (hM : M.Sat b) {E : Inst} (hE : ∀ s ∈ E, WF s)
    {ρ : Term → D} (hρ : M.Morph ρ E) (hn : M.NonPh ρ E) :
    ∃ g, M.Morph g (core E) ∧ ∀ t, E.Has t → g t = ρ t := by
  have X := hM.shallow
  -- extend over the derivations, one after the other
  have ext : ∀ (I : Inst) (n : Nat) (g : Term → D), (∀ s ∈ I, s ∈ E) → E.bound ≤ n → M.Fixes g →
      (∀ t, E.Has t → g t = ρ t) → ∃ g', M.Fixes g' ∧ (∀ t, E.Has t → g' t = ρ t) ∧
      (∀ m < n, g' (.var m) = g (.var m)) ∧
      ∀ s ∈ derivationEvents n I, M.stmt s.rel (s.args.map g') := by
    intro I
    induction I with
    | nil => intro n g _ _ hf ha; exact ⟨g, hf, ha, fun _ _ => rfl, by simp [derivationEvents]⟩
    | cons s I ih =>
      intro n g hI hb hf ha
      have hI' : ∀ s ∈ I, s ∈ E := fun s hs => hI s (List.mem_cons_of_mem _ hs)
      rw [derivationEvents]
      have skip : ∃ g', M.Fixes g' ∧ (∀ t, E.Has t → g' t = ρ t) ∧
          (∀ m < n, g' (.var m) = g (.var m)) ∧
          ∀ s ∈ [] ++ derivationEvents (n + 2) I, M.stmt s.rel (s.args.map g') := by
        obtain ⟨g', f1, f2, f3, f4⟩ := ih (n + 2) g hI' (by omega) hf ha
        exact ⟨g', f1, f2, fun m hm => f3 m (by omega), f4⟩
      unfold derivationEvents.ofStmt
      split
      · rename_i id e2 e1 a γ υ A
        split
        · rename_i hnp
          have hmem := hI _ List.mem_cons_self
          have st := hρ.stmt _ hmem
          simp only [List.map_cons, List.map_nil] at st
          have has : ∀ t, t ∈ [id, e2, e1, a, γ, υ] → E.Has t := fun t ht => ⟨_, hmem, ht⟩
          have np : ∀ t, t ∈ [id, e2, e1, a, γ, υ] → t ≠ .ph → ρ t ≠ M.ph := fun t ht h h' =>
            h (hn t (has t ht) h')
          obtain ⟨t1, t2, -, h1, h2⟩ := X.i11 (np a (by simp) hnp.1) (np γ (by simp) hnp.2.1)
            (np υ (by simp) hnp.2.2) st
          have old : ∀ t, E.Has t → t ≠ .var n ∧ t ≠ .var (n + 1) := by
            intro t ht
            constructor <;> (rintro rfl; have := lt_bound ht; omega)
          let g1 : Term → D := fun t => if t = .var n then t1 else if t = .var (n + 1) then t2 else g t
          obtain ⟨g', f1, f2, f3, f4⟩ := ih (n + 2) g1 hI' (by omega)
            ⟨fun c => by simp [g1, hf.const], by simp [g1, hf.ph]⟩
            (fun t ht => by simp [g1, old t ht, ha t ht])
          refine ⟨g', f1, f2, ?_, ?_⟩
          · intro m hm
            rw [f3 m (by omega)]
            simp only [g1, Term.var.injEq]
            rw [if_neg (by omega), if_neg (by omega)]
          · intro s hs
            simp only [List.cons_append, List.nil_append] at hs
            rcases List.mem_cons.1 hs with rfl | hs
            · simp only [List.map_cons, List.map_nil]
              rw [f2 _ (has _ (by simp)), f2 _ (has _ (by simp)), f2 _ (has _ (by simp)),
                f3 n (by omega)]
              simpa [g1] using h1
            rcases List.mem_cons.1 hs with rfl | hs
            · simp only [List.map_cons, List.map_nil]
              rw [f2 _ (has _ (by simp)), f2 _ (has _ (by simp)), f2 _ (has _ (by simp)),
                f3 (n + 1) (by omega)]
              simpa [g1] using h2
            · exact f4 s hs
        · exact skip
      · exact skip
  obtain ⟨g, hf, ha, -, hd⟩ := ext E E.bound ρ (fun _ h => h) (Nat.le_refl _) hρ.toFixes
    (fun _ _ => rfl)
  have hC : M.Morph g (E ++ derivationEvents E.bound E) := by
    refine ⟨hf, ?_, ?_⟩
    · intro s hs
      rcases List.mem_append.1 hs with hs | hs
      · rw [List.map_congr_left fun t ht => ha t ⟨s, hs, ht⟩]; exact hρ.stmt s hs
      · exact hd s hs
    · intro s hs x hx
      rcases List.mem_append.1 hs with hs | hs
      · rw [List.map_congr_left fun t ht => ha t ⟨s, hs, ht⟩]; exact hρ.attr s hs x hx
      · obtain ⟨_, _, _, _, _, _, _, _, -, -, -, -, -, h⟩ := mem_derivationEvents hs
        rcases h with rfl | rfl <;> simp at hx
  have hCw : ∀ s ∈ E ++ derivationEvents E.bound E, WF s := fun s hs =>
    core_wf hE s (List.mem_append_left _ hs)
  have hinf : ∀ t ∈ E ++ derivationEvents E.bound E, t.rel ∈ influencing →
      M.stmt .wasInfluencedBy ((t.args.take 3).map g) ∧
      ∀ x ∈ t.attrs, M.attr .wasInfluencedBy ((t.args.take 3).map g) x := by
    rintro ⟨r, args, A⟩ ht hr
    have st := hC.stmt _ ht
    have at' := hC.attr _ ht
    have hw := hCw _ ht
    simp only [influencing, List.mem_cons, List.not_mem_nil, or_false] at hr
    simp only at st at' ⊢
    rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · obtain ⟨_, _, _, _, rfl⟩ := length_four (hw.nonPh (by simp) (by simp)).1
      have := X.i15_1 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, rfl⟩ := length_four (hw.nonPh (by simp) (by simp)).1
      have := X.i15_2 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, rfl⟩ := length_three (hw.nonPh (by simp) (by simp)).1
      have := X.i15_3 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, _, rfl⟩ := length_five (hw.nonPh (by simp) (by simp)).1
      have := X.i15_4 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, _, rfl⟩ := length_five (hw.nonPh (by simp) (by simp)).1
      have := X.i15_5 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, rfl⟩ := length_four (hw.nonPh (by simp) (by simp)).1
      have := X.i15_6 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, _, _, e, -⟩ := hw.derivation rfl
      simp only at e; subst e
      have := X.i15_7 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, rfl⟩ := length_three (hw.nonPh (by simp) (by simp)).1
      have := X.i15_8 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, e, -⟩ := hw.association rfl
      simp only at e; subst e
      have := X.i15_9 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
    · obtain ⟨_, _, _, _, rfl⟩ := length_four (hw.nonPh (by simp) (by simp)).1
      have := X.i15_10 st; exact ⟨this.1, fun x hx => this.2 x (at' x hx)⟩
  refine ⟨g, ⟨hf, ?_, ?_⟩, ha⟩
  · intro s hs
    rcases List.mem_append.1 hs with hs | hs
    · exact hC.stmt s hs
    · obtain ⟨t, ht, hr, rfl⟩ := mem_influences.1 hs
      exact (hinf t ht hr).1
  · intro s hs x hx
    rcases List.mem_append.1 hs with hs | hs
    · exact hC.attr s hs x hx
    · obtain ⟨t, ht, hr, rfl⟩ := mem_influences.1 hs
      exact (hinf t ht hr).2 x hx

end Prov
