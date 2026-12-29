import ProvConstraints.Order

/-!
# Layer (c), first half: merging

`mergeRounds` against any model of the rules: the equations it solves hold in every such model, so
its substitution is absorbed by every homomorphism, and it returns `none` only when there is no
homomorphism into a model at all.
-/

namespace Prov

variable {D : Type}

/-! ## The uniqueness constraints, one definition each -/

def Model.U24 (M : Model D) : Prop :=
  ∀ {gen1 e a t1_ gen2 t2_ : D}, M.stmt .wasGeneratedBy [gen1, e, a, t1_] → M.stmt .wasGeneratedBy [gen2, e, a, t2_] → gen1 = gen2

theorem U24_iff {M : Model D} : M.SatUniqueness Spec.constraint24 ↔ M.U24 := by
  constructor
  · intro h gen1 e a t1_ gen2 t2_ h0 h1
    refine h (look [("gen1", gen1), ("e", e), ("a", a), ("_t1", t1_), ("gen2", gen2), ("_t2", t2_)] M.ph) (fun _ => False) ⟨by simp, ?_⟩
    intro p hp
    simp only [Spec.constraint24, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl
    · exact ⟨h0, trivial⟩
    · exact ⟨h1, trivial⟩
  · intro h θ A ⟨_, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    exact h f0 f1

def Model.U25 (M : Model D) : Prop :=
  ∀ {inv1 e a t1_ inv2 t2_ : D}, M.stmt .wasInvalidatedBy [inv1, e, a, t1_] → M.stmt .wasInvalidatedBy [inv2, e, a, t2_] → inv1 = inv2

theorem U25_iff {M : Model D} : M.SatUniqueness Spec.constraint25 ↔ M.U25 := by
  constructor
  · intro h inv1 e a t1_ inv2 t2_ h0 h1
    refine h (look [("inv1", inv1), ("e", e), ("a", a), ("_t1", t1_), ("inv2", inv2), ("_t2", t2_)] M.ph) (fun _ => False) ⟨by simp, ?_⟩
    intro p hp
    simp only [Spec.constraint25, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl
    · exact ⟨h0, trivial⟩
    · exact ⟨h1, trivial⟩
  · intro h θ A ⟨_, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    exact h f0 f1

def Model.U26 (M : Model D) : Prop :=
  ∀ {start1 a e1_ a0 t1_ start2 e2_ t2_ : D}, M.stmt .wasStartedBy [start1, a, e1_, a0, t1_] → M.stmt .wasStartedBy [start2, a, e2_, a0, t2_] → start1 = start2

theorem U26_iff {M : Model D} : M.SatUniqueness Spec.constraint26 ↔ M.U26 := by
  constructor
  · intro h start1 a e1_ a0 t1_ start2 e2_ t2_ h0 h1
    refine h (look [("start1", start1), ("a", a), ("_e1", e1_), ("a0", a0), ("_t1", t1_), ("start2", start2), ("_e2", e2_), ("_t2", t2_)] M.ph) (fun _ => False) ⟨by simp, ?_⟩
    intro p hp
    simp only [Spec.constraint26, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl
    · exact ⟨h0, trivial⟩
    · exact ⟨h1, trivial⟩
  · intro h θ A ⟨_, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    exact h f0 f1

def Model.U27 (M : Model D) : Prop :=
  ∀ {end1 a e1_ a0 t1_ end2 e2_ t2_ : D}, M.stmt .wasEndedBy [end1, a, e1_, a0, t1_] → M.stmt .wasEndedBy [end2, a, e2_, a0, t2_] → end1 = end2

theorem U27_iff {M : Model D} : M.SatUniqueness Spec.constraint27 ↔ M.U27 := by
  constructor
  · intro h end1 a e1_ a0 t1_ end2 e2_ t2_ h0 h1
    refine h (look [("end1", end1), ("a", a), ("_e1", e1_), ("a0", a0), ("_t1", t1_), ("end2", end2), ("_e2", e2_), ("_t2", t2_)] M.ph) (fun _ => False) ⟨by simp, ?_⟩
    intro p hp
    simp only [Spec.constraint27, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl
    · exact ⟨h0, trivial⟩
    · exact ⟨h1, trivial⟩
  · intro h θ A ⟨_, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    exact h f0 f1

def Model.U28 (M : Model D) : Prop :=
  ∀ {a2 t1 t2_ start_ e_ a1_ t : D}, M.stmt .activity [a2, t1, t2_] → M.stmt .wasStartedBy [start_, a2, e_, a1_, t] → t1 = t

theorem U28_iff {M : Model D} : M.SatUniqueness Spec.constraint28 ↔ M.U28 := by
  constructor
  · intro h a2 t1 t2_ start_ e_ a1_ t h0 h1
    refine h (look [("a2", a2), ("t1", t1), ("_t2", t2_), ("_start", start_), ("_e", e_), ("_a1", a1_), ("t", t)] M.ph) (fun _ => False) ⟨by simp, ?_⟩
    intro p hp
    simp only [Spec.constraint28, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl
    · exact ⟨h0, trivial⟩
    · exact ⟨h1, trivial⟩
  · intro h θ A ⟨_, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    exact h f0 f1

def Model.U29 (M : Model D) : Prop :=
  ∀ {a2 t1_ t2 end_ e_ a1_ t : D}, M.stmt .activity [a2, t1_, t2] → M.stmt .wasEndedBy [end_, a2, e_, a1_, t] → t2 = t

theorem U29_iff {M : Model D} : M.SatUniqueness Spec.constraint29 ↔ M.U29 := by
  constructor
  · intro h a2 t1_ t2 end_ e_ a1_ t h0 h1
    refine h (look [("a2", a2), ("_t1", t1_), ("t2", t2), ("_end", end_), ("_e", e_), ("_a1", a1_), ("t", t)] M.ph) (fun _ => False) ⟨by simp, ?_⟩
    intro p hp
    simp only [Spec.constraint29, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl
    · exact ⟨h0, trivial⟩
    · exact ⟨h1, trivial⟩
  · intro h θ A ⟨_, hf⟩
    have f0 := hf _ (.head _)
    have f1 := hf _ (.tail _ (.head _))
    unpat [] at f0 f1
    exact h f0 f1

/-- Constraints 24 to 29, one field each. -/
structure Model.Unique (M : Model D) : Prop where
  u24 : M.U24
  u25 : M.U25
  u26 : M.U26
  u27 : M.U27
  u28 : M.U28
  u29 : M.U29

theorem uniqueness_iff {M : Model D} : (∀ r ∈ Spec.uniqueness, M.SatUniqueness r) ↔ M.Unique := by
  constructor
  · intro h
    exact {
      u24 := U24_iff.1 (h _ (by simp [Spec.uniqueness])),
      u25 := U25_iff.1 (h _ (by simp [Spec.uniqueness])),
      u26 := U26_iff.1 (h _ (by simp [Spec.uniqueness])),
      u27 := U27_iff.1 (h _ (by simp [Spec.uniqueness])),
      u28 := U28_iff.1 (h _ (by simp [Spec.uniqueness])),
      u29 := U29_iff.1 (h _ (by simp [Spec.uniqueness])) }
  · intro h r hr
    simp only [Spec.uniqueness, List.mem_cons, List.not_mem_nil, or_false] at hr
    rcases hr with rfl | rfl | rfl | rfl | rfl | rfl
    · exact U24_iff.2 h.u24
    · exact U25_iff.2 h.u25
    · exact U26_iff.2 h.u26
    · exact U27_iff.2 h.u27
    · exact U28_iff.2 h.u28
    · exact U29_iff.2 h.u29

/-! ## The equations hold in every model -/

theorem head?_eq_some {α : Type} {l : List α} {a : α} (h : l.head? = some a) : ∃ as, l = a :: as := by
  cases l with
  | nil => simp at h
  | cons b as => simp at h; subst h; exact ⟨as, rfl⟩

theorem pairEquations_sound {M : Model D} {b : Bool} (hS : M.Sat b) {g : Term → D} {B : Inst}
    (hg : M.Morph g B) {s t : Stmt} (hs : s ∈ B) (ht : t ∈ B) :
    ∀ p ∈ pairEquations s t, g p.1 = g p.2 := by
  have U := uniqueness_iff.1 hS.uniqueness
  intro p hp
  have h1 := hg.stmt s hs
  have h2 := hg.stmt t ht
  unfold pairEquations at hp
  rcases List.mem_append.1 hp with hp | hp
  · split at hp
    · rename_i hc
      obtain ⟨hr, hk, hh⟩ := hc
      refine zip_map_eq ?_ p hp
      cases ha : s.args with
      | nil => rw [ha] at hp; simp at hp
      | cons i as =>
        rw [ha] at hh h1
        obtain ⟨bs, hb⟩ := head?_eq_some hh.symm
        rw [hb] at h2 ⊢
        rw [← hr] at h2
        simp only [List.map_cons] at h1 h2 ⊢
        rw [hS.keys _ hk _ _ _ h1 h2]
    · simp at hp
  · split at hp
    all_goals first | (simp at hp; done) | skip
    all_goals
      rename_i e1 e2 e3 e4
      rw [e1, e2] at h1
      rw [e3, e4] at h2
      split at hp
      case isFalse => simp at hp
      case isTrue hc =>
        simp only [List.mem_cons, List.not_mem_nil, or_false] at hp
        subst hp
        simp only [List.map_cons, List.map_nil] at h1 h2
        first
        | (obtain ⟨rfl, rfl⟩ := hc
           first
           | exact U.u24 h1 h2
           | exact U.u25 h1 h2
           | exact U.u26 h1 h2
           | exact U.u27 h1 h2)
        | (subst hc
           first
           | exact U.u28 h1 h2
           | exact U.u29 h1 h2)

theorem mem_equations {B : Inst} {p : Term × Term} : p ∈ equations B ↔
    ∃ s ∈ B, ∃ t ∈ B, p ∈ pairEquations s t ∧ p.1 ≠ p.2 := by
  simp only [equations, List.mem_flatMap, List.mem_filter, decide_not, Bool.not_eq_eq_eq_not,
    Bool.not_true, decide_eq_false_iff_not, ne_eq]

theorem equations_sound {M : Model D} {b : Bool} (hS : M.Sat b) {g : Term → D} {B : Inst}
    (hg : M.Morph g B) : ∀ p ∈ equations B, g p.1 = g p.2 := by
  intro p hp
  obtain ⟨s, hs, t, ht, h, -⟩ := mem_equations.1 hp
  exact pairEquations_sound hS hg hs ht p h

/-- When no equation is left, the merged statements satisfy keys and uniqueness. -/
theorem equations_nil {B : Inst} (h : equations B = []) {s t : Stmt} (hs : s ∈ B) (ht : t ∈ B) :
    ∀ p ∈ pairEquations s t, p.1 = p.2 := by
  intro p hp
  apply Classical.byContradiction
  intro hne
  have := mem_equations.2 ⟨s, hs, t, ht, hp, hne⟩
  rw [h] at this; simp at this

/-! ## Each round removes a variable -/

/-- Terms that satisfy `P` keep it under a unifier of such terms. -/
theorem unify_preserves {P : Term → Prop} {t u : Term} {S : Subst} (h : unify t u = some S)
    (ht : P t) (hu : P u) {x : Term} (hx : P x) : P (S.app x) := by
  have hb : ∀ {n v}, P v → P ((Subst.bind n v).app x) := by
    intro n v hv
    cases x with
    | var m => simp only [Subst.app, Subst.bind]; split <;> assumption
    | _ => exact hx
  unfold unify at h
  split at h
  · cases h; exact hb hu
  · cases h; exact hb ht
  · split at h <;> simp at h; subst h; rw [Subst.app_id]; exact hx
  · cases h; rw [Subst.app_id]; exact hx
  · cases h
  · cases h

theorem unifyAll_preserves {P : Term → Prop} : ∀ {l : List (Term × Term)} {S : Subst},
    unifyAll l = some S → (∀ p ∈ l, P p.1 ∧ P p.2) → ∀ {x : Term}, P x → P (S.app x)
  | [], S, h, _, x, hx => by simp [unifyAll] at h; subst h; rw [Subst.app_id]; exact hx
  | (a, b) :: rest, S, h, hl, x, hx => by
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        have hab := hl (a, b) (by simp)
        rw [Subst.app_comp]
        refine unifyAll_preserves (P := P) h2 ?_ (unify_preserves (P := P) h1 hab.1 hab.2 hx)
        intro p hp
        obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
        have := hl q (by simp [hq])
        exact ⟨unify_preserves (P := P) h1 hab.1 hab.2 this.1,
          unify_preserves (P := P) h1 hab.1 hab.2 this.2⟩
  termination_by l => l.length

/-- The unifier of two different terms removes a variable of one of them. -/
theorem unify_removes {t u : Term} {S : Subst} (h : unify t u = some S) (hne : t ≠ u) :
    ∃ n, (t = .var n ∨ u = .var n) ∧ ∀ x, S.app x ≠ .var n := by
  have hb : ∀ {n v}, v ≠ .var n → ∀ x, (Subst.bind n v).app x ≠ .var n := by
    intro n v hv x
    cases x with
    | var m =>
      simp only [Subst.app, Subst.bind]
      split
      · exact hv
      · rename_i hm; intro h; cases h; exact hm rfl
    | _ => simp [Subst.app]
  unfold unify at h
  split at h
  · cases h; exact ⟨_, .inl rfl, hb (Ne.symm hne)⟩
  · cases h; exact ⟨_, .inr rfl, hb hne⟩
  · split at h <;> simp at h; rename_i hc; exact absurd (by rw [hc]) hne
  · exact absurd rfl hne
  · cases h
  · cases h

theorem unifyAll_removes {l : List (Term × Term)} {S : Subst} (h : unifyAll l = some S)
    (hne : ∀ p ∈ l, p.1 ≠ p.2) (hl : l ≠ []) :
    ∃ n, (∃ p ∈ l, p.1 = .var n ∨ p.2 = .var n) ∧ ∀ x, S.app x ≠ .var n := by
  cases l with
  | nil => exact absurd rfl hl
  | cons p rest =>
    obtain ⟨a, b⟩ := p
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        obtain ⟨n, hn, hr⟩ := unify_removes h1 (hne (a, b) (by simp))
        refine ⟨n, ⟨(a, b), by simp, hn⟩, fun x => ?_⟩
        rw [Subst.app_comp]
        refine unifyAll_preserves (P := fun t => t ≠ .var n) h2 ?_ (hr x)
        intro p hp
        obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
        exact ⟨hr _, hr _⟩

theorem pairEquations_mem {s t : Stmt} : ∀ p ∈ pairEquations s t,
    (p.1 ∈ s.args ∧ p.2 ∈ t.args) := by
  intro p hp
  unfold pairEquations at hp
  rcases List.mem_append.1 hp with hp | hp
  · split at hp
    · exact ⟨(List.of_mem_zip hp).1, (List.of_mem_zip hp).2⟩
    · simp at hp
  · split at hp
    all_goals first | (simp at hp; done) | skip
    all_goals
      rename_i e1 e2 e3 e4
      split at hp
      case isFalse => simp at hp
      case isTrue hc =>
        simp only [List.mem_cons, List.not_mem_nil, or_false] at hp
        subst hp
        rw [e2, e4]; simp

theorem equations_has {B : Inst} : ∀ p ∈ equations B, B.Has p.1 ∧ B.Has p.2 := by
  intro p hp
  obtain ⟨s, hs, t, ht, h, -⟩ := mem_equations.1 hp
  have := pairEquations_mem p h
  exact ⟨⟨s, hs, this.1⟩, ⟨t, ht, this.2⟩⟩

/-- `L` lists every variable of `I`. -/
def Inst.VarsIn (I : Inst) (L : List Nat) : Prop := ∀ n, I.Has (.var n) → n ∈ L

theorem varsIn_bound (I : Inst) : I.VarsIn (List.range I.bound) := fun _ h =>
  List.mem_range.2 (lt_bound h)

/-- After a round one variable less is needed. -/
theorem varsIn_round {B : Inst} {S : Subst} (h : unifyAll (equations B) = some S)
    (hne : equations B ≠ []) {L : List Nat} (hL : B.VarsIn L) :
    ∃ L', L'.length < L.length ∧ (S.inst B).VarsIn L' := by
  obtain ⟨n, ⟨p, hp, hn⟩, hr⟩ := unifyAll_removes h
    (fun p hp => (mem_equations.1 hp).elim fun _ h => h.2.elim fun _ h => h.2.2) hne
  have hnB : B.Has (.var n) := by
    have := equations_has p hp
    rcases hn with hn | hn <;> rw [hn] at this
    · exact this.1
    · exact this.2
  refine ⟨L.filter (· ≠ n), ?_, ?_⟩
  · exact List.length_filter_lt_length_iff_exists.2 ⟨n, hL n hnB, by simp⟩
  · intro m hm
    obtain ⟨u, hu, he⟩ := has_subst hm
    have h1 : m ≠ n := fun h' => hr u (by rw [he, h'])
    have h2 : B.Has (.var m) := by
      have := unifyAll_preserves (P := fun t => ∀ k, t = .var k → B.Has (.var k)) h
        (fun p hp => ⟨fun k hk => hk ▸ (equations_has p hp).1, fun k hk => hk ▸ (equations_has p hp).2⟩)
        (x := u) (fun k hk => hk ▸ hu)
      exact this m he
    simp [hL m h2, h1]

/-! ## What merging returns -/

theorem inst_comp (T S : Subst) (B : Inst) : (T.comp S).inst B = T.inst (S.inst B) := by
  simp only [Subst.inst, List.map_map]
  apply List.map_congr_left
  intro s _
  simp only [Subst.stmt, Function.comp, List.map_map, Stmt.mk.injEq, true_and, and_true]
  exact List.map_congr_left fun x _ => Subst.app_comp T S x

theorem inst_id (B : Inst) : Subst.id.inst B = B := by
  simp only [Subst.inst]
  conv => rhs; rw [← List.map_id B]
  apply List.map_congr_left
  intro s _
  simp [Subst.stmt, show Subst.id.app = id from funext Subst.app_id]

/-- `B'` is the merge of `B` under `S`: nothing is left to merge, and every homomorphism into a model
absorbs `S`. -/
structure Merged (B B' : Inst) (S : Subst) : Prop where
  eq : B' = S.inst B
  done : equations B' = []
  absorb : ∀ {D : Type} {M : Model D} {b : Bool}, M.Sat b → ∀ {g : Term → D}, M.Morph g B →
    ∀ x, g (S.app x) = g x

theorem mergeRounds_some : ∀ {fuel : Nat} {B B' : Inst}, mergeRounds fuel B = some B' →
    ∃ S, Merged B B' S
  | 0, _, _, h => by simp [mergeRounds] at h
  | fuel + 1, B, B', h => by
    rw [mergeRounds] at h
    split at h
    · rename_i he
      cases h
      exact ⟨Subst.id, (inst_id B).symm, he, fun _ _ _ x => by rw [Subst.app_id]⟩
    · split at h
      · cases h
      · rename_i S hS
        obtain ⟨T, hT⟩ := mergeRounds_some h
        refine ⟨T.comp S, by rw [inst_comp]; exact hT.eq, hT.done, fun hM g hg x => ?_⟩
        have h1 := unifyAll_absorb hS (equations_sound hM hg)
        rw [Subst.app_comp, hT.absorb hM (hg.subst h1), h1]

/-- If merging fails, the statements map into no model of the rules. -/
theorem mergeRounds_none : ∀ {fuel : Nat} {B : Inst} {L : List Nat}, mergeRounds fuel B = none →
    B.VarsIn L → L.length < fuel → ∀ {D : Type} {M : Model D} {b : Bool}, M.Sat b →
    ∀ {g : Term → D}, ¬ M.Morph g B
  | 0, _, _, _, _, hf => by omega
  | fuel + 1, B, L, h, hL, hf => by
    intro hM g hg
    rw [mergeRounds] at h
    split at h
    · cases h
    · rename_i he
      split at h
      · rename_i hS
        obtain ⟨S, hS'⟩ := unifyAll_some hg.toFixes (equations_sound hM hg)
        rw [hS] at hS'; cases hS'
      · rename_i S hS
        obtain ⟨L', h1, h2⟩ := varsIn_round hS he hL
        exact mergeRounds_none h h2 (by omega) hM
          (hg.subst (unifyAll_absorb hS (equations_sound hM hg)))

theorem mergeAll_some {B B' : Inst} (h : mergeAll B = some B') : ∃ S, Merged B B' S :=
  mergeRounds_some h

theorem mergeAll_none {B : Inst} (h : mergeAll B = none) {M : Model D} {b : Bool} (hM : M.Sat b)
    {g : Term → D} : ¬ M.Morph g B :=
  mergeRounds_none h (varsIn_bound B) (by simp) hM

end Prov
