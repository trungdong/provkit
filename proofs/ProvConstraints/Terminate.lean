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

/-! ## Steps that infer -/

/-- One of the first four numbers decreases, and those before it do not increase. -/
def Progress (J J' : Inst) : Prop :=
  (∀ x, L1 (modelOf J').stmt x → L1 (modelOf J).stmt x) ∧
  ((∃ y, L1 (modelOf J).stmt y ∧ ¬ L1 (modelOf J').stmt y) ∨
  (∀ x, L2 (modelOf J').stmt x → L2 (modelOf J).stmt x) ∧
  ((∃ y, L2 (modelOf J).stmt y ∧ ¬ L2 (modelOf J').stmt y) ∨
  (∀ x, L3 (modelOf J').stmt x → L3 (modelOf J).stmt x) ∧
  ((∃ y, L3 (modelOf J).stmt y ∧ ¬ L3 (modelOf J').stmt y) ∨
  (∀ x, L4 (modelOf J').stmt (modelOf J').attr x → L4 (modelOf J).stmt (modelOf J).attr x) ∧
  (∃ y, L4 (modelOf J).stmt (modelOf J).attr y ∧ ¬ L4 (modelOf J').stmt (modelOf J').attr y))))

section
variable {T T' New : Rel → List Term → Prop} (hsub : ∀ {r l}, T r l → T' r l)
  (hnew : ∀ {r l}, T' r l → T r l ∨ New r l)
include hsub hnew

theorem l1_grow (h0 : ∀ {r l}, New r l → r ≠ .activity ∧ r ≠ .wasDerivedFrom ∧ r ≠ .wasAttributedTo ∧
      r ≠ .actedOnBehalfOf)
    (he : ∀ {e}, New .entity [e] → ∃ x, T .specializationOf [e, x])
    (hs : ∀ {e x}, New .specializationOf [e, x] → ∃ x, T .specializationOf [e, x]) :
    ∀ x, L1 T' x → L1 T x := by
  intro x hx
  cases hx with
  | i7 h n =>
    refine .i7 ?_ fun ⟨⟨_, _, _, c1⟩, _, _, _, c2⟩ => n ⟨⟨_, _, _, hsub c1⟩, _, _, _, hsub c2⟩
    rcases h with h | ⟨x, h⟩
    · exact (hnew h).imp id he
    · exact .inr ((hnew h).elim (fun h => ⟨_, h⟩) hs)
  | i8 h n =>
    exact .i8 ((hnew h).resolve_right fun h => (h0 h).1 rfl)
      fun ⟨⟨_, _, _, c1⟩, _, _, _, c2⟩ => n ⟨⟨_, _, _, hsub c1⟩, _, _, _, hsub c2⟩
  | i11 ha hg hu h n =>
    exact .i11 ha hg hu ((hnew h).resolve_right fun h => (h0 h).2.1 rfl)
      fun ⟨⟨_, c1⟩, _, c2⟩ => n ⟨⟨_, hsub c1⟩, _, hsub c2⟩
  | i13 h n =>
    exact .i13 ((hnew h).resolve_right fun h => (h0 h).2.2.1 rfl)
      fun ⟨_, _, _, _, _, c1, c2⟩ => n ⟨_, _, _, _, _, hsub c1, hsub c2⟩
  | i14 h n =>
    exact .i14 ((hnew h).resolve_right fun h => (h0 h).2.2.2 rfl)
      fun ⟨⟨_, _, c1⟩, _, _, c2⟩ => n ⟨⟨_, _, hsub c1⟩, _, _, hsub c2⟩

theorem l2_grow (h0 : ∀ {r l}, New r l → r ≠ .wasStartedBy ∧ r ≠ .wasEndedBy) :
    ∀ x, L2 T' x → L2 T x := by
  intro x hx
  cases hx with
  | @i9 i a e b t h n =>
    refine .i9 (i := i) (a := a) (t := t) ?_ fun ⟨_, _, c1⟩ => n ⟨_, _, hsub c1⟩
    rcases h with h | h
    · exact .inl ((hnew h).resolve_right fun h => (h0 h).1 rfl)
    · exact .inr ((hnew h).resolve_right fun h => (h0 h).2 rfl)

theorem l3_grow (h1 : ∀ {g e a t}, New .wasGeneratedBy [g, e, a, t] → A1 T a)
    (h2 : ∀ {u a e t}, New .used [u, a, e, t] → A2 T a)
    (h3 : ∀ {i a2 a1}, New .wasInformedBy [i, a2, a1] → A2 T a2 ∧ A1 T a1) :
    ∀ x, L3 T' x → L3 T x := by
  have k1 : ∀ {a}, A1 T' a → A1 T a := by
    rintro a (⟨_, _, _, h⟩ | ⟨_, _, h⟩)
    · exact (hnew h).elim (fun h => .inl ⟨_, _, _, h⟩) h1
    · exact (hnew h).elim (fun h => .inr ⟨_, _, h⟩) fun h => (h3 h).2
  have k2 : ∀ {a}, A2 T' a → A2 T a := by
    rintro a (⟨_, _, _, h⟩ | ⟨_, _, h⟩)
    · exact (hnew h).elim (fun h => .inl ⟨_, _, _, h⟩) h2
    · exact (hnew h).elim (fun h => .inr ⟨_, _, h⟩) fun h => (h3 h).1
  intro x hx
  cases hx with
  | i5 a b n =>
    exact .i5 (k2 a) (k1 b) fun ⟨_, _, _, _, _, c1, c2⟩ => n ⟨_, _, _, _, _, hsub c1, hsub c2⟩
  | i6 a b n => exact .i6 (k2 a) (k1 b) fun ⟨_, c1⟩ => n ⟨_, hsub c1⟩
end

section
variable {J : Inst} {θ θ' : String → Term} {A : List Attr}

/-- The statements that a rule adds. -/
def NewStmt (r : Inference) (θ' : String → Term) (k : Rel) (l : List Term) : Prop :=
  ∃ c ∈ r.concl, c.rel = k ∧ c.args.map (PTerm.inst θ') = l

theorem infer_sub (r : Inference) {k : Rel} {l : List Term} (h : (modelOf J).stmt k l) :
    (modelOf (J ++ r.concl.map fun c => c.toStmt θ' A)).stmt k l := by
  obtain ⟨s, hs, h⟩ := h; exact ⟨s, List.mem_append_left _ hs, h⟩

theorem infer_new (r : Inference) {k : Rel} {l : List Term}
    (h : (modelOf (J ++ r.concl.map fun c => c.toStmt θ' A)).stmt k l) :
    (modelOf J).stmt k l ∨ NewStmt r θ' k l := by
  obtain ⟨s, hs, h1, h2⟩ := h
  rcases List.mem_append.1 hs with hs | hs
  · exact .inl ⟨s, hs, h1, h2⟩
  · obtain ⟨c, hc, rfl⟩ := List.mem_map.1 hs
    exact .inr ⟨c, hc, h1, h2⟩

theorem infer_add (r : Inference) {c : Pat} (hc : c ∈ r.concl) :
    (modelOf (J ++ r.concl.map fun c => c.toStmt θ' A)).stmt c.rel (c.args.map (PTerm.inst θ')) :=
  ⟨_, List.mem_append_right _ (List.mem_map.2 ⟨c, hc, rfl⟩), rfl, rfl⟩

theorem fires_stmt {nonPh hyps} (h : Fires J nonPh hyps θ A) {p : Pat} (hp : p ∈ hyps) :
    (modelOf J).stmt p.rel (p.args.map (PTerm.inst θ)) := by
  obtain ⟨s, hs, h1, h2, -⟩ := h.2 p hp; exact ⟨s, hs, h1, h2⟩

/-- Rules without attributes: the conclusion holds when its statements are there. -/
theorem holds_of_stmts {r : Inference} (hr : ∀ c ∈ r.concl, c.attrs = .none)
    (η : String → Term) (h1 : ∀ x ∈ patVars r.hyps, η x = θ x)
    (h2 : ∀ c ∈ r.concl, (modelOf J).stmt c.rel (c.args.map (PTerm.inst η))) :
    r.ConclusionHolds J θ A := by
  refine ⟨η, h1, fun c hc => ?_⟩
  obtain ⟨s, hs, e1, e2⟩ := h2 c hc
  exact ⟨s, hs, e1, e2, fun h => by rw [hr c hc] at h; cases h⟩

/-- The rules of the first number. -/
def rules1 : List Inference :=
  [Spec.inference7, Spec.inference8, Spec.inference11, Spec.inference13, Spec.inference14]
/-- The rules of the second number. -/
def rules2 : List Inference := [Spec.inference9, Spec.inference10]
/-- The rules of the third number. -/
def rules3 : List Inference := [Spec.inference5, Spec.inference6]
/-- The rules without new variables. -/
def rules4 : List Inference := [Spec.inference12] ++ Spec.inference15 ++ [Spec.inference16,
  Spec.inference17, Spec.inference18, Spec.inference19, Spec.inference20, Spec.inference21]

theorem rules_split {r : Inference} (hr : r ∈ Spec.inferences) :
    r ∈ rules1 ∨ r ∈ rules2 ∨ r ∈ rules3 ∨ r ∈ rules4 := by
  simp only [Spec.inferences, List.mem_append, List.mem_cons, List.not_mem_nil, or_false] at hr
  simp only [rules1, rules2, rules3, rules4, List.mem_append, List.mem_cons, List.not_mem_nil,
    or_false]
  rcases hr with ((h | h | h | h | h | h | h | h | h | h) | h) | h
  all_goals simp only [h, true_or, or_true]

theorem new_rels {rs : List Inference} {ks : List Rel}
    (h : ∀ r ∈ rs, ∀ c ∈ r.concl, c.rel ∈ ks) {r : Inference} (hr : r ∈ rs) {k : Rel} {l : List Term}
    (hn : NewStmt r θ' k l) : k ∈ ks := by
  obtain ⟨c, hc, rfl, -⟩ := hn; exact h r hr c hc

theorem progress1 {r : Inference} (hr : r ∈ rules1) (fires : Fires J r.nonPh r.hyps θ A)
    (new : ¬ r.ConclusionHolds J θ A) (hθ : ∀ x ∈ patVars r.hyps, θ' x = θ x) :
    Progress J (J ++ r.concl.map fun c => c.toStmt θ' A) := by
  have hk : ∀ {k l}, NewStmt r θ' k l → k ∈ [Rel.wasGeneratedBy, .wasInvalidatedBy, .wasStartedBy,
      .wasEndedBy, .used, .wasAssociatedWith] := new_rels (rs := rules1) (by decide) hr
  refine ⟨l1_grow (infer_sub r) (infer_new r) ?_ ?_ ?_, .inl ?_⟩
  · intro k l h; have := hk h; revert this; cases k <;> decide
  · intro e h; exact absurd (hk h) (by decide)
  · intro e x h; exact absurd (hk h) (by decide)
  have add := fun {c} (hc : c ∈ r.concl) => infer_add (J := J) (θ' := θ') (A := A) r hc
  simp only [rules1, List.mem_cons, List.not_mem_nil, or_false] at hr
  rcases hr with rfl | rfl | rfl | rfl | rfl
  · have h1 : (modelOf J).stmt .entity [θ "e"] := fires_stmt fires (.head _)
    have e1 := hθ "e" (by decide)
    refine ⟨(7, [θ "e"]), .i7 (.inl h1) ?_, ?_⟩
    · rintro ⟨⟨g, a, t, c1⟩, i, a', t', c2⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_gen" then g else if x = "_a1" then a
        else if x = "_t1" then t else if x = "_inv" then i else if x = "_a2" then a' else
        if x = "_t2" then t' else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["e"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        subst this; rfl
      · intro c hc
        simp only [Spec.inference7, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · exact c1
        · exact c2
    · intro hc
      cases hc with
      | i7 _ n =>
        have a1 := add (.head _)
        have a2 := add (.tail _ (.head _))
        rw [← e1] at n
        exact n ⟨⟨_, _, _, a1⟩, _, _, _, a2⟩
  · have h1 : (modelOf J).stmt .activity [θ "a", θ "t1", θ "t2"] := fires_stmt fires (.head _)
    have e1 := hθ "a" (by decide)
    have e2 := hθ "t1" (by decide)
    have e3 := hθ "t2" (by decide)
    refine ⟨(8, [θ "a", θ "t1", θ "t2"]), .i8 h1 ?_, ?_⟩
    · rintro ⟨⟨s, e, b, c1⟩, s', e', b', c2⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_start" then s else if x = "_e1" then e else if x = "_a1" then b else if x = "_end" then s' else if x = "_e2" then e' else if x = "_a2" then b' else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["a", "t1", "t2"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference8, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · exact c1
        · exact c2
    · intro hc
      cases hc with
      | i8 _ n =>
        have a1 := add (.head _)
        have a2 := add (.tail _ (.head _))
        rw [← e1, ← e2, ← e3] at n
        exact n ⟨⟨_, _, _, a1⟩, _, _, _, a2⟩
  · have h1 : (modelOf J).stmt .wasDerivedFrom [θ "_id", θ "e2", θ "e1", θ "a", θ "gen2", θ "use1"] :=
      fires_stmt fires (.head _)
    have e1 := hθ "e2" (by decide)
    have e2 := hθ "e1" (by decide)
    have e3 := hθ "a" (by decide)
    have e4 := hθ "gen2" (by decide)
    have e5 := hθ "use1" (by decide)
    refine ⟨(11, [θ "e2", θ "e1", θ "a", θ "gen2", θ "use1"]), .i11 (fires.1 "a" (by decide)) (fires.1 "gen2" (by decide))
      (fires.1 "use1" (by decide)) h1 ?_, ?_⟩
    · rintro ⟨⟨t, c1⟩, t', c2⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_t1" then t else if x = "_t2" then t' else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_id", "e2", "e1", "a", "gen2", "use1"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference11, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · exact c1
        · exact c2
    · intro hc
      cases hc with
      | i11 _ _ _ _ n =>
        have a1 := add (.head _)
        have a2 := add (.tail _ (.head _))
        rw [← e1, ← e2, ← e3, ← e4, ← e5] at n
        exact n ⟨⟨_, a1⟩, _, a2⟩
  · have h1 : (modelOf J).stmt .wasAttributedTo [θ "_att", θ "e", θ "ag"] := fires_stmt fires (.head _)
    have e1 := hθ "e" (by decide)
    have e2 := hθ "ag" (by decide)
    refine ⟨(13, [θ "e", θ "ag"]), .i13 h1 ?_, ?_⟩
    · rintro ⟨g, a, t, s, p, c1, c2⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_gen" then g else if x = "a" then a else if x = "_t" then t else if x = "_assoc" then s else if x = "_pl" then p else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_att", "e", "ag"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference13, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · exact c1
        · exact c2
    · intro hc
      cases hc with
      | i13 _ n =>
        have a1 := add (.head _)
        have a2 := add (.tail _ (.head _))
        rw [← e1, ← e2] at n
        exact n ⟨_, _, _, _, _, a1, a2⟩
  · have h1 : (modelOf J).stmt .actedOnBehalfOf [θ "_id", θ "ag1", θ "ag2", θ "a"] :=
      fires_stmt fires (.head _)
    have e1 := hθ "ag1" (by decide)
    have e2 := hθ "ag2" (by decide)
    have e3 := hθ "a" (by decide)
    refine ⟨(14, [θ "ag1", θ "ag2", θ "a"]), .i14 h1 ?_, ?_⟩
    · rintro ⟨⟨s, p, c1⟩, s', p', c2⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_id1" then s else if x = "_pl1" then p else if x = "_id2" then s' else if x = "_pl2" then p' else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_id", "ag1", "ag2", "a"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference14, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · exact c1
        · exact c2
    · intro hc
      cases hc with
      | i14 _ n =>
        have a1 := add (.head _)
        have a2 := add (.tail _ (.head _))
        rw [← e1, ← e2, ← e3] at n
        exact n ⟨⟨_, _, a1⟩, _, _, a2⟩

theorem progress2 {r : Inference} (hr : r ∈ rules2) (fires : Fires J r.nonPh r.hyps θ A)
    (new : ¬ r.ConclusionHolds J θ A) (hθ : ∀ x ∈ patVars r.hyps, θ' x = θ x) :
    Progress J (J ++ r.concl.map fun c => c.toStmt θ' A) := by
  have hk : ∀ {k l}, NewStmt r θ' k l → k ∈ [Rel.wasGeneratedBy] :=
    new_rels (rs := rules2) (by decide) hr
  have hk : ∀ {k l}, NewStmt r θ' k l → k = .wasGeneratedBy := fun h => by simpa using hk h
  refine ⟨l1_grow (infer_sub r) (infer_new r) ?_ ?_ ?_, .inr ⟨l2_grow (infer_sub r) (infer_new r) ?_,
    .inl ?_⟩⟩
  · intro k l h; cases hk h; decide
  · intro e h; cases hk h
  · intro e x h; cases hk h
  · intro k l h; cases hk h; decide
  have add := fun {c} (hc : c ∈ r.concl) => infer_add (J := J) (θ' := θ') (A := A) r hc
  simp only [rules2, List.mem_cons, List.not_mem_nil, or_false] at hr
  rcases hr with rfl | rfl
  · have h1 : (modelOf J).stmt .wasStartedBy [θ "_id", θ "_a", θ "e1", θ "a1", θ "_t"] :=
      fires_stmt fires (.head _)
    have e1 := hθ "e1" (by decide)
    have e2 := hθ "a1" (by decide)
    refine ⟨(9, [θ "e1", θ "a1"]), .i9 (.inl h1) ?_, ?_⟩
    · rintro ⟨g, t, c1⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_gen" then g else if x = "_t1" then t else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_id", "_a", "e1", "a1", "_t"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference9, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl
        · exact c1
    · intro hc
      cases hc with
      | i9 _ n =>
        have a1 := add (.head _)
        rw [← e1, ← e2] at n
        exact n ⟨_, _, a1⟩
  · have h1 : (modelOf J).stmt .wasEndedBy [θ "_id", θ "_a", θ "e1", θ "a1", θ "_t"] :=
      fires_stmt fires (.head _)
    have e1 := hθ "e1" (by decide)
    have e2 := hθ "a1" (by decide)
    refine ⟨(9, [θ "e1", θ "a1"]), .i9 (.inr h1) ?_, ?_⟩
    · rintro ⟨g, t, c1⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_gen" then g else if x = "_t1" then t else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_id", "_a", "e1", "a1", "_t"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference10, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl
        · exact c1
    · intro hc
      cases hc with
      | i9 _ n =>
        have a1 := add (.head _)
        rw [← e1, ← e2] at n
        exact n ⟨_, _, a1⟩

theorem progress3 {r : Inference} (hr : r ∈ rules3) (fires : Fires J r.nonPh r.hyps θ A)
    (new : ¬ r.ConclusionHolds J θ A) (hθ : ∀ x ∈ patVars r.hyps, θ' x = θ x) :
    Progress J (J ++ r.concl.map fun c => c.toStmt θ' A) := by
  have hk : ∀ {k l}, NewStmt r θ' k l → k ∈ [Rel.wasGeneratedBy, .used, .wasInformedBy] :=
    new_rels (rs := rules3) (by decide) hr
  refine ⟨l1_grow (infer_sub r) (infer_new r) ?_ ?_ ?_, .inr ⟨l2_grow (infer_sub r) (infer_new r) ?_,
    .inr ⟨?_, .inl ?_⟩⟩⟩
  · intro k l h; have := hk h; revert this; cases k <;> decide
  · intro e h; exact absurd (hk h) (by decide)
  · intro e x h; exact absurd (hk h) (by decide)
  · intro k l h; have := hk h; revert this; cases k <;> decide
  · simp only [rules3, List.mem_cons, List.not_mem_nil, or_false] at hr
    rcases hr with rfl | rfl
    · have h1 : (modelOf J).stmt .wasInformedBy [θ "_id", θ "a2", θ "a1"] := fires_stmt fires (.head _)
      refine l3_grow (infer_sub _) (infer_new _) ?_ ?_ ?_
      · rintro g e a t ⟨c, hc, h, hl⟩
        simp only [Spec.inference5, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · have hl : [θ' "_gen", θ' "e", θ' "a1", θ' "_t1"] = [g, e, a, t] := hl
          cases hl
          rw [hθ "a1" (by decide)]; exact .inr ⟨_, _, h1⟩
        · cases h
      · rintro g e a t ⟨c, hc, h, hl⟩
        simp only [Spec.inference5, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · cases h
        · have hl : [θ' "_use", θ' "a2", θ' "e", θ' "_t2"] = [g, e, a, t] := hl
          cases hl
          rw [hθ "a2" (by decide)]; exact .inr ⟨_, _, h1⟩
      · rintro i a2 a1 ⟨c, hc, h, hl⟩
        simp only [Spec.inference5, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl <;> cases h
    · have h1 : (modelOf J).stmt .wasGeneratedBy [θ "_gen", θ "e", θ "a1", θ "_t1"] :=
        fires_stmt fires (.head _)
      have h2 : (modelOf J).stmt .used [θ "_use", θ "a2", θ "e", θ "_t2"] :=
        fires_stmt fires (.tail _ (.head _))
      refine l3_grow (infer_sub _) (infer_new _) ?_ ?_ ?_
      · rintro g e a t ⟨c, hc, h, hl⟩
        simp only [Spec.inference6, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc; cases h
      · rintro g e a t ⟨c, hc, h, hl⟩
        simp only [Spec.inference6, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc; cases h
      · rintro i a2 a1 ⟨c, hc, h, hl⟩
        simp only [Spec.inference6, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc
        have hl : [θ' "_id", θ' "a2", θ' "a1"] = [i, a2, a1] := hl
        cases hl
        rw [hθ "a2" (by decide), hθ "a1" (by decide)]
        exact ⟨.inl ⟨_, _, _, h2⟩, .inl ⟨_, _, _, h1⟩⟩
  have add := fun {c} (hc : c ∈ r.concl) => infer_add (J := J) (θ' := θ') (A := A) r hc
  simp only [rules3, List.mem_cons, List.not_mem_nil, or_false] at hr
  rcases hr with rfl | rfl
  · have h1 : (modelOf J).stmt .wasInformedBy [θ "_id", θ "a2", θ "a1"] := fires_stmt fires (.head _)
    have e1 := hθ "a2" (by decide)
    have e2 := hθ "a1" (by decide)
    refine ⟨(5, [θ "a2", θ "a1"]), .i5 (.inr ⟨_, _, h1⟩) (.inr ⟨_, _, h1⟩) ?_, ?_⟩
    · rintro ⟨g, e, t, u, t', c1, c2⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_gen" then g else if x = "e" then e else if x = "_t1" then t else if x = "_use" then u else if x = "_t2" then t' else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_id", "a2", "a1"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference5, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl | rfl
        · exact c1
        · exact c2
    · intro hc
      cases hc with
      | i5 _ _ n =>
        have a1 := add (.head _)
        have a2 := add (.tail _ (.head _))
        rw [← e1, ← e2] at n
        exact n ⟨_, _, _, _, _, a1, a2⟩
  · have h1 : (modelOf J).stmt .wasGeneratedBy [θ "_gen", θ "e", θ "a1", θ "_t1"] :=
      fires_stmt fires (.head _)
    have h2 : (modelOf J).stmt .used [θ "_use", θ "a2", θ "e", θ "_t2"] :=
      fires_stmt fires (.tail _ (.head _))
    have e1 := hθ "a2" (by decide)
    have e2 := hθ "a1" (by decide)
    refine ⟨(6, [θ "a2", θ "a1"]), .i6 (.inl ⟨_, _, _, h2⟩) (.inl ⟨_, _, _, h1⟩) ?_, ?_⟩
    · rintro ⟨i, c1⟩
      refine new (holds_of_stmts (by decide) (fun x => if x = "_id" then i else θ x) ?_ ?_)
      · intro x hx
        have : x ∈ ["_gen", "e", "a1", "_t1", "_use", "a2", "e", "_t2"] := hx
        simp only [List.mem_cons, List.not_mem_nil, or_false] at this
        rcases this with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> rfl
      · intro c hc
        simp only [Spec.inference6, List.mem_cons, List.not_mem_nil, or_false] at hc
        rcases hc with rfl
        · exact c1
    · intro hc
      cases hc with
      | i6 _ _ n =>
        have a1 := add (.head _)
        rw [← e1, ← e2] at n
        exact n ⟨_, a1⟩

/-- One identifier has one statement of each relation. -/
def Keyed (J : Inst) : Prop := ∀ r ∈ Spec.keyRelations, ∀ s ∈ J, ∀ t ∈ J, s.rel = r → t.rel = r →
  s.args.head? = t.args.head? → s = t

theorem rules4_facts : ∀ r ∈ rules4, ∃ c, r.concl = [c] ∧ c.rel ∈ fullRels ∧
    c.args.length = c.rel.arity ∧ (∀ x ∈ patVars [c], x ∈ patVars r.hyps) ∧ PTerm.ph ∉ c.args ∧
    c.args ≠ [] ∧ (c.attrs = .attrs → c.rel ∈ Spec.keyRelations ∧ ∃ p ∈ r.hyps, p.attrs = .attrs) := by
  intro r hr
  simp only [rules4, Spec.inference15, List.mem_append, List.mem_cons, List.not_mem_nil,
    or_false] at hr
  rcases hr with (hr | hr) | hr
  · subst hr; exact ⟨_, rfl, by decide, by decide, by decide, by decide, by decide, by decide⟩
  all_goals repeat' (rcases hr with rfl | hr)
  all_goals first
    | exact ⟨_, rfl, by decide, by decide, by decide, by decide, by decide,
        fun _ => ⟨by decide, _, .head _, rfl⟩⟩
    | exact ⟨_, rfl, by decide, by decide, by decide, by decide, by decide, fun h => by cases h⟩
    | (subst hr; exact ⟨_, rfl, by decide, by decide, by decide, by decide, by decide,
        fun _ => ⟨by decide, _, .head _, rfl⟩⟩)

theorem progress4 (hJ : Keyed J) {r : Inference} (hr : r ∈ rules4)
    (fires : Fires J r.nonPh r.hyps θ A)
    (new : ¬ r.ConclusionHolds J θ A) (hθ : ∀ x ∈ patVars r.hyps, θ' x = θ x) :
    Progress J (J ++ r.concl.map fun c => c.toStmt θ' A) := by
  have hk : ∀ {k l}, NewStmt r θ' k l → k ∈ fullRels := by
    rintro k l ⟨c, hc, rfl, -⟩
    obtain ⟨c', h1, h2, -⟩ := rules4_facts r hr
    rw [h1, List.mem_singleton] at hc; subst hc; exact h2
  have spec : (∀ {e}, NewStmt r θ' .entity [e] → ∃ x, (modelOf J).stmt .specializationOf [e, x]) ∧
      ∀ {e x}, NewStmt r θ' .specializationOf [e, x] → ∃ x, (modelOf J).stmt .specializationOf [e, x] := by
    simp only [rules4, List.mem_append, List.mem_cons, List.not_mem_nil, or_false] at hr
    rcases hr with (rfl | hr) | rfl | rfl | rfl | rfl | rfl | rfl
    case inl.inr =>
      have : ∀ r ∈ Spec.inference15, ∀ c ∈ r.concl, c.rel = .wasInfluencedBy := by decide
      constructor
      · rintro e ⟨c, hc, h, -⟩; rw [this r hr c hc] at h; cases h
      · rintro e x ⟨c, hc, h, -⟩; rw [this r hr c hc] at h; cases h
    case inr.inr.inr.inr.inl =>
      have h1 : (modelOf J).stmt .specializationOf [θ "e1", θ "e2"] := fires_stmt fires (.head _)
      constructor
      · rintro e ⟨c, hc, h, -⟩
        simp only [Spec.inference19, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc; cases h
      · rintro e x ⟨c, hc, h, hl⟩
        simp only [Spec.inference19, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc
        have hl : [θ' "e1", θ' "e3"] = [e, x] := hl
        cases hl
        rw [hθ "e1" (by decide)]; exact ⟨_, h1⟩
    case inr.inr.inr.inr.inr.inr =>
      have h1 : (modelOf J).stmt .specializationOf [θ "e2", θ "e1"] :=
        fires_stmt fires (.tail _ (.head _))
      constructor
      · rintro e ⟨c, hc, h, hl⟩
        simp only [Spec.inference21, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc
        have hl : [θ' "e2"] = [e] := hl
        cases hl
        rw [hθ "e2" (by decide)]; exact ⟨_, h1⟩
      · rintro e x ⟨c, hc, h, -⟩
        simp only [Spec.inference21, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc; cases h
    all_goals
      constructor
      · rintro e ⟨c, hc, h, -⟩
        simp only [Spec.inference12, Spec.inference16, Spec.inference17, Spec.inference18,
          Spec.inference20, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc; cases h
      · rintro e x ⟨c, hc, h, -⟩
        simp only [Spec.inference12, Spec.inference16, Spec.inference17, Spec.inference18,
          Spec.inference20, List.mem_cons, List.not_mem_nil, or_false] at hc
        subst hc; cases h
  refine ⟨l1_grow (infer_sub r) (infer_new r) ?_ spec.1 spec.2, .inr
    ⟨l2_grow (infer_sub r) (infer_new r) ?_, .inr ⟨l3_grow (infer_sub r) (infer_new r) ?_ ?_ ?_,
      .inr ?_⟩⟩⟩
  · intro k l h; have := hk h; revert this; cases k <;> decide
  · intro k l h; have := hk h; revert this; cases k <;> decide
  · intro _ _ _ _ h; exact absurd (hk h) (by decide)
  · intro _ _ _ _ h; exact absurd (hk h) (by decide)
  · intro _ _ _ h; exact absurd (hk h) (by decide)
  obtain ⟨c, hc, h2, h3, h4, h5, h6, h7⟩ := rules4_facts r hr
  -- the new statement has no new term
  have hval : c.args.map (PTerm.inst θ') = c.args.map (PTerm.inst θ) := by
    apply List.map_congr_left
    intro p hp
    cases p with
    | ph => rfl
    | v x => exact hθ x (h4 x (mem_patVars.2 ⟨c, by simp, hp⟩))
  have hterms : ∀ x ∈ c.args.map (PTerm.inst θ), ∃ r' l', (modelOf J).stmt r' l' ∧ x ∈ l' := by
    intro x hx
    obtain ⟨p, hp, rfl⟩ := List.mem_map.1 hx
    cases p with
    | ph => exact absurd hp h5
    | v x =>
      obtain ⟨s, hs, ht⟩ := fires_has fires (h4 x (mem_patVars.2 ⟨c, by simp, hp⟩))
      exact ⟨_, _, ⟨s, hs, rfl, rfl⟩, ht⟩
  have hnew : ∀ {k l}, NewStmt r θ' k l → k = c.rel ∧ l = c.args.map (PTerm.inst θ) := by
    rintro k l ⟨c', hc', rfl, rfl⟩
    rw [hc, List.mem_singleton] at hc'; subst hc'; exact ⟨rfl, hval⟩
  have hattr : ∀ {k l w}, (modelOf (J ++ r.concl.map fun c => c.toStmt θ' A)).attr k l w →
      (modelOf J).attr k l w ∨ c.attrs = .attrs ∧ w ∈ A := by
    rintro k l w ⟨s, hs, h1, h2, hw⟩
    rcases List.mem_append.1 hs with hs | hs
    · exact .inl ⟨s, hs, h1, h2, hw⟩
    · rw [hc] at hs
      simp only [List.map_cons, List.map_nil, List.mem_singleton] at hs
      subst hs
      simp only [Pat.toStmt] at hw
      split at hw
      · exact .inr ⟨‹_›, hw⟩
      · simp at hw
  have hA : c.attrs = .attrs → ∀ w ∈ A, ∃ r' l', (modelOf J).attr r' l' w := by
    intro ha w hw
    obtain ⟨-, p, hp, hpa⟩ := h7 ha
    obtain ⟨s, hs, -, -, hm⟩ := fires.2 p hp
    rw [hpa] at hm
    simp only at hm
    exact ⟨_, _, s, hs, rfl, rfl, hm ▸ hw⟩
  constructor
  · -- nothing new is lacking
    have term : ∀ {l : List Term}, (∀ x ∈ l, ∃ r' l', (modelOf (J ++ r.concl.map fun c =>
        c.toStmt θ' A)).stmt r' l' ∧ x ∈ l') → ∀ x ∈ l, ∃ r' l', (modelOf J).stmt r' l' ∧ x ∈ l' := by
      intro l h x hx
      obtain ⟨r', l', h1, h2⟩ := h x hx
      rcases infer_new r h1 with h1 | h1
      · exact ⟨_, _, h1, h2⟩
      · obtain ⟨-, rfl⟩ := hnew h1; exact hterms x h2
    intro x hx
    cases hx with
    | stmt a b h n => exact .stmt a b (term h) fun c => n (infer_sub r c)
    | attr a b h hw n =>
      refine .attr a b (term h) ?_ fun c => n ?_
      · obtain ⟨_, _, hw⟩ := hw
        rcases hattr hw with hw | ⟨ha, hw⟩
        · exact ⟨_, _, hw⟩
        · exact hA ha _ hw
      · obtain ⟨s, hs, h⟩ := c; exact ⟨s, List.mem_append_left _ hs, h⟩
  · have hlen : (c.args.map (PTerm.inst θ)).length = c.rel.arity := by simpa using h3
    have hcm : c ∈ r.concl := by rw [hc]; simp
    by_cases hs : (modelOf J).stmt c.rel (c.args.map (PTerm.inst θ))
    · -- the statement is there, so an attribute is lacking
      have : ∃ w, c.attrs = .attrs ∧ w ∈ A ∧
          ¬ (modelOf J).attr c.rel (c.args.map (PTerm.inst θ)) w := by
        apply Classical.byContradiction
        intro hno
        apply new
        obtain ⟨s, hs, e1, e2⟩ := hs
        refine ⟨θ, fun _ _ => rfl, fun c' hc' => ?_⟩
        rw [hc, List.mem_singleton] at hc'; subst hc'
        refine ⟨s, hs, e1, e2, fun ha w hw => ?_⟩
        apply Classical.byContradiction
        intro hws
        refine hno ⟨w, ha, hw, ?_⟩
        rintro ⟨u, hu, e3, e4, hwu⟩
        have := hJ _ (h7 ha).1 s hs u hu e1 e3 (by rw [e2, e4])
        subst this; exact hws hwu
      obtain ⟨w, ha, hw, hn⟩ := this
      refine ⟨(c.rel, c.args.map (PTerm.inst θ), some w), .attr h2 hlen hterms (hA ha w hw) hn, ?_⟩
      intro h
      cases h with
      | attr _ _ _ _ n =>
        refine n ⟨_, List.mem_append_right _ (List.mem_map.2 ⟨c, hcm, rfl⟩), rfl, hval, ?_⟩
        simp only [Pat.toStmt, ha, if_true]; exact hw
    · refine ⟨(c.rel, c.args.map (PTerm.inst θ), none), .stmt h2 hlen hterms hs, ?_⟩
      intro h
      cases h with
      | stmt _ _ _ n => exact n (hval ▸ infer_add r hcm)

theorem infer_progress (hJ : Keyed J) {r : Inference} (hr : r ∈ Spec.inferences)
    (fires : Fires J r.nonPh r.hyps θ A)
    (new : ¬ r.ConclusionHolds J θ A) (hθ : ∀ x ∈ patVars r.hyps, θ' x = θ x) :
    Progress J (J ++ r.concl.map fun c => c.toStmt θ' A) := by
  rcases rules_split hr with hr | hr | hr | hr
  · exact progress1 hr fires new hθ
  · exact progress2 hr fires new hθ
  · exact progress3 hr fires new hθ
  · exact progress4 hJ hr fires new hθ

end

/-! ## Variables -/

theorem unifyAll_id : ∀ {l : List (Term × Term)} {S : Subst}, unifyAll l = some S →
    (∀ p ∈ l, p.1 = p.2) → ∀ x, S.app x = x
  | [], S, h, _, x => by simp [unifyAll] at h; subst h; exact Subst.app_id x
  | (a, b) :: rest, S, h, hl, x => by
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        have hS1 : ∀ x, S1.app x = x := unify_absorb (g := id) h1 (hl (a, b) (by simp))
        rw [Subst.app_comp, hS1]
        exact unifyAll_id h2 (by
          intro p hp
          obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
          simp only [hS1]; exact hl q (by simp [hq])) x
  termination_by l => l.length

/-- A unifier of different terms removes a variable. -/
theorem unifyAll_removes' : ∀ {l : List (Term × Term)} {S : Subst}, unifyAll l = some S →
    (∃ p ∈ l, p.1 ≠ p.2) → ∃ n, (∃ p ∈ l, p.1 = .var n ∨ p.2 = .var n) ∧ ∀ x, S.app x ≠ .var n
  | [], _, _, h => by simp at h
  | (a, b) :: rest, S, h, hl => by
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        by_cases hab : a = b
        · have hS1 : ∀ x, S1.app x = x := unify_absorb (g := id) h1 hab
          have hr : (rest.map fun p => (S1.app p.1, S1.app p.2)) = rest := by simp [hS1]
          rw [hr] at h2
          obtain ⟨p, hp, hne⟩ := hl
          rcases List.mem_cons.1 hp with rfl | hp
          · exact absurd hab hne
          obtain ⟨n, ⟨q, hq, hn⟩, h3⟩ := unifyAll_removes' h2 ⟨p, hp, hne⟩
          exact ⟨n, ⟨q, by simp [hq], hn⟩, fun x => by rw [Subst.app_comp]; exact h3 _⟩
        · obtain ⟨n, hn, h3⟩ := unify_removes h1 hab
          refine ⟨n, ⟨(a, b), by simp, hn⟩, fun x => ?_⟩
          rw [Subst.app_comp]
          refine unifyAll_preserves (P := fun t => t ≠ .var n) h2 ?_ (h3 x)
          intro p hp
          obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
          exact ⟨h3 _, h3 _⟩
  termination_by l => l.length

/-- After substituting a unifier of different terms of `J`, fewer variables are needed. -/
theorem fewer_vars {J J' : Inst} {l : List (Term × Term)} {S : Subst} (h : unifyAll l = some S)
    (hne : ∃ p ∈ l, p.1 ≠ p.2) (hl : ∀ p ∈ l, J.Has p.1 ∧ J.Has p.2)
    (hJ : ∀ t, J'.Has t → ∃ u, J.Has u ∧ S.app u = t) {L : List Nat} (hL : J.VarsIn L) :
    ∃ L', L'.length < L.length ∧ J'.VarsIn L' := by
  obtain ⟨n, ⟨p, hp, hn⟩, hr⟩ := unifyAll_removes' h hne
  have hnJ : J.Has (.var n) := by
    have := hl p hp
    rcases hn with hn | hn <;> rw [hn] at this
    · exact this.1
    · exact this.2
  refine ⟨L.filter (· ≠ n), List.length_filter_lt_length_iff_exists.2 ⟨n, hL n hnJ, by simp⟩, ?_⟩
  intro m hm
  obtain ⟨u, hu, he⟩ := hJ _ hm
  have h1 : m ≠ n := fun h' => hr u (by rw [he, h'])
  have h2 : J.Has (.var m) :=
    unifyAll_preserves (P := fun t => ∀ k, t = .var k → J.Has (.var k)) h
      (fun p hp => ⟨fun k hk => hk ▸ (hl p hp).1, fun k hk => hk ▸ (hl p hp).2⟩)
      (x := u) (fun k hk => hk ▸ hu) m he
  simp [hL m h2, h1]

theorem Image.has {f : Term → Term} {J J' : Inst} (h : Image f J J') {t : Term} (ht : J'.Has t) :
    ∃ u, J.Has u ∧ f u = t := by
  obtain ⟨s, hs, ht⟩ := ht
  obtain ⟨l, ⟨u, hu, -, rfl⟩, e⟩ := h.back ⟨s, hs, rfl, rfl⟩
  rw [e] at ht
  obtain ⟨x, hx, rfl⟩ := List.mem_map.1 ht
  exact ⟨x, ⟨u, hu, hx⟩, rfl⟩

/-- The six numbers of an instance are at most these. -/
structure Bounds (J : Inst) (n1 n2 n3 n4 n5 n6 : Nat) : Prop where
  l1 : Cov (L1 (modelOf J).stmt) n1
  l2 : Cov (L2 (modelOf J).stmt) n2
  l3 : Cov (L3 (modelOf J).stmt) n3
  l4 : Cov (L4 (modelOf J).stmt (modelOf J).attr) n4
  vars : ∃ L, L.length ≤ n5 ∧ J.VarsIn L
  stmts : J.length ≤ n6

/-- A uniqueness constraint or a key applies: a failure, or a step after which the first four numbers
have not grown, and there are fewer variables, or as many variables and fewer statements. -/
theorem merge_progress {J : Inst} (h : (∃ r ∈ Spec.uniqueness, ∃ θ A, Fires J [] r.hyps θ A ∧
      θ r.left ≠ θ r.right) ∨ ∃ r ∈ Spec.keyRelations, ∃ id as bs A B I',
      J.Perm (⟨r, id :: as, A⟩ :: ⟨r, id :: bs, B⟩ :: I'))
    (hlen : ∀ s ∈ J, s.args.length = s.rel.arity) :
    Fails J ∨ ∃ J', Step J J' ∧ (∃ f, Image f J J') ∧
      ((∀ L, J.VarsIn L → ∃ L', L'.length < L.length ∧ J'.VarsIn L') ∨
        (∀ L, J.VarsIn L → J'.VarsIn L) ∧ J'.length < J.length) := by
  rcases h with ⟨r, hr, θ, A, fires, hne⟩ | ⟨r, hr, id, as, bs, A, B, I', occ⟩
  · cases hS : unify (θ r.left) (θ r.right) with
    | none => exact .inl (.unique r hr θ A fires hS)
    | some S =>
      refine .inr ⟨_, .unique r hr θ A fires hne S hS, ⟨_, image_inst S J⟩, .inl fun L hL => ?_⟩
      have hc : ∀ r ∈ Spec.uniqueness, r.left ∈ patVars r.hyps ∧ r.right ∈ patVars r.hyps := by decide
      refine fewer_vars (l := [(θ r.left, θ r.right)]) (S := S) ?_ ⟨_, .head _, hne⟩ ?_
        (fun t ht => (image_inst S J).has ht) hL
      · simp only [unifyAll, hS, List.map_nil]
        congr 1; funext x; exact Subst.app_id _
      · intro p hp
        rw [List.mem_singleton] at hp
        subst hp
        exact ⟨fires_has fires (hc r hr).1, fires_has fires (hc r hr).2⟩
  · cases hS : unifyAll ((id :: as).zip (id :: bs)) with
    | none => exact .inl (.merge r hr id as bs A B I' occ hS)
    | some S =>
      have m1 : (⟨r, id :: as, A⟩ : Stmt) ∈ J := occ.mem_iff.2 (by simp)
      have m2 : (⟨r, id :: bs, B⟩ : Stmt) ∈ J := occ.mem_iff.2 (by simp)
      have hl : (id :: as).length = (id :: bs).length := (hlen _ m1).trans (hlen _ m2).symm
      have hab : (id :: as).map S.app = (id :: bs).map S.app := by
        have hu := unifyAll_unifies hS
        apply eq_of_zip (by simpa using hl)
        intro p hp
        rw [List.zip_map] at hp
        obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
        exact hu q hq
      have im := image_merge occ hab
      refine .inr ⟨_, .merge r hr id as bs A B I' occ S hS, ⟨_, im⟩, ?_⟩
      by_cases he : ∃ p ∈ (id :: as).zip (id :: bs), p.1 ≠ p.2
      · refine .inl fun L hL => fewer_vars hS he ?_ (fun t ht => im.has ht) hL
        intro p hp
        exact ⟨⟨_, m1, (List.of_mem_zip hp).1⟩, ⟨_, m2, (List.of_mem_zip hp).2⟩⟩
      · have hid := unifyAll_id hS fun p hp => Classical.byContradiction fun h => he ⟨p, hp, h⟩
        refine .inr ⟨fun L hL n hn => ?_, ?_⟩
        · obtain ⟨u, hu, e⟩ := im.has hn
          rw [hid] at e; subst e; exact hL n hu
        · rw [occ.length_eq]; simp [Subst.inst]

/-- When neither applies, an identifier has one statement of each relation. -/
theorem keyed_of_no_merge {J : Inst} (h : ¬ ∃ r ∈ Spec.keyRelations, ∃ id as bs A B I',
      J.Perm (⟨r, id :: as, A⟩ :: ⟨r, id :: bs, B⟩ :: I'))
    (hlen : ∀ s ∈ J, s.args.length = s.rel.arity) : Keyed J := by
  rintro r hr ⟨r1, as, A⟩ hs ⟨r2, bs, B⟩ ht rs rt he
  simp only at rs rt he
  subst rs rt
  apply Classical.byContradiction
  intro hne
  obtain ⟨N', hp⟩ := exists_perm hs ht hne
  cases as with
  | nil =>
    have := hlen _ hs
    revert this; cases r2 <;> simp [Rel.arity]
  | cons i as =>
    obtain ⟨bs, rfl⟩ := head?_eq_some he.symm
    exact h ⟨_, hr, i, as, bs, A, B, N', hp⟩

theorem steps_head {I J K : Inst} (h : Step I J) (h' : Steps J K) : Steps I K := by
  induction h' with
  | refl => exact .tail (.refl _) h
  | tail _ hs ih => exact .tail ih hs

theorem step_length {J J' : Inst} (h : Step J J') (hlen : ∀ s ∈ J, s.args.length = s.rel.arity) :
    ∀ s ∈ J', s.args.length = s.rel.arity := by
  have sub : ∀ (S : Subst) (I : Inst), (∀ s ∈ I, s.args.length = s.rel.arity) →
      ∀ s ∈ S.inst I, s.args.length = s.rel.arity := by
    intro S I h s hs
    obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
    simpa [Subst.stmt] using h u hu
  cases h with
  | infer r hr θ θ' A _ _ _ =>
    have hc : ∀ r ∈ Spec.inferences, ∀ c ∈ r.concl, c.args.length = c.rel.arity := by decide
    intro s hs
    rcases List.mem_append.1 hs with hs | hs
    · exact hlen s hs
    · obtain ⟨c, h, rfl⟩ := List.mem_map.1 hs
      simpa [Pat.toStmt] using hc r hr c h
  | unique r hr θ A _ _ S _ => exact sub S J hlen
  | merge r hr id as bs A B I' occ S _ =>
    intro s hs
    rcases List.mem_cons.1 hs with rfl | hs
    · simpa [Subst.stmt] using hlen _ (occ.mem_iff.2 List.mem_cons_self)
    · exact sub S I' (fun s hs => hlen s (occ.mem_iff.2 (by simp [hs]))) s hs

theorem terminates_bounds (n1 n2 n3 n4 n5 n6 : Nat) (J : Inst) (hb : Bounds J n1 n2 n3 n4 n5 n6)
    (hlen : ∀ s ∈ J, s.args.length = s.rel.arity) : ∃ N, Steps J N ∧ (Normal N ∨ Fails N) := by
  by_cases hm : (∃ r ∈ Spec.uniqueness, ∃ θ A, Fires J [] r.hyps θ A ∧ θ r.left ≠ θ r.right) ∨
      ∃ r ∈ Spec.keyRelations, ∃ id as bs A B I',
        J.Perm (⟨r, id :: as, A⟩ :: ⟨r, id :: bs, B⟩ :: I')
  · rcases merge_progress hm hlen with hf | ⟨J', hs, ⟨f, im⟩, hp⟩
    · exact ⟨J, .refl _, .inr hf⟩
    · obtain ⟨L, hL1, hL2⟩ := hb.vars
      rcases hp with hp | ⟨hp1, hp2⟩
      · obtain ⟨L', h1, h2⟩ := hp L hL2
        have lt : L'.length < n5 := Nat.lt_of_lt_of_le h1 hL1
        obtain ⟨N, hN, h⟩ := terminates_bounds n1 n2 n3 n4 L'.length J'.length J'
          ⟨im.l1 hb.l1, im.l2 hb.l2, im.l3 hb.l3, im.l4 hb.l4, ⟨L', Nat.le_refl _, h2⟩,
            Nat.le_refl _⟩ (step_length hs hlen)
        exact ⟨N, steps_head hs hN, h⟩
      · have lt : J'.length < n6 := Nat.lt_of_lt_of_le hp2 hb.stmts
        obtain ⟨N, hN, h⟩ := terminates_bounds n1 n2 n3 n4 n5 J'.length J'
          ⟨im.l1 hb.l1, im.l2 hb.l2, im.l3 hb.l3, im.l4 hb.l4, ⟨L, hL1, hp1 L hL2⟩,
            Nat.le_refl _⟩ (step_length hs hlen)
        exact ⟨N, steps_head hs hN, h⟩
  · have hu : ∀ r ∈ Spec.uniqueness, ∀ θ A, Fires J [] r.hyps θ A → θ r.left = θ r.right := by
      intro r hr θ A hf
      exact Classical.byContradiction fun h => hm (.inl ⟨r, hr, θ, A, hf, h⟩)
    have hk := keyed_of_no_merge (fun h => hm (.inr h)) hlen
    by_cases hi : ∃ r ∈ Spec.inferences, ∃ θ A, Fires J r.nonPh r.hyps θ A ∧ ¬ r.ConclusionHolds J θ A
    · obtain ⟨r, hr, θ, A, fires, new⟩ := hi
      obtain ⟨θ', fresh⟩ := exists_fresh r J θ
      have hs : Step J _ := .infer r hr θ θ' A fires new fresh
      obtain ⟨p1, hp⟩ := infer_progress hk hr fires new fresh.1
      have hl' := step_length hs hlen
      obtain ⟨⟨m1, c1⟩, ⟨m2, c2⟩, ⟨m3, c3⟩, m4, c4⟩ :=
        exists_cov (J ++ r.concl.map fun c => c.toStmt θ' A)
      have hv : ∃ L, L.length ≤ (List.range (Inst.bound (J ++ r.concl.map fun c =>
          c.toStmt θ' A))).length ∧ Inst.VarsIn (J ++ r.concl.map fun c => c.toStmt θ' A) L :=
        ⟨_, Nat.le_refl _, varsIn_bound _⟩
      rcases hp with ⟨y, hy, hn⟩ | ⟨p2, ⟨y, hy, hn⟩ | ⟨p3, ⟨y, hy, hn⟩ | ⟨p4, y, hy, hn⟩⟩⟩
      · obtain ⟨k, lt, ck⟩ := hb.l1.strict p1 hy hn
        obtain ⟨N, hN, h⟩ := terminates_bounds k m2 m3 m4 _ _ _
          ⟨ck, c2, c3, c4, hv, Nat.le_refl _⟩ hl'
        exact ⟨N, steps_head hs hN, h⟩
      · obtain ⟨k, lt, ck⟩ := hb.l2.strict p2 hy hn
        obtain ⟨N, hN, h⟩ := terminates_bounds n1 k m3 m4 _ _ _
          ⟨hb.l1.mono p1, ck, c3, c4, hv, Nat.le_refl _⟩ hl'
        exact ⟨N, steps_head hs hN, h⟩
      · obtain ⟨k, lt, ck⟩ := hb.l3.strict p3 hy hn
        obtain ⟨N, hN, h⟩ := terminates_bounds n1 n2 k m4 _ _ _
          ⟨hb.l1.mono p1, hb.l2.mono p2, ck, c4, hv, Nat.le_refl _⟩ hl'
        exact ⟨N, steps_head hs hN, h⟩
      · obtain ⟨k, lt, ck⟩ := hb.l4.strict p4 hy hn
        obtain ⟨N, hN, h⟩ := terminates_bounds n1 n2 n3 k _ _ _
          ⟨hb.l1.mono p1, hb.l2.mono p2, hb.l3.mono p3, ck, hv, Nat.le_refl _⟩ hl'
        exact ⟨N, steps_head hs hN, h⟩
    · refine ⟨J, .refl _, .inl ⟨fun J' hs => ?_, fun hf => ?_⟩⟩
      · cases hs with
        | infer r hr θ θ' A fires new _ => exact hi ⟨r, hr, θ, A, fires, new⟩
        | unique r hr θ A fires ne => exact ne (hu r hr θ A fires)
        | merge r hr id as bs A B I' occ => exact hm (.inr ⟨r, hr, id, as, bs, A, B, I', occ⟩)
      · cases hf with
        | unique r hr θ A fires hS =>
          rw [hu r hr θ A fires] at hS
          obtain ⟨S, h⟩ := unify_some (M := modelOf J) (g := id) ⟨fun _ => rfl, rfl⟩
            (t := θ r.right) (u := θ r.right) rfl
          rw [hS] at h; cases h
        | merge r hr id as bs A B I' occ => exact hm (.inr ⟨r, hr, id, as, bs, A, B, I', occ⟩)
  termination_by (n1, n2, n3, n4, n5, n6)

/-- **Normalization terminates**: some sequence of steps from `J` ends in a normal form or in a
failure. -/
theorem terminates {J : Inst} (hlen : ∀ s ∈ J, s.args.length = s.rel.arity) :
    ∃ N, Steps J N ∧ (Normal N ∨ Fails N) := by
  obtain ⟨⟨m1, c1⟩, ⟨m2, c2⟩, ⟨m3, c3⟩, m4, c4⟩ := exists_cov J
  exact terminates_bounds m1 m2 m3 m4 _ _ J
    ⟨c1, c2, c3, c4, ⟨_, Nat.le_refl _, varsIn_bound J⟩, Nat.le_refl _⟩ hlen

end Prov
