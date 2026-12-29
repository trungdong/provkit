import ProvConstraints.Acyclic

/-!
# Layer (d): typing and impossibility

`FastPasses B` says in propositions what `failures B` computes. It holds exactly when the saturated
model passes constraints 30 to 56 (`passes_saturation`), and it holds whenever some model that the
merged statements map into passes them (`fastPasses_of_model`).
-/

namespace Prov

variable {B : Inst}

/-- Inference 21 for `prov:EmptyCollection`. -/
def Empty (B : Inst) (e : Term) : Prop :=
  ∃ e0 A, ⟨.entity, [e0], A⟩ ∈ B ∧ emptyCollection ∈ A ∧ (e = e0 ∨ SpecPlus B e e0)

/-- The checks of the fast method. -/
structure FastPasses (B : Inst) : Prop where
  ordering : ¬ (fastGraph B).StrictCycle
  derivation : ∀ {id e2 e1 a g u}, B.In .wasDerivedFrom [id, e2, e1, a, g, u] → a = .ph →
    g = .ph ∧ u = .ph
  specialization : ∀ e, ¬ SpecPlus B e e
  properties : ∀ {r s id as bs}, r ∈ Spec.constraint53 → s ∈ Spec.constraint53 → r ≠ s →
    B.In r (id :: as) → B.In s (id :: bs) → False
  objects : ∀ {r id as}, r ∈ Spec.constraint54.2 → B.In r (id :: as) → ¬ Declared B id ∧
    ∀ {p bs}, p ∈ Spec.constraint54.1 → ¬ B.In p (id :: bs)
  disjoint : ∀ t, ¬ (HasT B t .entity ∧ HasT B t .activity)
  membership : ∀ {c e}, B.In .hadMember [c, e] → ¬ Empty B c

theorem mem_empty {e : Term} : e ∈ emptyCollections B ↔ Empty B e := by
  simp only [emptyCollections, mem_closure, List.mem_filterMap, path_specEdges]
  constructor
  · rintro ⟨e0, ⟨s, hs, h⟩, hp⟩
    split at h
    · split at h
      · cases h; exact ⟨_, _, hs, ‹_›, hp⟩
      · cases h
    · cases h
  · rintro ⟨e0, A, h, ha, hp⟩
    exact ⟨e0, ⟨_, h, by simp [ha]⟩, hp⟩

theorem strictCycle_specEdges :
    hasStrictCycle ((specEdges B).map fun e => (e.1, e.2, true)) = true ↔ ∃ e, SpecPlus B e e := by
  rw [hasStrictCycle_iff]
  have hr : ∀ {x y}, (listGraph ((specEdges B).map fun e => (e.1, e.2, true))).Reach x y ↔
      y = x ∨ SpecPlus B y x := by
    intro x y
    rw [reach_iff_path, List.map_map, ← path_specEdges]
    have : (fun e : Term × Term × Bool => (e.1, e.2.1)) ∘ (fun e : Term × Term => (e.1, e.2, true)) =
      id := rfl
    rw [this, List.map_id]
  constructor
  · rintro ⟨x, y, h, h'⟩
    obtain ⟨⟨a, c⟩, hm, e⟩ := List.mem_map.1 h
    cases e
    have := mem_specEdges.1 hm
    rcases hr.1 h' with h | h
    · simp only at h; subst h; exact ⟨_, .one this⟩
    · exact ⟨_, .step this h⟩
  · rintro ⟨e, h⟩
    cases h with
    | one h => exact ⟨e, e, List.mem_map.2 ⟨_, mem_specEdges.2 h, rfl⟩, .refl _⟩
    | step h h' => exact ⟨_, e, List.mem_map.2 ⟨_, mem_specEdges.2 h, rfl⟩, hr.2 (.inr h')⟩

theorem all_not {l : List (String × Bool)} :
    (l.all fun f => !f.2) = true ↔ ∀ f ∈ l, ¬ f.2 = true := by
  simp [List.all_eq_true]

/-- `failures` computes `FastPasses`. -/
theorem failures_iff (hB : Ready B) : ((failures B).all fun f => !f.2) = true ↔ FastPasses B := by
  rw [all_not]
  simp only [failures, List.mem_cons, List.not_mem_nil, or_false, forall_eq_or_imp, forall_eq]
  rw [strictCycle_specEdges, hasStrictCycle_iff]
  have hlen : ∀ {r args}, B.In r args → args ≠ [] := by
    rintro r args ⟨A, h⟩ rfl
    have := (hB.wf _ h).length
    revert this; cases r <;> simp [Rel.arity]
  have c51 : (¬ (B.any fun
      | ⟨.wasDerivedFrom, [_, _, _, a, g, u], _⟩ => a = .ph && (g ≠ .ph || u ≠ .ph)
      | _ => false) = true) ↔ ∀ {id e2 e1 a g u}, B.In .wasDerivedFrom [id, e2, e1, a, g, u] →
      a = .ph → g = .ph ∧ u = .ph := by
    rw [List.any_eq_true]
    constructor
    · rintro h id e2 e1 a g u ⟨A, hm⟩ rfl
      apply Classical.byContradiction
      intro hn
      refine h ⟨_, hm, ?_⟩
      simp only [ne_eq, Bool.and_eq_true, decide_eq_true_eq, Bool.or_eq_true, true_and]
      by_cases hg : g = .ph
      · exact .inr fun hu => hn ⟨hg, hu⟩
      · exact .inl hg
    · rintro h ⟨s, hs, h'⟩
      split at h'
      · simp only [ne_eq, Bool.and_eq_true, decide_eq_true_eq, Bool.or_eq_true] at h'
        obtain ⟨h1, h2⟩ := h ⟨_, hs⟩ h'.1
        rcases h'.2 with h3 | h3
        · exact h3 h1
        · exact h3 h2
      · cases h'
  have c56 : (¬ (B.any fun
      | ⟨.hadMember, [c, _], _⟩ => (emptyCollections B).contains c
      | _ => false) = true) ↔ ∀ {c e}, B.In .hadMember [c, e] → ¬ Empty B c := by
    rw [List.any_eq_true]
    constructor
    · rintro h c e ⟨A, hm⟩ he
      exact h ⟨_, hm, by simpa [mem_empty] using he⟩
    · rintro h ⟨s, hs, h'⟩
      split at h'
      · exact h ⟨_, hs⟩ (by simpa [mem_empty] using h')
      · cases h'
  have c53 : (¬ (B.any fun s => s.rel ∈ Spec.constraint53 && B.any fun t =>
      t.rel ∈ Spec.constraint53 && s.rel ≠ t.rel && s.args.head? = t.args.head?) = true) ↔
      ∀ {r s id as bs}, r ∈ Spec.constraint53 → s ∈ Spec.constraint53 → r ≠ s →
        B.In r (id :: as) → B.In s (id :: bs) → False := by
    simp only [List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq]
    constructor
    · rintro h r s id as bs hr hs hne ⟨A, h1⟩ ⟨A', h2⟩
      exact h ⟨_, h1, hr, _, h2, ⟨hs, hne⟩, rfl⟩
    · rintro h ⟨⟨r, as, A⟩, h1, hr, ⟨s, bs, A'⟩, h2, ⟨hs, hne⟩, he⟩
      cases as with
      | nil => exact hlen ⟨_, h1⟩ rfl
      | cons i as =>
        obtain ⟨bs, rfl⟩ := head?_eq_some he.symm
        exact h hr hs hne ⟨_, h1⟩ ⟨_, h2⟩
  have c54 : (¬ (B.any fun s => s.rel ∈ Spec.constraint54.2 &&
      ((declaredEntities B).any (fun e => s.args.head? = some e) || B.any fun t =>
        t.rel ∈ Spec.constraint54.1 && s.args.head? = t.args.head?)) = true) ↔
      ∀ {r id as}, r ∈ Spec.constraint54.2 → B.In r (id :: as) → ¬ Declared B id ∧
        ∀ {p bs}, p ∈ Spec.constraint54.1 → ¬ B.In p (id :: bs) := by
    simp only [List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.or_eq_true, mem_declared]
    constructor
    · rintro h r id as hr ⟨A, h1⟩
      refine ⟨fun hd => h ⟨_, h1, hr, .inl ⟨_, hd, rfl⟩⟩, ?_⟩
      rintro p bs hp ⟨A', h2⟩
      exact h ⟨_, h1, hr, .inr ⟨_, h2, hp, rfl⟩⟩
    · rintro h ⟨⟨r, as, A⟩, h1, hr, h2⟩
      cases as with
      | nil => exact hlen ⟨_, h1⟩ rfl
      | cons i as =>
        obtain ⟨h3, h4⟩ := h hr ⟨_, h1⟩
        rcases h2 with ⟨e, hd, he⟩ | ⟨⟨p, bs, A'⟩, h2, hp, he⟩
        · cases he; exact h3 hd
        · obtain ⟨bs, rfl⟩ := head?_eq_some he.symm
          exact h4 hp ⟨_, h2⟩
  have c55 : (¬ ((B.flatMap stmtTypes).any fun x => x.2 = .entity &&
      (B.flatMap stmtTypes).contains (x.1, .activity)) = true) ↔
      ∀ t, ¬ (HasT B t .entity ∧ HasT B t .activity) := by
    have hm : ∀ {t T}, (t, T) ∈ B.flatMap stmtTypes ↔ HasT B t T := by
      intro t T; simp only [List.mem_flatMap, HasT]
    simp only [List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq, List.contains_eq_mem]
    constructor
    · rintro h t ⟨h1, h2⟩; exact h ⟨(t, .entity), hm.2 h1, rfl, hm.2 h2⟩
    · rintro h ⟨⟨t, T⟩, h1, rfl, h2⟩; exact h t ⟨hm.1 h1, hm.1 h2⟩
  constructor
  · rintro ⟨h1, h2, h3, h4, h5, h6, h7⟩
    exact ⟨h1, c51.1 h2, fun e he => h3 ⟨e, he⟩, c53.1 h4, c54.1 h5, c55.1 h6, c56.1 h7⟩
  · rintro ⟨h1, h2, h3, h4, h5, h6, h7⟩
    exact ⟨h1, c51.2 h2, fun ⟨e, he⟩ => h3 e he, c53.2 h4, c54.2 h5, c55.2 h6, c56.2 h7⟩

/-! ## From the checks to the saturated model -/

/-- The type of the new elements that have one. -/
def Tag.type : Tag → Option PType
  | .a7 | .b7 | .a8 | .b8 | .a13 => some .activity
  | .e8 | .f8 | .e5 | .p13 | .p14 | .q14 => some .entity
  | _ => none

/-- Entity and activity types in the saturated model. -/
def Typed (B : Inst) : Dom → PType → Prop
  | .b t, T => HasT B t T
  | .sk k _ _, T => k.type = some T

theorem typed_comm {x y : Dom} (h : Comm B x y) : Typed B x .activity ∧ Typed B y .activity := by
  have go : ∀ {r args t T}, B.In r args → (∀ A, (t, T) ∈ stmtTypes ⟨r, args, A⟩) → HasT B t T :=
    fun ⟨A, h⟩ h' => ⟨_, h, h' A⟩
  cases h with
  | informed h => exact ⟨go h (by simp [stmtTypes]), go h (by simp [stmtTypes])⟩
  | gen h h' => exact ⟨go h (by simp [stmtTypes]), go h' (by simp [stmtTypes])⟩
  | ent h h' => exact ⟨go h (by simp [stmtTypes]), rfl⟩
  | start h h' => exact ⟨go h (by simp [stmtTypes]), go h' (by simp [stmtTypes])⟩
  | ends h h' => exact ⟨go h (by simp [stmtTypes]), go h' (by simp [stmtTypes])⟩
  | attr h h' => exact ⟨go h (by simp [stmtTypes]), rfl⟩

/-- A statement of the model whose identifier is a term of `B` is a statement of `B`. -/
theorem stmt_b {r : Rel} {t : Term} {as : List Dom} (h : (saturation B).stmt r (.b t :: as))
    (hr : r ≠ .entity ∧ r ≠ .specializationOf ∧ r ≠ .alternateOf) : ∃ args, B.In r (t :: args) ∧
      as = args.map .b := by
  rcases h with ⟨args, h, e⟩ | h | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, _, _, _, _, _, e, h⟩
  · simp only [cons_eq_map] at e
    obtain ⟨_, _, rfl, e, rfl⟩ := e
    cases e; exact ⟨_, h, rfl⟩
  · exact absurd h Sk.id_ne
  · exact absurd h hr.1
  · exact absurd h hr.2.1
  · exact absurd h hr.2.2
  · cases e; exact absurd h Sk.id_ne

theorem typed_saturation (hB : Ready B) {x : Dom} {T : PType} (hT : T = .entity ∨ T = .activity)
    (h : (saturation B).HasType x T) : Typed B x T := by
  have go : ∀ {r args t T}, B.In r args → (∀ A, (t, T) ∈ stmtTypes ⟨r, args, A⟩) → HasT B t T :=
    fun ⟨A, h⟩ h' => ⟨_, h, h' A⟩
  -- the statements of `B` and the new ones, for the relations that have both
  have two : ∀ {r l} {x : Dom} {T : PType}, (saturation B).stmt r l →
      (r ≠ .entity ∧ r ≠ .specializationOf ∧ r ≠ .alternateOf ∧ r ≠ .wasInfluencedBy) →
      (∀ args, B.In r args → l = args.map .b → Typed B x T) → (Sk B r l → Typed B x T) →
      Typed B x T := by
    intro r l x T h hr h1 h2
    rcases stmt_inv h hr with ⟨args, h, e⟩ | h
    · exact h1 args h e
    · exact h2 h
  cases h
  all_goals try (rcases hT with hT | hT <;> cases hT; done)
  case r1_1 h => obtain ⟨_, e, h'⟩ := entity_inv hB h; cases e; exact h'.type
  case r19_1 h _ => obtain ⟨_, e, h'⟩ := entity_inv hB h; cases e; exact h'.type
  case r16_1 h => obtain ⟨_, _, e, h', _⟩ := alt_inv hB h; cases e; exact h'
  case r16_2 h => obtain ⟨_, _, e, _, h'⟩ := alt_inv hB h; cases e; exact h'
  case r17_1 h => obtain ⟨_, _, e, h'⟩ := spec_inv hB h; cases e; exact h'.types.1
  case r17_2 h => obtain ⟨_, _, e, h'⟩ := spec_inv hB h; cases e; exact h'.types.2
  case r10_1 n _ _ h | r10_2 n _ _ h | r10_3 n _ _ h | r13_1 n h | r13_3 n h =>
    refine two h (by decide) (fun args h e => ?_) (fun h' => ?_)
    · simp only [cons_eq_map, nil_eq_map] at e
      repeat (obtain ⟨_, _, rfl, e', e⟩ := e; cases e')
      subst e
      refine go h fun A => ?_
      simp [stmtTypes]
      try (intro e; subst e; first | exact n rfl | exact absurd rfl ‹Dom.b .ph ≠ _›)
    · clear h
      cases h'
      all_goals first
        | rfl
        | (rename_i h; exact go h (by simp [stmtTypes]))
  all_goals
    rename_i h
    refine two h (by decide) (fun args h e => ?_) (fun h' => ?_)
    · simp only [cons_eq_map, nil_eq_map] at e
      repeat (obtain ⟨_, _, rfl, e', e⟩ := e; cases e')
      subst e
      exact go h fun A => by simp [stmtTypes]
    · clear h
      cases h'
      all_goals first
        | rfl
        | (rename_i h; exact h.type)
        | (rename_i h; exact (typed_comm h).1)
        | (rename_i h; exact (typed_comm h).2)
        | (rename_i h; exact go h (by simp [stmtTypes]))
        | (rename_i h _; exact go h (by simp [stmtTypes]))

/-- **If the fast checks pass, the saturated model passes constraints 30 to 56.** -/
theorem passes_saturation (hB : Ready B) (h : FastPasses B) : (saturation B).Passes := by
  have h53 : (saturation B).Disjoint := by
    rintro r hr s hs hne id ⟨⟨as, h1⟩, bs, h2⟩
    have hr' : r ≠ .entity ∧ r ≠ .specializationOf ∧ r ≠ .alternateOf ∧ r ≠ .wasInfluencedBy := by
      revert hr; cases r <;> decide
    have hs' : s ≠ .entity ∧ s ≠ .specializationOf ∧ s ≠ .alternateOf ∧ s ≠ .wasInfluencedBy := by
      revert hs; cases s <;> decide
    cases id with
    | b t =>
      obtain ⟨_, h1, -⟩ := stmt_b h1 ⟨hr'.1, hr'.2.1, hr'.2.2.1⟩
      obtain ⟨_, h2, -⟩ := stmt_b h2 ⟨hs'.1, hs'.2.1, hs'.2.2.1⟩
      exact h.properties hr hs hne h1 h2
    | sk k x y =>
      rcases stmt_inv h1 hr' with ⟨_, _, e⟩ | h1
      · simp only [cons_eq_map] at e; obtain ⟨_, _, _, e, _⟩ := e; cases e
      rcases stmt_inv h2 hs' with ⟨_, _, e⟩ | h2
      · simp only [cons_eq_map] at e; obtain ⟨_, _, _, e, _⟩ := e; cases e
      exact hne (h1.key hB h2).1
  constructor
  case ordering =>
    exact fun hc => acyclic_saturation h.ordering ((Model.collapse_iff (saturation_sat hB) h53).1 hc)
  case properties => exact h53
  case derivation =>
    intro r hr θ A hf
    have key : ∀ {i e2 e1 a g u : Dom}, (saturation B).stmt .wasDerivedFrom [i, e2, e1, a, g, u] →
        a = .b .ph → g = .b .ph ∧ u = .b .ph := by
      rintro i e2 e1 a g u hs rfl
      read hs
      rcases hs with ⟨_, hs, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, e, _, _, rfl,
        rfl, _, _, rfl, rfl, rfl⟩ | hs
      · cases e
        obtain ⟨rfl, rfl⟩ := h.derivation hs rfl
        exact ⟨rfl, rfl⟩
      · cases hs
    simp only [Spec.constraint51, List.mem_cons, List.not_mem_nil, or_false] at hr
    rcases hr with rfl | rfl | rfl
    · exact hf.1 "g" (by simp) (key (hf.2 _ (.head _)).1 rfl).1
    · exact hf.1 "u" (by simp) (key (hf.2 _ (.head _)).1 rfl).2
    · exact hf.1 "g" (by simp) (key (hf.2 _ (.head _)).1 rfl).1
  case specialization =>
    intro θ A hf
    have : (saturation B).stmt .specializationOf [θ "e", θ "e"] := (hf.2 _ (.head _)).1
    obtain ⟨x, y, e, hs⟩ := spec_inv hB this
    simp only [List.cons.injEq, and_true] at e
    obtain ⟨e1, e2⟩ := e
    rw [e1] at e2; cases e2
    exact h.specialization _ hs
  case objects =>
    rintro p hp r hr id ⟨⟨as, h1⟩, bs, h2⟩
    have hr' : r ≠ .entity ∧ r ≠ .specializationOf ∧ r ≠ .alternateOf := by
      revert hr; cases r <;> decide
    simp only [Spec.constraint54, List.mem_cons, List.not_mem_nil, or_false] at hp
    rcases hp with rfl | rfl | rfl
    · obtain ⟨e, he, hd⟩ := entity_inv hB h1
      cases he
      obtain ⟨_, h2, -⟩ := stmt_b h2 hr'
      exact (h.objects hr h2).1 hd
    all_goals
      rcases stmt_inv h1 (by decide) with ⟨_, h3, e⟩ | h3
      · simp only [cons_eq_map] at e
        obtain ⟨_, _, rfl, rfl, _⟩ := e
        obtain ⟨_, h4, -⟩ := stmt_b h2 hr'
        exact (h.objects hr h4).2 (by decide) h3
      · cases h3
  case disjoint =>
    rintro x ⟨h1, h2⟩
    have h1 := typed_saturation hB (.inl rfl) (typeOf_iff.1 h1)
    have h2 := typed_saturation hB (.inr rfl) (typeOf_iff.1 h2)
    cases x with
    | b t => exact h.disjoint t ⟨h1, h2⟩
    | sk k x y => simp only [Typed] at h1 h2; rw [h1] at h2; cases h2
  case membership =>
    intro c e hm ht
    have ht := typeOf_iff.1 ht
    cases ht with
    | r19_3 h0 h1 =>
      read hm
      rcases hm with ⟨_, hm, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | hm
      · refine h.membership hm ?_
        rcases h1 with ⟨args, A, h1, ha, e⟩ | ⟨_, e, e0, A, he, h1, ha, hs⟩
        · obtain ⟨y, rfl⟩ := length_one ((hB.wf _ h1).length)
          cases e; exact ⟨_, _, h1, ha, .inl rfl⟩
        · cases he; exact ⟨_, _, h1, ha, .inr hs⟩
      · cases hm

/-! ## From a model to the checks -/

section
variable {D : Type} [DecidableEq D] {M : Model D} {b : Bool} {f : Term → D}

omit [DecidableEq D] in
theorem spec_model (hS : M.Sat b) (hf : M.Morph f B) {x y : Term} (h : SpecPlus B x y) :
    M.stmt .specializationOf [f x, f y] := by
  induction h with
  | one h => obtain ⟨A, h⟩ := h; exact hf.stmt _ h
  | step h _ ih => obtain ⟨A, h⟩ := h; exact hS.shallow.i19 (hf.stmt _ h) ih

omit [DecidableEq D] in
theorem declared_model (hS : M.Sat b) (hf : M.Morph f B) {e : Term} (h : Declared B e) :
    M.stmt .entity [f e] := by
  obtain ⟨e0, ⟨A, h0⟩, h⟩ := h
  have h0 := hf.stmt _ h0
  rcases h with rfl | h
  · exact h0
  · exact (hS.shallow.i21 h0 (spec_model hS hf h)).1

omit [DecidableEq D] in
/-- The types of the fast method hold in every model of the merged statements. -/
theorem hasType_model (hB : Ready B) (hf : M.Morph f B)
    (hn : ∀ args, B.In .wasDerivedFrom args → ∀ x ∈ args, f x = M.ph → x = .ph)
    (h51 : ∀ {id e2 e1 a g u}, B.In .wasDerivedFrom [id, e2, e1, a, g, u] → a = .ph →
      g = .ph ∧ u = .ph) {t : Term} {T : PType} (h : HasT B t T) : M.HasType (f t) T := by
  obtain ⟨s, hs, h⟩ := h
  have st := hf.stmt _ hs
  unfold stmtTypes at h
  split at h
  case h_10 id e2 e1 a g u A =>
    have w := hB.wf _ hs
    obtain ⟨_, _, _, _, _, _, he, -, -, -, -, -, h6⟩ := w.derivation rfl
    cases he
    simp only [List.map_cons, List.map_nil] at st
    by_cases ha : a = .ph
    · obtain ⟨rfl, rfl⟩ := h51 ⟨_, hs⟩ ha
      subst ha
      rw [hf.ph] at st
      simp only [if_true, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
      · exact .r11_1 st
      · exact .r11_2 st
    · have n1 : f a ≠ M.ph := fun e => ha (hn _ ⟨_, hs⟩ a (by simp) e)
      have n2 : f g ≠ M.ph := fun e => (h6 ha).1 (hn _ ⟨_, hs⟩ g (by simp) e)
      have n3 : f u ≠ M.ph := fun e => (h6 ha).2 (hn _ ⟨_, hs⟩ u (by simp) e)
      simp only [if_neg ha, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
      · exact .r10_1 n1 n2 n3 st
      · exact .r10_2 n1 n2 n3 st
      · exact .r10_3 n1 n2 n3 st
  case h_12 id a ag pl A =>
    obtain ⟨_, _, _, _, he, -, -, -, h4⟩ := (hB.wf _ hs).association rfl
    cases he
    simp only [List.map_cons, List.map_nil] at st
    by_cases hp : pl = .ph
    · subst hp
      rw [hf.ph] at st
      simp only [if_true, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
      · exact .r14_1 st
      · exact .r14_2 st
    · have n : f pl ≠ M.ph := by
        cases pl with
        | const c => rw [hf.const]; exact M.const_ne_ph
        | var n => exact absurd trivial h4
        | ph => exact absurd rfl hp
      simp only [if_neg hp, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at h
      rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩
      · exact .r13_1 n st
      · exact .r13_2 n st
      · exact .r13_3 n st
  all_goals
    simp only [List.map_cons, List.map_nil] at st
    simp only [List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at h
  case h_1 => obtain ⟨rfl, rfl⟩ := h; exact .r1_1 st
  case h_2 => obtain ⟨rfl, rfl⟩ := h; exact .r2_1 st
  case h_3 => obtain ⟨rfl, rfl⟩ := h; exact .r3_1 st
  case h_4 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r4_1 st | exact .r4_2 st
  case h_5 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r5_1 st | exact .r5_2 st
  case h_6 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r6_1 st | exact .r6_2 st
  case h_7 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r7_1 st | exact .r7_2 st | exact .r7_3 st
  case h_8 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r8_1 st | exact .r8_2 st | exact .r8_3 st
  case h_9 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r9_1 st | exact .r9_2 st
  case h_11 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r12_1 st | exact .r12_2 st
  case h_13 =>
    rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r15_1 st | exact .r15_2 st | exact .r15_3 st
  case h_14 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r16_1 st | exact .r16_2 st
  case h_15 => rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r17_1 st | exact .r17_2 st
  case h_16 =>
    rcases h with ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ | ⟨rfl, rfl⟩ <;>
      first | exact .r18_1 st | exact .r18_2 st | exact .r18_3 st

/-- **If a model that the merged statements map into passes constraints 30 to 56, the fast checks
pass.** -/
theorem fastPasses_of_model (hS : M.Sat b) (hB : Ready B) (hf : M.Morph f B)
    (hn : ∀ args, B.In .wasDerivedFrom args → ∀ x ∈ args, f x = M.ph → x = .ph)
    (h : M.Passes) : FastPasses B := by
  have h51 : ∀ {id e2 e1 a g u}, B.In .wasDerivedFrom [id, e2, e1, a, g, u] → a = .ph →
      g = .ph ∧ u = .ph := by
    rintro id e2 e1 a g u ⟨A, hs⟩ rfl
    have st := hf.stmt _ hs
    simp only [List.map_cons, List.map_nil, hf.ph] at st
    have fire : ∀ r ∈ Spec.constraint51, (∀ x ∈ r.nonPh, look [("g", f g), ("u", f u)] M.ph x ≠ M.ph) →
        (∀ p ∈ r.hyps, M.Holds p (look [("_id", f id), ("_e2", f e2), ("_e1", f e1), ("g", f g),
          ("u", f u)] M.ph) fun _ => False) → False := by
      intro r hr h1 h2
      refine h.derivation r hr _ _ ⟨?_, h2⟩
      intro x hx
      have := h1 x hx
      simp only [Spec.constraint51, List.mem_cons, List.not_mem_nil, or_false] at hr
      rcases hr with rfl | rfl | rfl <;>
        simp only [List.mem_cons, List.not_mem_nil, or_false] at hx
      · subst hx; exact this
      · subst hx; exact this
      · rcases hx with rfl | rfl <;> exact this
    have ng : g ≠ .ph → f g ≠ M.ph := fun h e => h (hn _ ⟨_, hs⟩ g (by simp) e)
    have nu : u ≠ .ph → f u ≠ M.ph := fun h e => h (hn _ ⟨_, hs⟩ u (by simp) e)
    by_cases hg : g = .ph <;> by_cases hu : u = .ph
    · exact ⟨hg, hu⟩
    · exfalso
      subst hg
      rw [hf.ph] at st
      refine fire Spec.constraint51[1] (by simp [Spec.constraint51]) ?_ ?_
      · intro x hx
        simp only [Spec.constraint51, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons,
          List.not_mem_nil, or_false] at hx
        subst hx; exact nu hu
      · intro p hp
        simp only [Spec.constraint51, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons,
          List.not_mem_nil, or_false] at hp
        subst hp; exact ⟨st, trivial⟩
    · exfalso
      subst hu
      rw [hf.ph] at st
      refine fire Spec.constraint51[0] (by simp [Spec.constraint51]) ?_ ?_
      · intro x hx
        simp only [Spec.constraint51, List.getElem_cons_zero, List.mem_cons,
          List.not_mem_nil, or_false] at hx
        subst hx; exact ng hg
      · intro p hp
        simp only [Spec.constraint51, List.getElem_cons_zero, List.mem_cons,
          List.not_mem_nil, or_false] at hp
        subst hp; exact ⟨st, trivial⟩
    · exfalso
      refine fire Spec.constraint51[2] (by simp [Spec.constraint51]) ?_ ?_
      · intro x hx
        simp only [Spec.constraint51, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons,
          List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl
        · exact ng hg
        · exact nu hu
      · intro p hp
        simp only [Spec.constraint51, List.getElem_cons_zero, List.getElem_cons_succ, List.mem_cons,
          List.not_mem_nil, or_false] at hp
        subst hp; exact ⟨st, trivial⟩
  have ident : ∀ {r id as}, B.In r (id :: as) → M.Identifies r (f id) := by
    rintro r id as ⟨A, hs⟩; exact ⟨_, hf.stmt _ hs⟩
  have h53 : M.Disjoint := h.properties
  refine ⟨?_, h51, ?_, ?_, ?_, ?_, ?_⟩
  · intro hc
    exact h.ordering ((Model.collapse_iff hS h53).2 (cycle_of_fast hS hf hn hc))
  · intro e he
    refine h.specialization (fun _ => f e) (fun _ => False) ⟨by simp [Spec.constraint52], ?_⟩
    intro p hp
    simp only [Spec.constraint52, List.mem_cons, List.not_mem_nil, or_false] at hp
    subst hp; exact ⟨spec_model hS hf he, trivial⟩
  · intro r s id as bs hr hs hne h1 h2
    exact h.properties r hr s hs hne _ ⟨ident h1, ident h2⟩
  · intro r id as hr h1
    refine ⟨fun hd => h.objects .entity (by decide) r hr _ ⟨⟨_, declared_model hS hf hd⟩, ident h1⟩, ?_⟩
    intro p bs hp h2
    exact h.objects p hp r hr _ ⟨ident h2, ident h1⟩
  · rintro t ⟨h1, h2⟩
    exact h.disjoint _ ⟨typeOf_iff.2 (hasType_model hB hf hn h51 h1),
      typeOf_iff.2 (hasType_model hB hf hn h51 h2)⟩
  · rintro c e ⟨A, hm⟩ ⟨e0, A', h0, ha, hp⟩
    have h1 := hf.stmt _ h0
    have h2 := hf.attr _ h0 _ ha
    refine h.membership _ _ (hf.stmt _ hm) (typeOf_iff.2 ?_)
    rcases hp with rfl | hp
    · exact .r19_3 h1 h2
    · have := hS.shallow.i21 h1 (spec_model hS hf hp)
      exact .r19_3 this.1 (this.2 _ h2)
end

end Prov
