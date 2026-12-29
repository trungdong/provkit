import ProvConstraints.NoPh

/-!
# Normalization terminates

`terminates`: from every instance some sequence of steps ends in a normal form or in a failure. The
specification asserts this in section 7.1 without a proof. The steps are taken with merging first, and
six numbers decrease in lexicographic order:

1. entities (declared, or specializing something), activities, derivations, attributions and
   delegations that still lack what inferences 7, 8, 11, 13 and 14 ask for;
2. triggers of starts and ends that lack the generation of inferences 9 and 10;
3. pairs of activities that lack what inferences 5 and 6 ask for;
4. facts that inferences 12 and 15 to 21 can still add over the terms there are;
5. existential variables;
6. statements.
-/

namespace Prov

/-! ## Finite covers -/

section
variable {α β : Type}

/-- At most `n` things satisfy `P`. -/
def Cov (P : α → Prop) (n : Nat) : Prop := ∃ l : List α, l.length ≤ n ∧ ∀ x, P x → x ∈ l

theorem Cov.mono {P Q : α → Prop} {n : Nat} (h : Cov P n) (hs : ∀ x, Q x → P x) : Cov Q n :=
  h.elim fun l h => ⟨l, h.1, fun x hx => h.2 x (hs x hx)⟩

theorem Cov.strict {P Q : α → Prop} {n : Nat} (h : Cov P n) (hs : ∀ x, Q x → P x) {y : α} (hy : P y)
    (hn : ¬ Q y) : ∃ m, m < n ∧ Cov Q m := by
  classical
  obtain ⟨l, hl, h⟩ := h
  refine ⟨(l.filter fun x => decide (x ≠ y)).length, ?_, _, Nat.le_refl _, ?_⟩
  · exact Nat.lt_of_lt_of_le (List.length_filter_lt_length_iff_exists.2 ⟨y, h y hy, by simp⟩) hl
  · intro x hx
    refine List.mem_filter.2 ⟨h x (hs x hx), ?_⟩
    simp only [ne_eq, decide_eq_true_eq]
    rintro rfl; exact hn hx

theorem Cov.image {P : α → Prop} {Q : β → Prop} {n : Nat} (h : Cov P n) (f : α → β)
    (hs : ∀ y, Q y → ∃ x, P x ∧ f x = y) : Cov Q n := by
  obtain ⟨l, hl, h⟩ := h
  refine ⟨l.map f, by simpa using hl, fun y hy => ?_⟩
  obtain ⟨x, hx, rfl⟩ := hs y hy
  exact List.mem_map.2 ⟨x, h x hx, rfl⟩

/-- The lists of length at most `n` over the elements of `l`. -/
def listsOver (l : List α) : Nat → List (List α)
  | 0 => [[]]
  | n + 1 => [] :: l.flatMap fun x => (listsOver l n).map (x :: ·)

theorem mem_listsOver {l : List α} : ∀ {n : Nat} {m : List α}, m.length ≤ n → (∀ x ∈ m, x ∈ l) →
    m ∈ listsOver l n
  | 0, m, h, _ => by
    have : m = [] := List.length_eq_zero_iff.1 (by omega)
    subst this; simp [listsOver]
  | n + 1, [], _, _ => by simp [listsOver]
  | n + 1, x :: m, h, hm => by
    refine List.mem_cons_of_mem _ (List.mem_flatMap.2 ⟨x, hm x (by simp), List.mem_map.2 ⟨m, ?_, rfl⟩⟩)
    exact mem_listsOver (by simpa using h) fun y hy => hm y (by simp [hy])
end

/-! ## What is still lacking -/

section
variable (T : Rel → List Term → Prop) (W : Rel → List Term → Attr → Prop)

inductive L1 : Nat × List Term → Prop
  | i7 {e : Term} (h : T .entity [e] ∨ ∃ x, T .specializationOf [e, x])
      (n : ¬ ((∃ g a t, T .wasGeneratedBy [g, e, a, t]) ∧ ∃ i a t, T .wasInvalidatedBy [i, e, a, t])) :
      L1 (7, [e])
  | i8 {a t1 t2 : Term} (h : T .activity [a, t1, t2])
      (n : ¬ ((∃ s e b, T .wasStartedBy [s, a, e, b, t1]) ∧ ∃ s e b, T .wasEndedBy [s, a, e, b, t2])) :
      L1 (8, [a, t1, t2])
  | i11 {i e2 e1 a g u : Term} (ha : a ≠ .ph) (hg : g ≠ .ph) (hu : u ≠ .ph)
      (h : T .wasDerivedFrom [i, e2, e1, a, g, u])
      (n : ¬ ((∃ t, T .used [u, a, e1, t]) ∧ ∃ t, T .wasGeneratedBy [g, e2, a, t])) :
      L1 (11, [e2, e1, a, g, u])
  | i13 {i e ag : Term} (h : T .wasAttributedTo [i, e, ag])
      (n : ¬ ∃ g a t c p, T .wasGeneratedBy [g, e, a, t] ∧ T .wasAssociatedWith [c, a, ag, p]) :
      L1 (13, [e, ag])
  | i14 {i x y a : Term} (h : T .actedOnBehalfOf [i, x, y, a])
      (n : ¬ ((∃ c p, T .wasAssociatedWith [c, a, x, p]) ∧ ∃ c p, T .wasAssociatedWith [c, a, y, p])) :
      L1 (14, [x, y, a])

inductive L2 : Nat × List Term → Prop
  | i9 {i a e b t : Term} (h : T .wasStartedBy [i, a, e, b, t] ∨ T .wasEndedBy [i, a, e, b, t])
      (n : ¬ ∃ g t, T .wasGeneratedBy [g, e, b, t]) : L2 (9, [e, b])

/-- Activities that can be the informant. -/
def A1 (a : Term) : Prop :=
  (∃ g e t, T .wasGeneratedBy [g, e, a, t]) ∨ ∃ i b, T .wasInformedBy [i, b, a]
/-- Activities that can be informed. -/
def A2 (a : Term) : Prop := (∃ u e t, T .used [u, a, e, t]) ∨ ∃ i b, T .wasInformedBy [i, a, b]

inductive L3 : Nat × List Term → Prop
  | i5 {a2 a1 : Term} (h2 : A2 T a2) (h1 : A1 T a1)
      (n : ¬ ∃ g e t u t', T .wasGeneratedBy [g, e, a1, t] ∧ T .used [u, a2, e, t']) :
      L3 (5, [a2, a1])
  | i6 {a2 a1 : Term} (h2 : A2 T a2) (h1 : A1 T a1) (n : ¬ ∃ i, T .wasInformedBy [i, a2, a1]) :
      L3 (6, [a2, a1])

/-- The relations that inferences 12 and 15 to 21 conclude. -/
def fullRels : List Rel := [.alternateOf, .wasInfluencedBy, .specializationOf, .entity]

inductive L4 : Rel × List Term × Option Attr → Prop
  | stmt {r : Rel} {l : List Term} (hr : r ∈ fullRels) (hl : l.length = r.arity)
      (h : ∀ x ∈ l, ∃ r' l', T r' l' ∧ x ∈ l') (n : ¬ T r l) : L4 (r, l, none)
  | attr {r : Rel} {l : List Term} {w : Attr} (hr : r ∈ fullRels) (hl : l.length = r.arity)
      (h : ∀ x ∈ l, ∃ r' l', T r' l' ∧ x ∈ l') (hw : ∃ r' l', W r' l' w) (n : ¬ W r l w) :
      L4 (r, l, some w)
end

/-- The numbers are finite. -/
theorem exists_cov (J : Inst) : (∃ n, Cov (L1 (modelOf J).stmt) n) ∧ (∃ n, Cov (L2 (modelOf J).stmt) n) ∧
    (∃ n, Cov (L3 (modelOf J).stmt) n) ∧ ∃ n, Cov (L4 (modelOf J).stmt (modelOf J).attr) n := by
  let ts := J.flatMap (·.args)
  have ht : ∀ {r l x}, (modelOf J).stmt r l → x ∈ l → x ∈ ts := by
    rintro r l x ⟨s, hs, -, rfl⟩ hx; exact List.mem_flatMap.2 ⟨s, hs, hx⟩
  have fin : ∀ P : Nat × List Term → Prop, (∀ k l, P (k, l) → k < 15 ∧ l.length ≤ 5 ∧
      ∀ x ∈ l, x ∈ ts) → ∃ n, Cov P n := by
    intro P h
    refine ⟨_, (List.range 15).flatMap fun k => (listsOver ts 5).map fun l => (k, l), Nat.le_refl _, ?_⟩
    rintro ⟨k, l⟩ hp
    obtain ⟨h1, h2, h3⟩ := h k l hp
    exact List.mem_flatMap.2 ⟨k, List.mem_range.2 h1, List.mem_map.2 ⟨l, mem_listsOver h2 h3, rfl⟩⟩
  refine ⟨fin _ ?_, fin _ ?_, fin _ ?_, ?_⟩
  · intro k l h
    cases h with
    | i7 h =>
      refine ⟨by omega, by simp, ?_⟩
      rcases h with h | ⟨x, h⟩ <;> simp [ht h]
    | i8 h => exact ⟨by omega, by simp, by simp [ht h]⟩
    | i11 _ _ _ h => exact ⟨by omega, by simp, by simp [ht h]⟩
    | i13 h => exact ⟨by omega, by simp, by simp [ht h]⟩
    | i14 h => exact ⟨by omega, by simp, by simp [ht h]⟩
  · intro k l h
    cases h with
    | i9 h => exact ⟨by omega, by simp, by rcases h with h | h <;> simp [ht h]⟩
  · have h1 : ∀ {a}, A1 (modelOf J).stmt a → a ∈ ts := by
      rintro a (⟨_, _, _, h⟩ | ⟨_, _, h⟩) <;> exact ht h (by simp)
    have h2 : ∀ {a}, A2 (modelOf J).stmt a → a ∈ ts := by
      rintro a (⟨_, _, _, h⟩ | ⟨_, _, h⟩) <;> exact ht h (by simp)
    intro k l h
    cases h with
    | i5 a b => exact ⟨by omega, by simp, by simp [h1 b, h2 a]⟩
    | i6 a b => exact ⟨by omega, by simp, by simp [h1 b, h2 a]⟩
  · let ws := J.flatMap (·.attrs)
    refine ⟨_, fullRels.flatMap fun r => (listsOver ts 6).flatMap fun l =>
      (none :: ws.map some).map fun o => (r, l, o), Nat.le_refl _, ?_⟩
    have ha : ∀ r : Rel, r.arity ≤ 6 := by intro r; cases r <;> decide
    rintro ⟨r, l, o⟩ h
    cases h with
    | stmt hr hl h =>
      refine List.mem_flatMap.2 ⟨r, hr, List.mem_flatMap.2 ⟨l, mem_listsOver (by rw [hl]; exact ha r) ?_,
        by simp⟩⟩
      intro x hx; obtain ⟨_, _, h1, h2⟩ := h x hx; exact ht h1 h2
    | attr hr hl h hw =>
      refine List.mem_flatMap.2 ⟨r, hr, List.mem_flatMap.2 ⟨l, mem_listsOver (by rw [hl]; exact ha r) ?_,
        ?_⟩⟩
      · intro x hx; obtain ⟨_, _, h1, h2⟩ := h x hx; exact ht h1 h2
      · obtain ⟨_, _, s, hs, -, -, hw⟩ := hw
        exact List.mem_map.2 ⟨_, List.mem_cons_of_mem _ (List.mem_map.2
          ⟨_, List.mem_flatMap.2 ⟨s, hs, hw⟩, rfl⟩), rfl⟩

/-! ## Steps that merge -/

/-- `J'` is the image of `J`: the same statements and attributes, under `f`. -/
structure Image (f : Term → Term) (J J' : Inst) : Prop where
  ph : f .ph = .ph
  stmt : ∀ {r l}, (modelOf J).stmt r l → (modelOf J').stmt r (l.map f)
  attr : ∀ {r l w}, (modelOf J).attr r l w → (modelOf J').attr r (l.map f) w
  back : ∀ {r l}, (modelOf J').stmt r l → ∃ l', (modelOf J).stmt r l' ∧ l = l'.map f
  attrs : ∀ {r l w}, (modelOf J').attr r l w → ∃ r l, (modelOf J).attr r l w

section
variable {f : Term → Term} {J J' : Inst}

theorem cons_eq_map' {α β : Type} {f : α → β} {x : β} {l : List β} {m : List α} :
    x :: l = m.map f ↔ ∃ y ys, m = y :: ys ∧ x = f y ∧ l = ys.map f := by
  cases m with
  | nil => simp
  | cons a m => simp only [List.map_cons, List.cons.injEq]; exact
      ⟨fun h => ⟨_, _, ⟨rfl, rfl⟩, h⟩, fun ⟨_, _, ⟨h1, h2⟩, h⟩ => h1 ▸ h2 ▸ h⟩
theorem nil_eq_map' {α β : Type} {f : α → β} {m : List α} : [] = m.map f ↔ m = [] := by
  cases m <;> simp

local macro "unmap" h:ident : tactic => `(tactic|
  (simp only [cons_eq_map', nil_eq_map'] at $h:ident
   repeat (obtain ⟨_, _, e1, e2, $h:ident⟩ := $h:ident; cases e1; cases e2)
   cases $h:ident))

theorem Image.l1 (h : Image f J J') {n : Nat} (hc : Cov (L1 (modelOf J).stmt) n) :
    Cov (L1 (modelOf J').stmt) n := by
  refine hc.image (fun x => (x.1, x.2.map f)) ?_
  rintro ⟨k, l⟩ hl
  cases hl with
  | @i7 e ho n =>
    have : ∃ e', e = f e' ∧ ((modelOf J).stmt .entity [e'] ∨ ∃ x, (modelOf J).stmt .specializationOf [e', x]) := by
      rcases ho with ho | ⟨x, ho⟩
      · obtain ⟨l', h1, e⟩ := h.back ho
        unmap e; exact ⟨_, rfl, .inl h1⟩
      · obtain ⟨l', h1, e⟩ := h.back ho
        unmap e; exact ⟨_, rfl, .inr ⟨_, h1⟩⟩
    obtain ⟨e', rfl, h1⟩ := this
    refine ⟨(7, [e']), .i7 h1 fun ⟨⟨_, _, _, c1⟩, _, _, _, c2⟩ => n ⟨⟨_, _, _, h.stmt c1⟩, _, _, _, h.stmt c2⟩, rfl⟩
  | i8 ho n =>
    obtain ⟨l', h1, e⟩ := h.back ho
    unmap e
    exact ⟨(8, _), .i8 h1 fun ⟨⟨_, _, _, c1⟩, _, _, _, c2⟩ => n ⟨⟨_, _, _, h.stmt c1⟩, _, _, _, h.stmt c2⟩, rfl⟩
  | i11 ha hg hu ho n =>
    obtain ⟨l', h1, e⟩ := h.back ho
    unmap e
    have np : ∀ {t}, f t ≠ .ph → t ≠ .ph := fun h' e => h' (by rw [e, h.ph])
    exact ⟨(11, _), .i11 (np ha) (np hg) (np hu) h1 fun ⟨⟨_, c1⟩, _, c2⟩ => n ⟨⟨_, h.stmt c1⟩, _, h.stmt c2⟩, rfl⟩
  | i13 ho n =>
    obtain ⟨l', h1, e⟩ := h.back ho
    unmap e
    exact ⟨(13, _), .i13 h1 fun ⟨_, _, _, _, _, c1, c2⟩ => n ⟨_, _, _, _, _, h.stmt c1, h.stmt c2⟩, rfl⟩
  | i14 ho n =>
    obtain ⟨l', h1, e⟩ := h.back ho
    unmap e
    exact ⟨(14, _), .i14 h1 fun ⟨⟨_, _, c1⟩, _, _, c2⟩ => n ⟨⟨_, _, h.stmt c1⟩, _, _, h.stmt c2⟩, rfl⟩

theorem Image.l2 (h : Image f J J') {n : Nat} (hc : Cov (L2 (modelOf J).stmt) n) :
    Cov (L2 (modelOf J').stmt) n := by
  refine hc.image (fun x => (x.1, x.2.map f)) ?_
  rintro ⟨k, l⟩ hl
  cases hl with
  | i9 ho n =>
    rcases ho with ho | ho
    · obtain ⟨l', h1, e⟩ := h.back ho
      unmap e
      exact ⟨(9, _), .i9 (.inl h1) fun ⟨_, _, c1⟩ => n ⟨_, _, h.stmt c1⟩, rfl⟩
    · obtain ⟨l', h1, e⟩ := h.back ho
      unmap e
      exact ⟨(9, _), .i9 (.inr h1) fun ⟨_, _, c1⟩ => n ⟨_, _, h.stmt c1⟩, rfl⟩

theorem Image.a1 (h : Image f J J') {a : Term} (ha : A1 (modelOf J').stmt a) :
    ∃ a', a = f a' ∧ A1 (modelOf J).stmt a' := by
  rcases ha with ⟨_, _, _, ho⟩ | ⟨_, _, ho⟩
  · obtain ⟨l', h1, e⟩ := h.back ho
    unmap e; exact ⟨_, rfl, .inl ⟨_, _, _, h1⟩⟩
  · obtain ⟨l', h1, e⟩ := h.back ho
    unmap e; exact ⟨_, rfl, .inr ⟨_, _, h1⟩⟩

theorem Image.a2 (h : Image f J J') {a : Term} (ha : A2 (modelOf J').stmt a) :
    ∃ a', a = f a' ∧ A2 (modelOf J).stmt a' := by
  rcases ha with ⟨_, _, _, ho⟩ | ⟨_, _, ho⟩
  · obtain ⟨l', h1, e⟩ := h.back ho
    unmap e; exact ⟨_, rfl, .inl ⟨_, _, _, h1⟩⟩
  · obtain ⟨l', h1, e⟩ := h.back ho
    unmap e; exact ⟨_, rfl, .inr ⟨_, _, h1⟩⟩

theorem Image.l3 (h : Image f J J') {n : Nat} (hc : Cov (L3 (modelOf J).stmt) n) :
    Cov (L3 (modelOf J').stmt) n := by
  refine hc.image (fun x => (x.1, x.2.map f)) ?_
  rintro ⟨k, l⟩ hl
  cases hl with
  | i5 h2 h1 n =>
    obtain ⟨_, rfl, a2⟩ := h.a2 h2
    obtain ⟨_, rfl, a1⟩ := h.a1 h1
    exact ⟨(5, _), .i5 a2 a1 fun ⟨_, _, _, _, _, c1, c2⟩ => n ⟨_, _, _, _, _, h.stmt c1, h.stmt c2⟩, rfl⟩
  | i6 h2 h1 n =>
    obtain ⟨_, rfl, a2⟩ := h.a2 h2
    obtain ⟨_, rfl, a1⟩ := h.a1 h1
    exact ⟨(6, _), .i6 a2 a1 fun ⟨_, c1⟩ => n ⟨_, h.stmt c1⟩, rfl⟩

theorem Image.lift (h : Image f J J') : ∀ {l : List Term},
    (∀ x ∈ l, ∃ r' l', (modelOf J').stmt r' l' ∧ x ∈ l') →
    ∃ m : List Term, l = m.map f ∧ ∀ x ∈ m, ∃ r' l', (modelOf J).stmt r' l' ∧ x ∈ l'
  | [], _ => ⟨[], rfl, by simp⟩
  | x :: l, hl => by
    obtain ⟨m, rfl, hm⟩ := h.lift (l := l) fun y hy => hl y (by simp [hy])
    obtain ⟨r, l', h1, h2⟩ := hl x (by simp)
    obtain ⟨l'', h3, rfl⟩ := h.back h1
    obtain ⟨y, hy, rfl⟩ := List.mem_map.1 h2
    refine ⟨y :: m, rfl, ?_⟩
    intro z hz
    rcases List.mem_cons.1 hz with rfl | hz
    · exact ⟨_, _, h3, hy⟩
    · exact hm z hz

theorem Image.l4 (h : Image f J J') {n : Nat} (hc : Cov (L4 (modelOf J).stmt (modelOf J).attr) n) :
    Cov (L4 (modelOf J').stmt (modelOf J').attr) n := by
  refine hc.image (fun x => (x.1, x.2.1.map f, x.2.2)) ?_
  rintro ⟨r, l, o⟩ hl
  cases hl with
  | stmt hr hl hx n =>
    obtain ⟨m, rfl, hm⟩ := h.lift hx
    exact ⟨(r, m, none), .stmt hr (by simpa using hl) hm fun c => n (h.stmt c), rfl⟩
  | attr hr hl hx hw n =>
    obtain ⟨m, rfl, hm⟩ := h.lift hx
    obtain ⟨_, _, hw⟩ := hw
    exact ⟨(r, m, some _), .attr hr (by simpa using hl) hm (h.attrs hw) fun c => n (h.attr c), rfl⟩
end

theorem image_inst (S : Subst) (J : Inst) : Image S.app J (S.inst J) where
  ph := rfl
  stmt := by rintro r l ⟨s, hs, rfl, rfl⟩; exact ⟨_, List.mem_map.2 ⟨s, hs, rfl⟩, rfl, rfl⟩
  attr := by rintro r l w ⟨s, hs, rfl, rfl, hw⟩; exact ⟨_, List.mem_map.2 ⟨s, hs, rfl⟩, rfl, rfl, hw⟩
  back := by
    rintro r l ⟨s, hs, rfl, rfl⟩
    obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
    exact ⟨_, ⟨u, hu, rfl, rfl⟩, rfl⟩
  attrs := by
    rintro r l w ⟨s, hs, rfl, rfl, hw⟩
    obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
    exact ⟨_, _, u, hu, rfl, rfl, hw⟩

theorem image_merge {J J' : Inst} {r : Rel} {as bs : List Term} {A B : List Attr}
    (occ : J.Perm (⟨r, as, A⟩ :: ⟨r, bs, B⟩ :: J')) {S : Subst} (hab : as.map S.app = bs.map S.app) :
    Image S.app J (S.stmt ⟨r, as, A ++ B⟩ :: S.inst J') where
  ph := rfl
  stmt := by
    rintro r l ⟨s, hs, rfl, rfl⟩
    rcases List.mem_cons.1 (occ.mem_iff.1 hs) with rfl | hs
    · exact ⟨_, List.mem_cons_self, rfl, rfl⟩
    rcases List.mem_cons.1 hs with rfl | hs
    · exact ⟨_, List.mem_cons_self, rfl, hab⟩
    · exact ⟨_, List.mem_cons_of_mem _ (List.mem_map.2 ⟨s, hs, rfl⟩), rfl, rfl⟩
  attr := by
    rintro r l w ⟨s, hs, rfl, rfl, hw⟩
    rcases List.mem_cons.1 (occ.mem_iff.1 hs) with rfl | hs
    · exact ⟨_, List.mem_cons_self, rfl, rfl, List.mem_append_left _ hw⟩
    rcases List.mem_cons.1 hs with rfl | hs
    · exact ⟨_, List.mem_cons_self, rfl, hab, List.mem_append_right _ hw⟩
    · exact ⟨_, List.mem_cons_of_mem _ (List.mem_map.2 ⟨s, hs, rfl⟩), rfl, rfl, hw⟩
  back := by
    rintro r l ⟨s, hs, rfl, rfl⟩
    rcases List.mem_cons.1 hs with rfl | hs
    · exact ⟨_, ⟨_, occ.mem_iff.2 List.mem_cons_self, rfl, rfl⟩, rfl⟩
    · obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
      exact ⟨_, ⟨u, occ.mem_iff.2 (by simp [hu]), rfl, rfl⟩, rfl⟩
  attrs := by
    rintro r l w ⟨s, hs, rfl, rfl, hw⟩
    rcases List.mem_cons.1 hs with rfl | hs
    · rcases List.mem_append.1 hw with hw | hw
      · exact ⟨_, _, _, occ.mem_iff.2 List.mem_cons_self, rfl, rfl, hw⟩
      · exact ⟨_, _, _, occ.mem_iff.2 (List.mem_cons_of_mem _ List.mem_cons_self), rfl, rfl, hw⟩
    · obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
      exact ⟨_, _, u, occ.mem_iff.2 (by simp [hu]), rfl, rfl, hw⟩

end Prov
