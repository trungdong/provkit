import ProvConstraints.Types

/-!
# Layer (b): a model of all rules, built from the merged statements

`saturation B` contains the merged statements and everything that the skipped inferences ask for, with a
new element `sk` for each existential variable. It is infinite in general terms but simple: every
inference is satisfied by one closed description. `saturation_sat` shows that it satisfies all
inferences, uniqueness constraints and keys, so (with `steps_carries`) every normal form maps into it.
-/

namespace Prov

/-- Names of the new elements: a letter for what it is and the number of the inference. -/
inductive Tag where
  | g7 | a7 | t7 | i7 | b7 | u7
  | s8 | e8 | a8 | g8 | t8
  | n8 | f8 | b8 | h8 | u8
  | g9 | t9
  | g13 | a13 | t13 | c13 | p13
  | c14 | p14 | d14 | q14
  | i6 | e5 | g5 | t5 | u5 | v5
  deriving DecidableEq

inductive Dom where
  | b (t : Term)
  | sk (k : Tag) (x y : Dom)
  deriving DecidableEq

/-- A new element that depends on one term. -/
abbrev Dom.s (k : Tag) (t : Term) : Dom := .sk k (.b t) (.b .ph)

variable (B : Inst)

/-- A statement of `B` with any attributes. -/
def Inst.In (B : Inst) (r : Rel) (args : List Term) : Prop := ∃ A, ⟨r, args, A⟩ ∈ B

/-- Inference 19: `e2` specializes `e1`. -/
inductive SpecPlus : Term → Term → Prop
  | one {e2 e1} (h : B.In .specializationOf [e2, e1]) : SpecPlus e2 e1
  | step {e3 e2 e1} (h : B.In .specializationOf [e3, e2]) (h' : SpecPlus e2 e1) : SpecPlus e3 e1

/-- Inference 21. -/
def Declared (e : Term) : Prop := ∃ e0, B.In .entity [e0] ∧ (e = e0 ∨ SpecPlus B e e0)

/-- Constraint 50. -/
def HasT (t : Term) (T : PType) : Prop := ∃ s ∈ B, (t, T) ∈ stmtTypes s

/-- Pairs of activities with a communication by inference 6. -/
inductive Comm : Dom → Dom → Prop
  | informed {id a2 a1} (h : B.In .wasInformedBy [id, a2, a1]) : Comm (.b a2) (.b a1)
  | gen {u a2 e t g a1 t'} (h : B.In .used [u, a2, e, t]) (h' : B.In .wasGeneratedBy [g, e, a1, t']) :
      Comm (.b a2) (.b a1)
  | ent {u a2 e t} (h : B.In .used [u, a2, e, t]) (h' : Declared B e) : Comm (.b a2) (.s .a7 e)
  | start {u a2 e t i a a1 t'} (h : B.In .used [u, a2, e, t])
      (h' : B.In .wasStartedBy [i, a, e, a1, t']) : Comm (.b a2) (.b a1)
  | ends {u a2 e t i a a1 t'} (h : B.In .used [u, a2, e, t])
      (h' : B.In .wasEndedBy [i, a, e, a1, t']) : Comm (.b a2) (.b a1)
  | attr {u a2 e t i ag} (h : B.In .used [u, a2, e, t]) (h' : B.In .wasAttributedTo [i, e, ag]) :
      Comm (.b a2) (.s .a13 i)

/-- The statements with new elements that the existential inferences ask for. -/
inductive Sk : Rel → List Dom → Prop
  | g7 {e} (h : Declared B e) : Sk .wasGeneratedBy [.s .g7 e, .b e, .s .a7 e, .s .t7 e]
  | i7 {e} (h : Declared B e) : Sk .wasInvalidatedBy [.s .i7 e, .b e, .s .b7 e, .s .u7 e]
  | s8 {a t1 t2} (h : B.In .activity [a, t1, t2]) :
      Sk .wasStartedBy [.s .s8 a, .b a, .s .e8 a, .s .a8 a, .b t1]
  | n8 {a t1 t2} (h : B.In .activity [a, t1, t2]) :
      Sk .wasEndedBy [.s .n8 a, .b a, .s .f8 a, .s .b8 a, .b t2]
  | g8 {a t1 t2} (h : B.In .activity [a, t1, t2]) :
      Sk .wasGeneratedBy [.s .g8 a, .s .e8 a, .s .a8 a, .s .t8 a]
  | h8 {a t1 t2} (h : B.In .activity [a, t1, t2]) :
      Sk .wasGeneratedBy [.s .h8 a, .s .f8 a, .s .b8 a, .s .u8 a]
  | g9 {i a e a1 t} (h : B.In .wasStartedBy [i, a, e, a1, t])
      (hn : ∀ g t, ¬ B.In .wasGeneratedBy [g, e, a1, t]) :
      Sk .wasGeneratedBy [.sk .g9 (.b e) (.b a1), .b e, .b a1, .sk .t9 (.b e) (.b a1)]
  | g10 {i a e a1 t} (h : B.In .wasEndedBy [i, a, e, a1, t])
      (hn : ∀ g t, ¬ B.In .wasGeneratedBy [g, e, a1, t]) :
      Sk .wasGeneratedBy [.sk .g9 (.b e) (.b a1), .b e, .b a1, .sk .t9 (.b e) (.b a1)]
  | g13 {i e ag} (h : B.In .wasAttributedTo [i, e, ag]) :
      Sk .wasGeneratedBy [.s .g13 i, .b e, .s .a13 i, .s .t13 i]
  | c13 {i e ag} (h : B.In .wasAttributedTo [i, e, ag]) :
      Sk .wasAssociatedWith [.s .c13 i, .s .a13 i, .b ag, .s .p13 i]
  | c14 {i ag2 ag1 a} (h : B.In .actedOnBehalfOf [i, ag2, ag1, a]) :
      Sk .wasAssociatedWith [.s .c14 i, .b a, .b ag2, .s .p14 i]
  | d14 {i ag2 ag1 a} (h : B.In .actedOnBehalfOf [i, ag2, ag1, a]) :
      Sk .wasAssociatedWith [.s .d14 i, .b a, .b ag1, .s .q14 i]
  | g5 {a2 a1} (h : Comm B a2 a1) :
      Sk .wasGeneratedBy [.sk .g5 a2 a1, .sk .e5 a2 a1, a1, .sk .t5 a2 a1]
  | u5 {a2 a1} (h : Comm B a2 a1) : Sk .used [.sk .u5 a2 a1, a2, .sk .e5 a2 a1, .sk .v5 a2 a1]
  | i6 {a2 a1} (h : Comm B a2 a1) : Sk .wasInformedBy [.sk .i6 a2 a1, a2, a1]

/-- The statements of the saturated model. -/
def Sat.stmt (r : Rel) (l : List Dom) : Prop :=
  (∃ args, B.In r args ∧ l = args.map .b) ∨ Sk B r l ∨
  (r = .entity ∧ ∃ e, l = [.b e] ∧ Declared B e) ∨
  (r = .specializationOf ∧ ∃ e2 e1, l = [.b e2, .b e1] ∧ SpecPlus B e2 e1) ∨
  (r = .alternateOf ∧ ∃ e2 e1, l = [.b e2, .b e1] ∧ HasT B e2 .entity ∧ HasT B e1 .entity) ∨
  (r = .wasInfluencedBy ∧ ∃ r' x y z rest, l = [x, y, z] ∧ Sk B r' (x :: y :: z :: rest))

def Sat.attr (r : Rel) (l : List Dom) (x : Attr) : Prop :=
  (∃ args A, ⟨r, args, A⟩ ∈ B ∧ x ∈ A ∧ l = args.map .b) ∨
  (r = .entity ∧ ∃ e e0 A, l = [.b e] ∧ ⟨.entity, [e0], A⟩ ∈ B ∧ x ∈ A ∧ SpecPlus B e e0)

/-- **The saturated model.** -/
def saturation : Model Dom where
  stmt := Sat.stmt B
  attr := Sat.attr B
  const c := .b (.const c)
  ph := .b .ph
  const_inj h := by cases h; rfl
  const_ne_ph h := by cases h

variable {B}

/-! ## Reading the statements of the model -/

theorem cons_eq_map {α β : Type} {f : α → β} {x : β} {l : List β} {m : List α} :
    x :: l = m.map f ↔ ∃ y ys, m = y :: ys ∧ x = f y ∧ l = ys.map f := by
  cases m with
  | nil => simp
  | cons a m => simp only [List.map_cons, List.cons.injEq]; exact
      ⟨fun h => ⟨_, _, ⟨rfl, rfl⟩, h⟩, fun ⟨_, _, ⟨h1, h2⟩, h⟩ => h1 ▸ h2 ▸ h⟩
theorem nil_eq_map {α β : Type} {f : α → β} {m : List α} : [] = m.map f ↔ m = [] := by
  cases m <;> simp

theorem SpecPlus.trans {x y z : Term} (h : SpecPlus B x y) (h' : SpecPlus B y z) : SpecPlus B x z := by
  induction h with
  | one h => exact .step h h'
  | step h _ ih => exact .step h (ih h')

theorem SpecPlus.types {x y : Term} (h : SpecPlus B x y) : HasT B x .entity ∧ HasT B y .entity := by
  have go : ∀ {x y}, B.In .specializationOf [x, y] → HasT B x .entity ∧ HasT B y .entity :=
    fun ⟨A, h⟩ => ⟨⟨_, h, by simp [stmtTypes]⟩, ⟨_, h, by simp [stmtTypes]⟩⟩
  induction h with
  | one h => exact go h
  | step h _ ih => exact ⟨(go h).1, ih.2⟩

theorem Declared.type {e : Term} (h : Declared B e) : HasT B e .entity := by
  obtain ⟨e0, ⟨A, h⟩, rfl | h'⟩ := h
  · exact ⟨_, h, by simp [stmtTypes]⟩
  · exact h'.types.1

section
/-- For relations whose statements are those of `B` and the new ones. -/
theorem stmt_inv {r : Rel} {l : List Dom} (h : (saturation B).stmt r l)
    (hr : r ≠ .entity ∧ r ≠ .specializationOf ∧ r ≠ .alternateOf ∧ r ≠ .wasInfluencedBy) :
    (∃ args, B.In r args ∧ l = args.map .b) ∨ Sk B r l := by
  rcases h with h | h | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩
  · exact .inl h
  · exact .inr h
  · exact absurd h hr.1
  · exact absurd h hr.2.1
  · exact absurd h hr.2.2.1
  · exact absurd h hr.2.2.2
end

theorem Inst.In.sat {r : Rel} {args : List Term} (h : B.In r args) :
    (saturation B).stmt r (args.map .b) := .inl ⟨_, h, rfl⟩
theorem Sk.sat {r : Rel} {l : List Dom} (h : Sk B r l) : (saturation B).stmt r l := .inr (.inl h)

/-! ## Keys and uniqueness in `B` -/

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

theorem Ready.key (hB : Ready B) {r : Rel} {id : Term} {as bs : List Term} (h : B.In r (id :: as))
    (h' : B.In r (id :: bs)) (hr : r ∈ Spec.keyRelations := by decide) : as = bs := by
  obtain ⟨A, h⟩ := h
  obtain ⟨A', h'⟩ := h'
  have := eq_of_zip (l := id :: as) (m := id :: bs)
    ((hB.wf _ h).length.trans (hB.wf _ h').length.symm) (fun p hp =>
      equations_nil hB.done h h' p (by
        unfold pairEquations; rw [if_pos ⟨rfl, hr, rfl⟩]; exact List.mem_append_left _ hp))
  simpa using this

section
variable {g g' e e' a a' t t' b' t1 t2 : Term}

theorem Ready.u24 (hB : Ready B) (h : B.In .wasGeneratedBy [g, e, a, t])
    (h' : B.In .wasGeneratedBy [g', e, a, t']) : g = g' := by
  obtain ⟨A, h⟩ := h; obtain ⟨A', h'⟩ := h'
  exact equations_nil hB.done h h' (g, g') (List.mem_append_right _ (by simp))
theorem Ready.u25 (hB : Ready B) (h : B.In .wasInvalidatedBy [g, e, a, t])
    (h' : B.In .wasInvalidatedBy [g', e, a, t']) : g = g' := by
  obtain ⟨A, h⟩ := h; obtain ⟨A', h'⟩ := h'
  exact equations_nil hB.done h h' (g, g') (List.mem_append_right _ (by simp))
theorem Ready.u26 (hB : Ready B) (h : B.In .wasStartedBy [g, a, e, b', t])
    (h' : B.In .wasStartedBy [g', a, e', b', t']) : g = g' := by
  obtain ⟨A, h⟩ := h; obtain ⟨A', h'⟩ := h'
  exact equations_nil hB.done h h' (g, g') (List.mem_append_right _ (by simp))
theorem Ready.u27 (hB : Ready B) (h : B.In .wasEndedBy [g, a, e, b', t])
    (h' : B.In .wasEndedBy [g', a, e', b', t']) : g = g' := by
  obtain ⟨A, h⟩ := h; obtain ⟨A', h'⟩ := h'
  exact equations_nil hB.done h h' (g, g') (List.mem_append_right _ (by simp))
theorem Ready.u28 (hB : Ready B) (h : B.In .activity [a, t1, t2])
    (h' : B.In .wasStartedBy [g, a, e, b', t]) : t1 = t := by
  obtain ⟨A, h⟩ := h; obtain ⟨A', h'⟩ := h'
  exact equations_nil hB.done h h' (t1, t) (List.mem_append_right _ (by simp))
theorem Ready.u29 (hB : Ready B) (h : B.In .activity [a, t1, t2])
    (h' : B.In .wasEndedBy [g, a, e, b', t]) : t2 = t := by
  obtain ⟨A, h⟩ := h; obtain ⟨A', h'⟩ := h'
  exact equations_nil hB.done h h' (t2, t) (List.mem_append_right _ (by simp))
end

/-- Each new identifier has one statement. -/
theorem Sk.key (hB : Ready B) {r r' : Rel} {id : Dom} {as bs : List Dom} (h : Sk B r (id :: as))
    (h' : Sk B r' (id :: bs)) : r = r' ∧ as = bs := by
  cases h <;> cases h'
  all_goals first
    | exact ⟨rfl, rfl⟩
    | (rename_i h1 _ _ _ h2; cases hB.key h1 h2; exact ⟨rfl, rfl⟩)
    | (rename_i h1 _ _ h2; cases hB.key h1 h2; exact ⟨rfl, rfl⟩)

theorem Sk.id_ne {r : Rel} {t : Term} {as : List Dom} : ¬ Sk B r (.b t :: as) := by
  intro h; cases h

/-! ## The model satisfies the rules -/

/-- Statements of the model, read back. -/
macro "read" h:ident : tactic => `(tactic|
  (replace $h:ident := stmt_inv $h (by decide)
   simp only [cons_eq_map, nil_eq_map] at $h:ident))

theorem saturation_unique (hB : Ready B) : (saturation B).Unique where
  u24 := by
    intro g1 e a t1 g2 t2 h1 h2
    read h1; read h2
    rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h1 <;>
    rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, h', _, _, rfl, rfl, rfl⟩ | h2
    · cases h; cases h'; rw [hB.u24 h1 h2]
    · cases h2 <;> first | rfl | (rename_i hn; exact absurd h1 (hn _ _))
    · subst h; subst h'; cases h1 <;> first | rfl | (rename_i hn; exact absurd h2 (hn _ _))
    · cases h1 <;> cases h2 <;> rfl
  u25 := by
    intro g1 e a t1 g2 t2 h1 h2
    read h1; read h2
    rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h1 <;>
    rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, h', _, _, rfl, rfl, rfl⟩ | h2
    · cases h; cases h'; rw [hB.u25 h1 h2]
    · cases h2
    · subst h; subst h'; cases h1
    · cases h1; cases h2; rfl
  u26 := by
    intro s1 a e1 b t1 s2 e2 t2 h1 h2
    read h1; read h2
    rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl,
      rfl, rfl⟩ | h1 <;>
    rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, rfl, _, _, rfl, h', _, _, rfl, rfl,
      rfl⟩ | h2
    · cases h; cases h'; rw [hB.u26 h1 h2]
    · cases h2
    · subst h; subst h'; cases h1
    · cases h1; cases h2; rfl
  u27 := by
    intro s1 a e1 b t1 s2 e2 t2 h1 h2
    read h1; read h2
    rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl,
      rfl, rfl⟩ | h1 <;>
    rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, rfl, _, _, rfl, h', _, _, rfl, rfl,
      rfl⟩ | h2
    · cases h; cases h'; rw [hB.u27 h1 h2]
    · cases h2
    · subst h; subst h'; cases h1
    · cases h1; cases h2; rfl
  u28 := by
    intro a t1 t2 s e b t h1 h2
    read h1; read h2
    rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h1
    · rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl,
        rfl, rfl⟩ | h2
      · cases h; rw [hB.u28 h1 h2]
      · cases h2; rename_i h2; cases hB.key h1 h2; rfl
    · cases h1
  u29 := by
    intro a t1 t2 s e b t h1 h2
    read h1; read h2
    rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h1
    · rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl,
        rfl, rfl⟩ | h2
      · cases h; rw [hB.u29 h1 h2]
      · cases h2; rename_i h2; cases hB.key h1 h2; rfl
    · cases h1

theorem map_b_inj {l m : List Term} (h : l.map Dom.b = m.map Dom.b) : l = m :=
  List.map_inj_right (fun _ _ h => by cases h; rfl) |>.1 h

theorem saturation_key (hB : Ready B) : ∀ r ∈ Spec.keyRelations, (saturation B).SatKey r := by
  intro r hr id as bs h1 h2
  replace h1 : (∃ args, B.In r args ∧ id :: as = args.map .b) ∨ Sk B r (id :: as) ∨
      (r = .wasInfluencedBy ∧ ∃ r' x y z rest, id :: as = [x, y, z] ∧ Sk B r' (x :: y :: z :: rest)) ∨
      (r = .entity ∧ as = []) := by
    rcases h1 with h | h | ⟨h, _, h', _⟩ | ⟨rfl, _⟩ | ⟨rfl, _⟩ | h
    · exact .inl h
    · exact .inr (.inl h)
    · cases h'; exact .inr (.inr (.inr ⟨h, rfl⟩))
    · exact absurd hr (by decide)
    · exact absurd hr (by decide)
    · exact .inr (.inr (.inl h))
  replace h2 : (∃ args, B.In r args ∧ id :: bs = args.map .b) ∨ Sk B r (id :: bs) ∨
      (r = .wasInfluencedBy ∧ ∃ r' x y z rest, id :: bs = [x, y, z] ∧ Sk B r' (x :: y :: z :: rest)) ∨
      (r = .entity ∧ bs = []) := by
    rcases h2 with h | h | ⟨h, _, h', _⟩ | ⟨rfl, _⟩ | ⟨rfl, _⟩ | h
    · exact .inl h
    · exact .inr (.inl h)
    · cases h'; exact .inr (.inr (.inr ⟨h, rfl⟩))
    · exact absurd hr (by decide)
    · exact absurd hr (by decide)
    · exact .inr (.inr (.inl h))
  -- entities have no argument but the identifier
  have ent : ∀ {l : List Dom}, r = .entity → ((∃ args, B.In r args ∧ id :: l = args.map .b) ∨
      Sk B r (id :: l) ∨ (r = .wasInfluencedBy ∧ ∃ r' x y z rest, id :: l = [x, y, z] ∧
        Sk B r' (x :: y :: z :: rest)) ∨ (r = .entity ∧ l = [])) → l = [] := by
    rintro l rfl (⟨args, ⟨A, h⟩, h'⟩ | h | ⟨h, _⟩ | ⟨_, h⟩)
    · have := (hB.wf _ h).length
      have h3 := congrArg List.length h'
      simp only [List.length_cons, List.length_map, Rel.arity] at this h3
      exact List.length_eq_zero_iff.1 (by omega)
    · cases h
    · cases h
    · exact h
  by_cases he : r = .entity
  · rw [ent he h1, ent he h2]
  rcases h1 with ⟨args, h1, e1⟩ | h1 | ⟨rfl, r1, x, y, z, rest, e1, h1⟩ | ⟨h, _⟩
  · rcases h2 with ⟨args', h2, e2⟩ | h2 | ⟨rfl, r1, x, y, z, rest, e2, h2⟩ | ⟨h, _⟩
    · simp only [cons_eq_map] at e1 e2
      obtain ⟨i, l, rfl, rfl, rfl⟩ := e1
      obtain ⟨j, m, rfl, h, rfl⟩ := e2
      cases h
      rw [hB.key h1 h2 hr]
    · simp only [cons_eq_map] at e1
      obtain ⟨i, l, rfl, rfl, rfl⟩ := e1
      exact absurd h2 Sk.id_ne
    · simp only [cons_eq_map] at e1
      obtain ⟨i, l, rfl, rfl, rfl⟩ := e1
      cases e2
      exact absurd h2 Sk.id_ne
    · exact absurd h he
  · rcases h2 with ⟨args', h2, e2⟩ | h2 | ⟨rfl, r1, x, y, z, rest, e2, h2⟩ | ⟨h, _⟩
    · simp only [cons_eq_map] at e2
      obtain ⟨i, l, rfl, rfl, rfl⟩ := e2
      exact absurd h1 Sk.id_ne
    · exact (h1.key hB h2).2
    · cases h1
    · exact absurd h he
  · rcases h2 with ⟨args', h2, e2⟩ | h2 | ⟨_, r2, x', y', z', rest', e2, h2⟩ | ⟨h, _⟩
    · simp only [cons_eq_map] at e2
      obtain ⟨i, l, rfl, rfl, rfl⟩ := e2
      cases e1
      exact absurd h1 Sk.id_ne
    · cases h2
    · cases e1; cases e2
      have := (h1.key hB h2).2
      simp only [List.cons.injEq] at this ⊢
      exact ⟨this.1, this.2.1, trivial⟩
    · exact absurd h he
  · exact absurd h he

theorem saturation_influence (hB : Ready B) {r : Rel} (hr : r ∈ influencing) {x y z : Dom}
    {rest : List Dom} (h : (saturation B).stmt r (x :: y :: z :: rest)) :
    (saturation B).stmt .wasInfluencedBy [x, y, z] ∧
      ∀ a', (saturation B).attr r (x :: y :: z :: rest) a' →
        (saturation B).attr .wasInfluencedBy [x, y, z] a' := by
  constructor
  · rcases stmt_inv h (by revert hr; cases r <;> simp [influencing]) with ⟨args, ⟨A, h⟩, e⟩ | h
    · have := hB.influence _ h hr
      refine .inl ⟨_, ⟨_, this⟩, ?_⟩
      simp only [List.map_take, ← e, List.take_succ_cons, List.take_zero]
    · exact .inr (.inr (.inr (.inr (.inr ⟨rfl, _, _, _, _, _, rfl, h⟩))))
  · rintro a' (⟨args, A, h, ha, e⟩ | ⟨rfl, _⟩)
    · refine .inl ⟨_, _, hB.influence _ h hr, ha, ?_⟩
      simp only [List.map_take, ← e, List.take_succ_cons, List.take_zero]
    · exact absurd hr (by decide)

theorem entity_inv {l : List Dom} (hB : Ready B) (h : (saturation B).stmt .entity l) :
    ∃ e, l = [.b e] ∧ Declared B e := by
  rcases h with ⟨args, ⟨A, h⟩, e⟩ | h | ⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩ | ⟨h, _⟩ <;> try (cases h; done)
  · obtain ⟨x, rfl⟩ := length_one ((hB.wf _ h).length)
    exact ⟨x, e, x, ⟨_, h⟩, .inl rfl⟩
  · exact h

theorem spec_inv {l : List Dom} (hB : Ready B) (h : (saturation B).stmt .specializationOf l) :
    ∃ e2 e1, l = [.b e2, .b e1] ∧ SpecPlus B e2 e1 := by
  rcases h with ⟨args, ⟨A, h⟩, e⟩ | h | ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩ | ⟨h, _⟩ <;> try (cases h; done)
  · obtain ⟨x, y, rfl⟩ := length_two ((hB.wf _ h).length)
    exact ⟨x, y, e, .one ⟨_, h⟩⟩
  · exact h

theorem alt_inv {l : List Dom} (hB : Ready B) (h : (saturation B).stmt .alternateOf l) :
    ∃ e2 e1, l = [.b e2, .b e1] ∧ HasT B e2 .entity ∧ HasT B e1 .entity := by
  rcases h with ⟨args, ⟨A, h⟩, e⟩ | h | ⟨h, _⟩ | ⟨h, _⟩ | ⟨_, h⟩ | ⟨h, _⟩ <;> try (cases h; done)
  · obtain ⟨x, y, rfl⟩ := length_two ((hB.wf _ h).length)
    exact ⟨x, y, e, ⟨_, h, by simp [stmtTypes]⟩, ⟨_, h, by simp [stmtTypes]⟩⟩
  · exact h

theorem alt_mk {x y : Term} (hx : HasT B x .entity) (hy : HasT B y .entity) :
    (saturation B).stmt .alternateOf [.b x, .b y] :=
  .inr (.inr (.inr (.inr (.inl ⟨rfl, _, _, rfl, hx, hy⟩))))

theorem Inst.In.nonPh (hB : Ready B) {r : Rel} {args : List Term} (h : B.In r args)
    (h1 : r ≠ .wasDerivedFrom := by decide) (h2 : r ≠ .wasAssociatedWith := by decide) :
    ∀ {x}, x ∈ args → Dom.b x ≠ (saturation B).ph := by
  obtain ⟨A, h⟩ := h
  intro x hx e
  cases e
  exact ((hB.wf _ h).nonPh h1 h2).2 _ hx rfl

theorem saturation_shallow (hB : Ready B) : (saturation B).Shallow true where
  i5 := by
    intro id a2 a1 h
    have : Comm B a2 a1 := by
      read h
      rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h
      · exact .informed h
      · cases h; assumption
    exact ⟨_, _, _, _, _, fun _ => by simp [saturation], (Sk.g5 this).sat, (Sk.u5 this).sat⟩
  i6 := by
    intro g e a1 t1 u a2 t2 h1 h2
    have : Comm B a2 a1 := by
      read h1; read h2
      rcases h2 with ⟨_, h2, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h2
      · rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, h, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h1
        · cases h; exact .gen h2 h1
        · cases h1 with
          | g7 h => exact .ent h2 h
          | g9 h => exact .start h2 h
          | g10 h => exact .ends h2 h
          | g13 h => exact .attr h2 h
      · cases h2
        rcases h1 with ⟨_, h1, _, _, rfl, rfl, _, _, rfl, h, _⟩ | h1
        · cases h
        · cases h1; assumption
    exact ⟨_, fun _ => by simp [saturation], (Sk.i6 this).sat⟩
  i7 := by
    intro e h
    obtain ⟨x, h, hd⟩ := entity_inv hB h
    cases h
    exact ⟨_, _, _, _, _, _, fun _ => by simp [saturation], (Sk.g7 hd).sat, (Sk.i7 hd).sat⟩
  i8 := by
    intro a t1 t2 h
    read h
    rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h
    · exact ⟨_, _, _, _, _, _, fun _ => by simp [saturation], (Sk.s8 h).sat, (Sk.n8 h).sat⟩
    · cases h
  i9 := by
    intro i a e a1 t h
    read h
    rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl,
      rfl⟩ | h
    · rename_i i a e a1 t
      by_cases hg : ∃ g t, B.In .wasGeneratedBy [g, e, a1, t]
      · obtain ⟨g, t, hg⟩ := hg
        have n := hg.nonPh hB
        exact ⟨_, _, fun _ => ⟨n (x := g) (by simp), n (x := t) (by simp)⟩, hg.sat⟩
      · simp only [not_exists] at hg
        exact ⟨_, _, fun _ => by simp [saturation], (Sk.g9 h hg).sat⟩
    · cases h
      rename_i h
      exact ⟨_, _, fun _ => by simp [saturation], (Sk.g8 h).sat⟩
  i10 := by
    intro i a e a1 t h
    read h
    rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl,
      rfl⟩ | h
    · rename_i i a e a1 t
      by_cases hg : ∃ g t, B.In .wasGeneratedBy [g, e, a1, t]
      · obtain ⟨g, t, hg⟩ := hg
        have n := hg.nonPh hB
        exact ⟨_, _, fun _ => ⟨n (x := g) (by simp), n (x := t) (by simp)⟩, hg.sat⟩
      · simp only [not_exists] at hg
        exact ⟨_, _, fun _ => by simp [saturation], (Sk.g10 h hg).sat⟩
    · cases h
      rename_i h
      exact ⟨_, _, fun _ => by simp [saturation], (Sk.h8 h).sat⟩
  i11 := by
    intro i e2 e1 a g u ha hg hu h
    read h
    rcases h with ⟨_, ⟨A, h⟩, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl,
      rfl, _, _, rfl, rfl, rfl⟩ | h
    · obtain ⟨⟨t, h1⟩, t', h2⟩ := hB.derivation h (fun e => ha (by rw [e]; rfl))
        (fun e => hg (by rw [e]; rfl)) (fun e => hu (by rw [e]; rfl))
      exact ⟨_, _, fun _ => ⟨Inst.In.nonPh hB h1 (x := t) (by simp),
        Inst.In.nonPh hB h2 (x := t') (by simp)⟩,
        Inst.In.sat h1, Inst.In.sat h2⟩
    · cases h
  i12 := by
    intro i e2 e1 a g u h _
    read h
    rcases h with ⟨_, ⟨A, h⟩, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl,
      rfl, _, _, rfl, rfl, rfl⟩ | h
    · exact alt_mk ⟨_, h, by simp [stmtTypes]⟩ ⟨_, h, by simp [stmtTypes]⟩
    · cases h
  i13 := by
    intro i e ag h
    read h
    rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h
    · exact ⟨_, _, _, _, _, fun _ => by simp [saturation], (Sk.g13 h).sat, (Sk.c13 h).sat⟩
    · cases h
  i14 := by
    intro i ag1 ag2 a h
    read h
    rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h
    · exact ⟨_, _, _, _, fun _ => by simp [saturation], (Sk.c14 h).sat, (Sk.d14 h).sat⟩
    · cases h
  i15_1 := saturation_influence hB (by decide)
  i15_2 := saturation_influence hB (by decide)
  i15_3 := saturation_influence hB (by decide)
  i15_4 := saturation_influence hB (by decide)
  i15_5 := saturation_influence hB (by decide)
  i15_6 := saturation_influence hB (by decide)
  i15_7 := saturation_influence hB (by decide)
  i15_8 := saturation_influence hB (by decide)
  i15_9 := saturation_influence hB (by decide)
  i15_10 := saturation_influence hB (by decide)
  i16 := by
    intro e h
    obtain ⟨x, h, hd⟩ := entity_inv hB h
    cases h
    exact alt_mk hd.type hd.type
  i17 := by
    intro e1 e2 e3 h1 h2
    obtain ⟨_, _, h, a1, _⟩ := alt_inv hB h1
    cases h
    obtain ⟨_, _, h, _, a2⟩ := alt_inv hB h2
    cases h
    exact alt_mk a1 a2
  i18 := by
    intro e1 e2 h
    obtain ⟨_, _, h, h1, h2⟩ := alt_inv hB h
    cases h
    exact alt_mk h2 h1
  i19 := by
    intro e1 e2 e3 h1 h2
    obtain ⟨_, _, h, a1⟩ := spec_inv hB h1
    cases h
    obtain ⟨_, _, h, a2⟩ := spec_inv hB h2
    cases h
    exact .inr (.inr (.inr (.inl ⟨rfl, _, _, rfl, a1.trans a2⟩)))
  i20 := by
    intro e1 e2 h
    obtain ⟨_, _, h, h1⟩ := spec_inv hB h
    cases h
    exact alt_mk h1.types.1 h1.types.2
  i21 := by
    intro e1 e2 h1 h2
    obtain ⟨_, _, h, a2⟩ := spec_inv hB h2
    cases h
    obtain ⟨_, h, a1⟩ := entity_inv hB h1
    cases h
    constructor
    · obtain ⟨e0, h, rfl | h'⟩ := a1
      · exact .inr (.inr (.inl ⟨rfl, _, rfl, _, h, .inr a2⟩))
      · exact .inr (.inr (.inl ⟨rfl, _, rfl, _, h, .inr (a2.trans h')⟩))
    · rintro x (⟨args, A, h, ha, e⟩ | ⟨_, e, e0, A, h', h, ha, hs⟩)
      · obtain ⟨y, rfl⟩ := length_one ((hB.wf _ h).length)
        cases e
        exact .inr ⟨rfl, _, _, _, rfl, h, ha, a2⟩
      · cases h'
        exact .inr ⟨rfl, _, _, _, rfl, h, ha, a2.trans hs⟩

/-- **The saturated model satisfies all inferences, uniqueness constraints and keys.** -/
theorem saturation_sat (hB : Ready B) : (saturation B).Sat true where
  inferences := inferences_iff.2 (saturation_shallow hB)
  uniqueness := uniqueness_iff.2 (saturation_unique hB)
  keys := saturation_key hB

end Prov
