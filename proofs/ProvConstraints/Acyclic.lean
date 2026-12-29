import ProvConstraints.Closure
import ProvConstraints.Saturate

/-!
# Layer (b): the ordering verdict of the fast method

`acyclic_saturation`: if the graph of the fast method has no strict edge on a cycle, neither has the
saturated model. `cycle_of_fast`: if it has one, so has every model of the rules that the merged
statements map into, in particular every normal form.
-/

namespace Prov

/-- The graph of the fast method. -/
def fastGraph (B : Inst) : Graph (Node Term) := listGraph (graphEdges B)

variable {B : Inst}

theorem mem_specEdges {e1 e2 : Term} : (e1, e2) ∈ specEdges B ↔ B.In .specializationOf [e2, e1] := by
  simp only [specEdges, List.mem_filterMap]
  constructor
  · rintro ⟨s, hs, h⟩
    split at h
    · cases h; exact ⟨_, hs⟩
    · cases h
  · rintro ⟨A, h⟩
    exact ⟨_, h, rfl⟩

theorem path_specEdges {e1 e2 : Term} : Path (specEdges B) e1 e2 ↔ e2 = e1 ∨ SpecPlus B e2 e1 := by
  constructor
  · intro h
    induction h with
    | refl => exact .inl rfl
    | tail _ he ih =>
      have he := mem_specEdges.1 he
      rcases ih with rfl | ih
      · exact .inr (.one he)
      · exact .inr (.step he ih)
  · rintro (rfl | h)
    · exact .refl _
    · induction h with
      | one h => exact .tail (.refl _) (mem_specEdges.2 h)
      | step h _ ih => exact .tail ih (mem_specEdges.2 h)

theorem mem_declared {e : Term} : e ∈ declaredEntities B ↔ Declared B e := by
  simp only [declaredEntities, mem_closure, List.mem_filterMap, path_specEdges]
  constructor
  · rintro ⟨e0, ⟨s, hs, h⟩, hp⟩
    split at h
    · cases h; exact ⟨_, ⟨_, hs⟩, hp⟩
    · cases h
  · rintro ⟨e0, ⟨A, h⟩, hp⟩
    exact ⟨e0, ⟨_, h, rfl⟩, hp⟩

theorem mem_generated {e : Term} : e ∈ generated B ↔ Declared B e ∨ ∃ s ∈ B, e ∈ generates s := by
  simp only [generated, List.mem_append, mem_declared, List.mem_flatMap]

/-- An edge of a statement that is kept. -/
theorem fastGraph_iff {n m : Node Term} {s : Bool} : fastGraph B n m s ↔ ∃ r args, B.In r args ∧
    (n, m, s) ∈ stmtEdges .ph r args ∧ (r = .specializationOf ∨
      (∀ e, n = .gen e → e ∈ generated B) ∧ ∀ e, m = .gen e → e ∈ generated B) := by
  have h1 : ∀ n : Node Term, (match n with
      | .gen x => (generated B).contains x
      | _ => true) = true ↔ ∀ e, n = .gen e → e ∈ generated B := by
    intro n; cases n <;> simp
  simp only [fastGraph, listGraph, graphEdges, List.mem_flatMap, List.mem_filter, keepEdge,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor
  · rintro ⟨⟨r, args, A⟩, hs, he, h | ⟨h, h'⟩⟩
    · exact ⟨r, args, ⟨A, hs⟩, he, .inl h⟩
    · exact ⟨r, args, ⟨A, hs⟩, he, .inr ⟨(h1 n).1 h, (h1 m).1 h'⟩⟩
  · rintro ⟨r, args, ⟨A, hs⟩, he, h | ⟨h, h'⟩⟩
    · exact ⟨⟨r, args, A⟩, hs, he, .inl h⟩
    · exact ⟨⟨r, args, A⟩, hs, he, .inr ⟨(h1 n).2 h, (h1 m).2 h'⟩⟩

/-! ## From the saturated model to the fast graph -/

def Node.map {α β : Type} (f : α → β) : Node α → Node β
  | .gen e => .gen (f e)
  | .inv e => .inv (f e)
  | .start a => .start (f a)
  | .ends a => .ends (f a)
  | .use u => .use (f u)

theorem Node.map_b_inj {n m : Node Term} (h : n.map Dom.b = m.map Dom.b) : n = m := by
  cases n <;> cases m <;> simp only [Node.map] at h <;> cases h <;> rfl

/-- Edges of an instance of a statement. -/
theorem stmtEdges_map {α β : Type} [DecidableEq α] [DecidableEq β] {f : α → β} {p : α} {q : β}
    {r : Rel} {args : List α} (hp : r = .wasDerivedFrom → ∀ x ∈ args, f x = q ↔ x = p) :
    stmtEdges q r (args.map f) =
      (stmtEdges p r args).map fun e => (e.1.map f, e.2.1.map f, e.2.2) := by
  cases r
  case wasDerivedFrom =>
    have hp := hp rfl
    rcases args with _ | ⟨a, _ | ⟨b, _ | ⟨c, _ | ⟨d, _ | ⟨e, _ | ⟨g, _ | ⟨h, l⟩⟩⟩⟩⟩⟩⟩ <;>
      simp only [List.map_cons, List.map_nil, stmtEdges, Node.map]
    have h1 := hp d (by simp)
    have h2 := hp e (by simp)
    have h3 := hp g (by simp)
    simp only [ne_eq, h1, h2, h3]
    split <;> simp
  all_goals
    clear hp
    rcases args with _ | ⟨a, _ | ⟨b, _ | ⟨c, _ | ⟨d, _ | ⟨e, _ | ⟨g, l⟩⟩⟩⟩⟩⟩ <;>
      simp [stmtEdges, Node.map]

/-- Edges of a statement of `B`, seen in the model. -/
theorem stmtEdges_b {r : Rel} {args : List Term} {n m : Node Dom} {s : Bool}
    (h : (n, m, s) ∈ stmtEdges (.b .ph) r (args.map .b)) :
    ∃ n' m', n = n'.map .b ∧ m = m'.map .b ∧ (n', m', s) ∈ stmtEdges .ph r args := by
  rw [stmtEdges_map (p := .ph) (fun _ x _ => by simp)] at h
  obtain ⟨⟨n', m', s'⟩, h', e⟩ := List.mem_map.1 h
  cases e
  exact ⟨_, _, rfl, rfl, h'⟩

/-- An entity of `B` with a generation in the model is among `generated`. -/
theorem generated_of_occurs {e : Term} (h : (saturation B).Occurs (.gen (.b e))) :
    e ∈ generated B := by
  obtain ⟨x, a, t, h⟩ := h
  have H : ∀ {r args}, B.In r args → (∀ A, e ∈ generates ⟨r, args, A⟩) → e ∈ generated B :=
    fun ⟨A, h⟩ h' => mem_generated.2 (.inr ⟨_, h, h' A⟩)
  read h
  rcases h with ⟨_, h, _, _, rfl, rfl, _, _, rfl, e2, _, _, rfl, rfl, _, _, rfl, rfl, rfl⟩ | h
  · cases e2; exact H h (by simp [generates])
  · cases h with
    | g7 h => exact mem_generated.2 (.inl h)
    | g9 h => exact H h (by simp [generates])
    | g10 h => exact H h (by simp [generates])
    | g13 h => exact H h (by simp [generates])

/-- Nodes that no way back starts from. -/
inductive Dead : Node Dom → Prop
  | inv (e) : Dead (.inv e)
  | ends (a) : Dead (.ends a)
  | gen (x y) : Dead (.gen (.sk .e5 x y))
  | use (x y) : Dead (.use (.sk .u5 x y))

theorem reach_spec {e2 e1 : Term} (h : SpecPlus B e2 e1) :
    (fastGraph B).Reach (.gen e1) (.gen e2) := by
  have go : ∀ {e2 e1}, B.In .specializationOf [e2, e1] → fastGraph B (.gen e1) (.gen e2) false :=
    fun h => fastGraph_iff.2 ⟨_, _, h, by simp [stmtEdges], .inl rfl⟩
  induction h with
  | one h => exact .single (go h)
  | step h _ ih => exact ih.tail (go h)

/-- Only derivations give strict edges. -/
theorem strict_gen {α : Type} [DecidableEq α] {p : α} {r : Rel} {args : List α} {n m : Node α}
    (h : (n, m, true) ∈ stmtEdges p r args) : ∃ id e2 e1 a g u, r = .wasDerivedFrom ∧
      args = [id, e2, e1, a, g, u] ∧ n = .gen e1 ∧ m = .gen e2 := by
  unfold stmtEdges at h
  split at h
  case h_9 =>
    split at h <;> simp at h <;> exact ⟨_, _, _, _, _, _, rfl, rfl, h.1, h.2⟩
  all_goals simp at h

/-- What follows an invalidation or an end is an invalidation. -/
theorem sink_closed {α : Type} [DecidableEq α] {p : α} {r : Rel} {args : List α} {n m : Node α}
    {s : Bool} (h : (n, m, s) ∈ stmtEdges p r args) (hn : (∃ e, n = .inv e) ∨ ∃ a, n = .ends a) :
    ∃ e, m = .inv e := by
  unfold stmtEdges at h
  split at h
  case h_9 =>
    split at h <;> simp at h <;> rcases hn with ⟨_, rfl⟩ | ⟨_, rfl⟩ <;> simp at h
  all_goals
    simp only [List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at h
    try (rcases hn with ⟨_, rfl⟩ | ⟨_, rfl⟩ <;> simp at h)
    try exact ⟨_, h.2.1⟩

/-- What an edge from `x` to `y` means for the search: from a node of `B` it leads to a node of `B`
that the fast graph reaches as well, or to a dead node. -/
def EdgeOk (B : Inst) (x y : Node Dom) (s : Bool) : Prop :=
  (∀ x', x = Node.map .b x' → (∃ y', y = Node.map .b y' ∧ (fastGraph B).Reach x' y' ∧
      (s = true → fastGraph B x' y' true)) ∨ Dead y ∧ s = false) ∧ (Dead x → Dead y) ∧
      (s = true → ∃ x', x = Node.map .b x' ∧ ¬ Dead x)

theorem EdgeOk.base {x' y' : Node Term} {s : Bool} (h : fastGraph B x' y' s) :
    EdgeOk B (x'.map .b) (y'.map .b) s := by
  refine ⟨fun z hz => .inl ⟨y', rfl, ?_, ?_⟩, ?_, ?_⟩
  · cases Node.map_b_inj hz; exact .single h
  · cases Node.map_b_inj hz; rintro rfl; exact h
  · intro hd
    obtain ⟨r, args, -, he, -⟩ := fastGraph_iff.1 h
    have : (∃ e, x' = .inv e) ∨ ∃ a, x' = .ends a := by
      cases x' <;> simp only [Node.map] at hd <;> cases hd
      · exact .inl ⟨_, rfl⟩
      · exact .inr ⟨_, rfl⟩
    have := sink_closed he this
    obtain ⟨e, rfl⟩ := this
    exact .inv _
  · rintro rfl
    obtain ⟨r, args, -, he, -⟩ := fastGraph_iff.1 h
    obtain ⟨_, _, _, _, _, _, -, -, rfl, -⟩ := strict_gen he
    exact ⟨_, rfl, by simp only [Node.map]; nofun⟩

/-- From a new node that is not dead. -/
theorem EdgeOk.new {x y : Node Dom} (h : ∀ x', x ≠ Node.map .b x') (h' : ¬ Dead x) :
    EdgeOk B x y false :=
  ⟨fun x' e => absurd e (h x'), fun hd => absurd hd h', by simp⟩

theorem EdgeOk.dead {x y : Node Dom} (h : Dead y) : EdgeOk B x y false :=
  ⟨fun _ _ => .inr ⟨h, rfl⟩, fun _ => h, by simp⟩

theorem EdgeOk.reach {x' y' : Node Term} (h : (fastGraph B).Reach x' y') (hd : ¬ Dead (x'.map .b)) :
    EdgeOk B (x'.map .b) (y'.map .b) false :=
  ⟨fun z hz => by cases Node.map_b_inj hz; exact .inl ⟨_, rfl, h, by simp⟩,
    fun h => absurd h hd, by simp⟩

/-- One edge of the saturated model. -/
theorem saturation_edge {x y : Node Dom} {s : Bool}
    (h : (saturation B).collapsed x y s) : EdgeOk B x y s := by
  obtain ⟨⟨r, l, hr, he⟩, hx, hy⟩ := h
  -- a generation from a start, by inference 9 or 10
  have starts : ∀ {r args e a1}, B.In r args → e ∈ generated B →
      (.start a1, .gen e, false) ∈ stmtEdges .ph r args →
      EdgeOk B (.start (.b a1)) (.gen (.b e)) false := fun h hg he =>
    EdgeOk.base (x' := .start _) (y' := .gen _)
      (fastGraph_iff.2 ⟨_, _, h, he, .inr ⟨by simp, by rintro _ ⟨⟩; exact hg⟩⟩)
  rcases hr with ⟨args, h, rfl⟩ | h | ⟨rfl, e, rfl, h⟩ | ⟨rfl, e2, e1, rfl, h⟩ | ⟨rfl, _, _, rfl, -⟩ |
    ⟨rfl, _, _, _, _, _, rfl, -⟩
  · obtain ⟨x', y', rfl, rfl, h'⟩ := stmtEdges_b he
    refine .base (fastGraph_iff.2 ⟨r, args, h, h', .inr ⟨?_, ?_⟩⟩)
    · rintro e rfl; exact generated_of_occurs hx
    · rintro e rfl; exact generated_of_occurs hy
  · cases h <;>
      simp only [stmtEdges, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at he
    case g7 | g8 | h8 | g13 =>
      rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
      · exact .new (by intro x'; cases x' <;> simp [Node.map]) nofun
      · exact .dead (.ends _)
    case i7 => obtain ⟨rfl, rfl, rfl⟩ := he; exact .dead (.inv _)
    case s8 | n8 =>
      rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ |
        ⟨rfl, rfl, rfl⟩
      all_goals first
        | exact .dead (.ends _)
        | exact .dead (.inv _)
        | exact .new (by intro x'; cases x' <;> simp [Node.map]) nofun
    case g9 h _ | g10 h _ =>
      rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
      · exact starts h (generated_of_occurs hy) (by simp [stmtEdges])
      · exact .dead (.ends _)
    case g5 =>
      rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
      · exact .dead (.gen _ _)
      · exact .dead (.ends _)
    case u5 =>
      rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
      · exact .dead (.use _ _)
      · exact .dead (.ends _)
      · exact .dead (.use _ _)
      · exact .dead (.inv _)
    case i6 => obtain ⟨rfl, rfl, rfl⟩ := he; exact .dead (.ends _)
    all_goals
      rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ <;>
        first | exact .dead (.ends _) | exact .dead (.inv _)
  · simp only [stmtEdges, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at he
    obtain ⟨rfl, rfl, rfl⟩ := he; exact .dead (.inv _)
  · simp only [stmtEdges, List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at he
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
    · exact .reach (x' := .gen e1) (y' := .gen e2) (reach_spec h) nofun
    · exact .dead (.inv _)
  · simp [stmtEdges] at he
  · simp [stmtEdges] at he

/-- **If the fast graph has no strict edge on a cycle, the saturated model has none.** -/
theorem acyclic_saturation (h : ¬ (fastGraph B).StrictCycle) :
    ¬ (saturation B).collapsed.StrictCycle := by
  rintro ⟨x, y, h1, h2⟩
  have E := saturation_edge h1
  obtain ⟨x', rfl, hx⟩ := E.2.2 rfl
  obtain ⟨y', rfl, -, hs⟩ | ⟨-, hs⟩ := E.1 x' rfl
  · have : ∀ {z}, (saturation B).collapsed.Reach (y'.map .b) z →
        (∃ z', z = Node.map .b z' ∧ (fastGraph B).Reach y' z') ∨ Dead z := by
      intro z hz
      induction hz with
      | refl => exact .inl ⟨y', rfl, .refl _⟩
      | tail _ hs ih =>
        have E := saturation_edge hs
        rcases ih with ⟨w, rfl, hw⟩ | hd
        · rcases E.1 w rfl with ⟨z', rfl, hz, -⟩ | ⟨hd, -⟩
          · exact .inl ⟨z', rfl, hw.trans hz⟩
          · exact .inr hd
        · exact .inr (E.2.1 hd)
    rcases this h2 with ⟨z', hz, hr⟩ | hd
    · cases Node.map_b_inj hz
      exact h ⟨x', y', hs rfl, hr⟩
    · exact hx hd
  · cases hs

/-! ## From the fast graph to every model -/

section
variable {D : Type} [DecidableEq D] {M : Model D} {b : Bool} {f : Term → D}

omit [DecidableEq D] in
/-- `generated` is right: these entities have a generation in every model. -/
theorem occurs_generated (hS : M.Sat b) (hf : M.Morph f B) {e : Term}
    (h : e ∈ generated B) : M.Occurs (.gen (f e)) := by
  have X := hS.shallow
  rcases mem_generated.1 h with h | ⟨⟨r, args, A⟩, hs, h⟩
  · have ent : ∀ {e}, Declared B e → M.stmt .entity [f e] := by
      rintro e ⟨e0, ⟨A, h0⟩, h⟩
      replace h0 := hf.stmt _ h0
      rcases h with rfl | hp
      · exact h0
      · induction hp with
        | one h => obtain ⟨A, h⟩ := h; exact (X.i21 h0 (hf.stmt _ h)).1
        | step h _ ih => obtain ⟨A, h⟩ := h; exact (X.i21 (ih h0) (hf.stmt _ h)).1
    obtain ⟨_, _, _, _, _, _, -, hg, -⟩ := X.i7 (ent h)
    exact ⟨_, _, _, hg⟩
  · have st := hf.stmt _ hs
    unfold generates at h
    split at h
    all_goals
      rename_i heq
      try cases heq
      simp only [List.mem_cons, List.not_mem_nil, or_false] at h
    all_goals
      subst h
      simp only [List.map_cons, List.map_nil] at st
    · exact ⟨_, _, _, st⟩
    · obtain ⟨_, _, -, hg⟩ := X.i9 st; exact ⟨_, _, _, hg⟩
    · obtain ⟨_, _, -, hg⟩ := X.i10 st; exact ⟨_, _, _, hg⟩
    · obtain ⟨_, _, _, _, _, -, hg, -⟩ := X.i13 st; exact ⟨_, _, _, hg⟩

/-- `x` stands for a node reached from `m`: itself, or, for an entity that may have no generation, a
generated entity that it specializes. -/
def Near (M : Model D) (f : Term → D) (m : Node D) : Node Term → Prop
  | .gen e => ∃ e0, M.collapsed.Reach m (.gen e0) ∧ M.Occurs (.gen e0) ∧
      (f e = e0 ∨ M.stmt .specializationOf [f e, e0])
  | .start a => M.collapsed.Reach m (.start (f a)) ∧ M.Occurs (.start (f a))
  | .use u => M.collapsed.Reach m (.use (f u)) ∧ M.Occurs (.use (f u))
  | .inv _ | .ends _ => True

omit [DecidableEq D] in
theorem Near.settle [DecidableEq D] {m : Node D} {e : Term} (h : Near M f m (.gen e))
    (ho : M.Occurs (.gen (f e))) : M.collapsed.Reach m (.gen (f e)) := by
  obtain ⟨e0, h1, h2, rfl | h3⟩ := h
  · exact h1
  · exact h1.tail (s := false) ⟨⟨_, _, h3, by simp [stmtEdges]⟩, h2, ho⟩

/-- **If the fast graph has a strict edge on a cycle, so has every model.** -/
theorem cycle_of_fast (hS : M.Sat b) (hf : M.Morph f B)
    (hn : ∀ args, B.In .wasDerivedFrom args → ∀ x ∈ args, f x = M.ph → x = .ph)
    (h : (fastGraph B).StrictCycle) : M.collapsed.StrictCycle := by
  have X := hS.shallow
  obtain ⟨x, y, h1, h2⟩ := h
  -- an edge between nodes that occur
  have edge : ∀ {r args n m s}, B.In r args → (n, m, s) ∈ stmtEdges .ph r args →
      M.Occurs (n.map f) → M.Occurs (m.map f) → M.collapsed (n.map f) (m.map f) s := by
    rintro r args n m s ⟨A, h⟩ he h1 h2
    refine ⟨⟨r, args.map f, hf.stmt _ h, ?_⟩, h1, h2⟩
    rw [stmtEdges_map (p := .ph)]
    · exact List.mem_map.2 ⟨_, he, rfl⟩
    · rintro rfl x hx
      exact ⟨hn _ ⟨A, h⟩ x hx, by rintro rfl; exact hf.ph⟩
  have gen : ∀ {e}, e ∈ generated B → M.Occurs (.gen (f e)) := occurs_generated hS hf
  have step : ∀ {m x y s}, fastGraph B x y s → Near M f m x → Near M f m y := by
    intro m x y s h hx
    obtain ⟨r, args, hr, he, hk⟩ := fastGraph_iff.1 h
    by_cases hys : (∃ e, y = .inv e) ∨ ∃ a, y = .ends a
    · rcases hys with ⟨_, rfl⟩ | ⟨_, rfl⟩ <;> trivial
    have hxs : ¬ ((∃ e, x = .inv e) ∨ ∃ a, x = .ends a) := fun h => hys (.inl (sink_closed he h))
    rcases hk with rfl | ⟨k1, k2⟩
    · -- a specialization
      obtain ⟨A, hr⟩ := hr
      have st := hf.stmt _ hr
      unfold stmtEdges at he
      split at he <;> try contradiction
      · simp only [List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at he
        rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
        · obtain ⟨e0, h1, h2, rfl | h3⟩ := hx
          · exact ⟨_, h1, h2, .inr st⟩
          · exact ⟨_, h1, h2, .inr (X.i19 st h3)⟩
        · trivial
    · have hx' : M.collapsed.Reach m (x.map f) ∧ M.Occurs (x.map f) := by
        cases x with
        | gen e => exact ⟨hx.settle (gen (k1 _ rfl)), gen (k1 _ rfl)⟩
        | start a => exact hx
        | use u => exact hx
        | inv e => exact absurd (.inl ⟨_, rfl⟩) hxs
        | ends a => exact absurd (.inr ⟨_, rfl⟩) hxs
      have hy : M.Occurs (y.map f) := by
        cases y with
        | gen e => exact gen (k2 _ rfl)
        | inv e => exact absurd (.inl ⟨_, rfl⟩) hys
        | ends a => exact absurd (.inr ⟨_, rfl⟩) hys
        | _ =>
          obtain ⟨A, hr⟩ := hr
          have st := hf.stmt _ hr
          unfold stmtEdges at he
          split at he
          case h_9 => split at he <;> simp at he
          all_goals simp at he
          all_goals simp only [List.map_cons, List.map_nil] at st
          all_goals first
            | (obtain ⟨_, rfl, _⟩ := he; exact ⟨_, _, _, _, st⟩)
            | (rcases he with ⟨_, rfl, _⟩ | ⟨_, rfl, _⟩ <;> exact ⟨_, rfl, _, _, _, st⟩)
      have := hx'.1.tail (edge hr he hx'.2 hy)
      cases y with
      | gen e => exact ⟨_, this, hy, .inl rfl⟩
      | start a => exact ⟨this, hy⟩
      | use u => exact ⟨this, hy⟩
      | inv e => trivial
      | ends a => trivial
  obtain ⟨r, args, hr, he, hk⟩ := fastGraph_iff.1 h1
  obtain ⟨_, e2, e1, _, _, _, rfl, -, rfl, rfl⟩ := strict_gen he
  rcases hk with hk | ⟨k1, k2⟩
  · cases hk
  have o1 := gen (k1 _ rfl)
  have o2 := gen (k2 _ rfl)
  have near : ∀ {z}, (fastGraph B).Reach (.gen e2) z → Near M f (.gen (f e2)) z := by
    intro z hz
    induction hz with
    | refl => exact ⟨_, .refl _, o2, .inl rfl⟩
    | tail _ hs ih => exact step hs ih
  exact ⟨_, _, edge hr he o1 o2, (near h2).settle o1⟩

end

end Prov
