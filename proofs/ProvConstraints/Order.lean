import ProvConstraints.Inferences

/-!
# Layer (a): the collapsed graph of a normalized instance

`collapse_iff`: in a normalized instance whose event identifiers are not shared between relations
(constraint 53), the graph of constraints 30 to 49 has a cycle with a strict edge exactly when the
collapsed graph has one. The collapsed graph has one node for all generations of an entity, all
invalidations of an entity, all starts of an activity and all ends of an activity, and at most ten
edges per statement (`stmtEdges_length`).
-/

namespace Prov

variable {D : Type}

/-! ## Paths -/

namespace Graph

variable {α β : Type} {G : Graph α} {H : Graph β}

theorem Reach.trans {x y z : α} (h1 : G.Reach x y) (h2 : G.Reach y z) : G.Reach x z := by
  induction h2 with
  | refl => exact h1
  | tail _ hs ih => exact ih.tail hs

theorem Reach.single {x y : α} {s : Bool} (h : G x y s) : G.Reach x y := (Reach.refl x).tail h

/-- A map that sends edges to paths, and strict edges to strict edges, sends strict cycles to strict
cycles. -/
theorem StrictCycle.transfer (f : α → β) (hw : ∀ x y s, G x y s → H.Reach (f x) (f y))
    (hs : ∀ x y, G x y true → H (f x) (f y) true) (h : G.StrictCycle) : H.StrictCycle := by
  obtain ⟨x, y, h1, h2⟩ := h
  refine ⟨f x, f y, hs x y h1, ?_⟩
  clear h1
  induction h2 with
  | refl => exact .refl _
  | tail _ hs ih => exact ih.trans (hw _ _ _ hs)

end Graph

/-! ## The collapsed graph -/

/-- `x` is one of the events that make up a node. -/
def Model.EventOf (M : Model D) : Node D → D → Prop
  | .gen e, x => ∃ a t, M.stmt .wasGeneratedBy [x, e, a, t]
  | .inv e, x => ∃ a t, M.stmt .wasInvalidatedBy [x, e, a, t]
  | .start a, x => ∃ e b t, M.stmt .wasStartedBy [x, a, e, b, t]
  | .ends a, x => ∃ e b t, M.stmt .wasEndedBy [x, a, e, b, t]
  | .use u, x => x = u ∧ ∃ a e t, M.stmt .used [u, a, e, t]

/-- The node has an event. -/
def Model.Occurs (M : Model D) (n : Node D) : Prop := ∃ x, M.EventOf n x

/-- Constraint 53 for the model. -/
def Model.Disjoint (M : Model D) : Prop :=
  ∀ r ∈ Spec.constraint53, ∀ s ∈ Spec.constraint53, r ≠ s →
    ∀ id, ¬ (M.Identifies r id ∧ M.Identifies s id)

theorem Model.Sat.key {M : Model D} {b : Bool} (h : M.Sat b) {r : Rel} {id : D} {as bs : List D}
    (h1 : M.stmt r (id :: as)) (h2 : M.stmt r (id :: bs)) (hr : r ∈ Spec.keyRelations := by decide) :
    as = bs := h.keys r hr id as bs h1 h2

theorem Model.Sat.shallow {M : Model D} {b : Bool} (h : M.Sat b) : M.Shallow b :=
  inferences_iff.1 h.inferences

theorem Model.Disjoint.elim {M : Model D} (h : M.Disjoint) {r s : Rel} {id : D} {as bs : List D}
    (h1 : M.stmt r (id :: as)) (h2 : M.stmt s (id :: bs)) (hne : r ≠ s := by decide)
    (hr : r ∈ Spec.constraint53 := by decide) (hs : s ∈ Spec.constraint53 := by decide) : False :=
  h r hr s hs hne id ⟨⟨_, h1⟩, ⟨_, h2⟩⟩

/-- An event belongs to one node. -/
theorem eventOf_unique {M : Model D} {b : Bool} (hS : M.Sat b) (hD : M.Disjoint) {n m : Node D}
    {x : D} (h1 : M.EventOf n x) (h2 : M.EventOf m x) : n = m := by
  cases n <;> cases m <;> simp only [Model.EventOf] at h1 h2
  case gen.gen =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    cases hS.key h1 h2; rfl
  case gen.inv =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case gen.start =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case gen.ends =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case gen.use =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨rfl, _, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case inv.gen =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case inv.inv =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    cases hS.key h1 h2; rfl
  case inv.start =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case inv.ends =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case inv.use =>
    obtain ⟨_, _, h1⟩ := h1; obtain ⟨rfl, _, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case start.gen =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case start.inv =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case start.start =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    cases hS.key h1 h2; rfl
  case start.ends =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case start.use =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨rfl, _, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case ends.gen =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case ends.inv =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case ends.start =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case ends.ends =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2
    cases hS.key h1 h2; rfl
  case ends.use =>
    obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨rfl, _, _, _, h2⟩ := h2
    exact (hD.elim h1 h2).elim
  case use.gen =>
    obtain ⟨_, _, h2⟩ := h2; obtain ⟨rfl, _, _, _, h1⟩ := h1
    exact (hD.elim h1 h2).elim
  case use.inv =>
    obtain ⟨_, _, h2⟩ := h2; obtain ⟨rfl, _, _, _, h1⟩ := h1
    exact (hD.elim h1 h2).elim
  case use.start =>
    obtain ⟨_, _, _, h2⟩ := h2; obtain ⟨rfl, _, _, _, h1⟩ := h1
    exact (hD.elim h1 h2).elim
  case use.ends =>
    obtain ⟨_, _, _, h2⟩ := h2; obtain ⟨rfl, _, _, _, h1⟩ := h1
    exact (hD.elim h1 h2).elim
  case use.use => rw [← h1.1, ← h2.1]

section
variable {M : Model D} {x e a b t : D}
theorem evGen (h : M.stmt .wasGeneratedBy [x, e, a, t]) : M.EventOf (.gen e) x := ⟨_, _, h⟩
theorem evInv (h : M.stmt .wasInvalidatedBy [x, e, a, t]) : M.EventOf (.inv e) x := ⟨_, _, h⟩
theorem evStart (h : M.stmt .wasStartedBy [x, a, e, b, t]) : M.EventOf (.start a) x := ⟨_, _, _, h⟩
theorem evEnd (h : M.stmt .wasEndedBy [x, a, e, b, t]) : M.EventOf (.ends a) x := ⟨_, _, _, h⟩
theorem evUse (h : M.stmt .used [x, a, e, t]) : M.EventOf (.use x) x := ⟨rfl, _, _, _, h⟩
end

variable [DecidableEq D]

/-- **The collapsed graph**: the edges `stmtEdges` of every statement, between nodes that have an
event. -/
def Model.collapsed (M : Model D) : Graph (Node D) := fun n m s =>
  (∃ r args, M.stmt r args ∧ (n, m, s) ∈ stmtEdges M.ph r args) ∧ M.Occurs n ∧ M.Occurs m

/-- A constant number of edges per statement. -/
theorem stmtEdges_length {α : Type} [DecidableEq α] (ph : α) (r : Rel) (args : List α) :
    (stmtEdges ph r args).length ≤ 10 := by
  unfold stmtEdges
  split
  all_goals first
    | (simp only [List.length_cons, List.length_nil]; omega)
    | (simp only [List.length_cons]; split <;> simp)

/-! ## From events to nodes -/

/-- An edge of constraints 30 to 49 joins events of nodes that are equal or joined in the collapsed
graph; a strict edge joins events of nodes joined by a strict edge. -/
theorem edge_collapsed {M : Model D} {b : Bool} (hS : M.Sat b) {x y : D} {s : Bool}
    (h : M.Edge x y s) : ∃ n m, M.EventOf n x ∧ M.EventOf m y ∧
      (M.collapsed n m s ∨ (n = m ∧ s = false)) := by
  have E := hS.shallow
  have go : ∀ {n m : Node D} {x y : D} {s : Bool} {r args}, M.EventOf n x → M.EventOf m y →
      M.stmt r args → (n, m, s) ∈ stmtEdges M.ph r args → ∃ n m, M.EventOf n x ∧ M.EventOf m y ∧
      (M.collapsed n m s ∨ (n = m ∧ s = false)) := fun hn hm hr he =>
    ⟨_, _, hn, hm, .inl ⟨⟨_, _, hr, he⟩, ⟨_, hn⟩, ⟨_, hm⟩⟩⟩
  cases h with
  | c30 h0 h1 => exact go (evStart h0) (evEnd h1) h0 (by simp [stmtEdges])
  | c31 h0 h1 => exact ⟨_, _, evStart h0, evStart h1, .inr ⟨rfl, rfl⟩⟩
  | c32 h0 h1 => exact ⟨_, _, evEnd h0, evEnd h1, .inr ⟨rfl, rfl⟩⟩
  | c33_1 h0 h1 => exact go (evStart h0) (evUse h1) h1 (by simp [stmtEdges])
  | c33_2 h0 h1 => exact go (evUse h0) (evEnd h1) h0 (by simp [stmtEdges])
  | c34_1 h0 h1 => exact go (evStart h0) (evGen h1) h1 (by simp [stmtEdges])
  | c34_2 h0 h1 => exact go (evGen h0) (evEnd h1) h0 (by simp [stmtEdges])
  | c35 h0 h1 h2 => exact go (evStart h1) (evEnd h2) h0 (by simp [stmtEdges])
  | c36 h0 h1 => exact go (evGen h0) (evInv h1) h1 (by simp [stmtEdges])
  | c37 h0 h1 => exact go (evGen h0) (evUse h1) h1 (by simp [stmtEdges])
  | c38 h0 h1 => exact go (evUse h0) (evInv h1) h0 (by simp [stmtEdges])
  | c39 h0 h1 => exact ⟨_, _, evGen h0, evGen h1, .inr ⟨rfl, rfl⟩⟩
  | c40 h0 h1 => exact ⟨_, _, evInv h0, evInv h1, .inr ⟨rfl, rfl⟩⟩
  | c41 n0 n1 n2 h0 =>
    obtain ⟨_, _, _, h1, h2⟩ := E.i11 n0 n1 n2 h0
    exact go (evUse h1) (evGen h2) h0 (by simp [stmtEdges, n0, n1, n2])
  | c42 h0 h1 h2 => exact go (evGen h1) (evGen h2) h0 (by simp [stmtEdges])
  | c43_1 h0 h1 => exact go (evGen h0) (evStart h1) h1 (by simp [stmtEdges])
  | c43_2 h0 h1 => exact go (evStart h0) (evInv h1) h0 (by simp [stmtEdges])
  | c44_1 h0 h1 => exact go (evGen h0) (evEnd h1) h1 (by simp [stmtEdges])
  | c44_2 h0 h1 => exact go (evEnd h0) (evInv h1) h0 (by simp [stmtEdges])
  | c45 h0 h1 h2 => exact go (evGen h1) (evGen h2) h0 (by simp [stmtEdges])
  | c46 h0 h1 h2 => exact go (evInv h1) (evInv h2) h0 (by simp [stmtEdges])
  | c47_1 h0 h1 h2 => exact go (evStart h1) (evInv h2) h0 (by simp [stmtEdges])
  | c47_2 h0 h1 h2 => exact go (evGen h1) (evEnd h2) h0 (by simp [stmtEdges])
  | c47_3 h0 h1 h2 => exact go (evStart h1) (evEnd h2) h0 (by simp [stmtEdges])
  | c47_4 h0 h1 h2 => exact go (evStart h1) (evEnd h2) h0 (by simp [stmtEdges])
  | c48_1 h0 h1 h2 => exact go (evGen h1) (evGen h2) h0 (by simp [stmtEdges])
  | c48_2 h0 h1 h2 => exact go (evStart h1) (evGen h2) h0 (by simp [stmtEdges])
  | c49_1 h0 h1 h2 => exact go (evGen h1) (evInv h2) h0 (by simp [stmtEdges])
  | c49_2 h0 h1 h2 => exact go (evStart h1) (evEnd h2) h0 (by simp [stmtEdges])

/-! ## From nodes to events -/

omit [DecidableEq D] in
/-- Two events of one node are simultaneous (31, 32, 39, 40). -/
theorem node_simultaneous {M : Model D} {n : Node D} {x y : D} (h1 : M.EventOf n x)
    (h2 : M.EventOf n y) : Graph.Reach M.Edge x y := by
  cases n <;> simp only [Model.EventOf] at h1 h2
  case gen => obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2; exact .single (.c39 h1 h2)
  case inv => obtain ⟨_, _, h1⟩ := h1; obtain ⟨_, _, h2⟩ := h2; exact .single (.c40 h1 h2)
  case start => obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2; exact .single (.c31 h1 h2)
  case ends => obtain ⟨_, _, _, h1⟩ := h1; obtain ⟨_, _, _, h2⟩ := h2; exact .single (.c32 h1 h2)
  case use => rw [h1.1, h2.1]; exact .refl _

/-- An edge between nodes orders every event of the first before every event of the second. -/
theorem collapsed_edge {M : Model D} {b : Bool} (hS : M.Sat b) {n m : Node D} {s : Bool} {x y : D}
    (h : M.collapsed n m s) (hx : M.EventOf n x) (hy : M.EventOf m y) :
    Graph.Reach M.Edge x y ∧ (s = true → M.Edge x y true) := by
  have E := hS.shallow
  obtain ⟨⟨r, args, hr, he⟩, -, -⟩ := h
  unfold stmtEdges at he
  split at he
  all_goals try (simp only [List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at he)
  · -- entity
    obtain ⟨rfl, rfl, rfl⟩ := he
    obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
    exact ⟨.single (.c36 hx hy), by simp⟩
  · -- activity
    obtain ⟨rfl, rfl, rfl⟩ := he
    obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
    exact ⟨.single (.c30 hx hy), by simp⟩
  · -- wasGeneratedBy
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c34_1 hx hr)).tail (.c39 hr hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c39 hx hr)).tail (.c34_2 hr hy), by simp⟩
  · -- wasInvalidatedBy
    obtain ⟨rfl, rfl, rfl⟩ := he
    obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
    exact ⟨.single (.c36 hx hy), by simp⟩
  · -- used
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨rfl, _⟩ := hy
      exact ⟨.single (.c33_1 hx hr), by simp⟩
    · obtain ⟨rfl, _⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c33_2 hr hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨rfl, _⟩ := hy
      exact ⟨.single (.c37 hx hr), by simp⟩
    · obtain ⟨rfl, _⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c38 hr hy), by simp⟩
  · -- wasStartedBy
    obtain ⟨_, _, _, hg⟩ := E.i9 hr
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c30 hx hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c43_1 hx hr)).tail (.c31 hr hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c31 hx hr)).tail (.c43_2 hr hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c34_1 hx hg)).tail (.c39 hg hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c39 hx hg)).tail (.c34_2 hg hy), by simp⟩
  · -- wasEndedBy
    obtain ⟨_, _, _, hg⟩ := E.i10 hr
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c30 hx hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c44_1 hx hr)).tail (.c32 hr hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c32 hx hr)).tail (.c44_2 hr hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c34_1 hx hg)).tail (.c39 hg hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨(Graph.Reach.single (.c39 hx hg)).tail (.c34_2 hg hy), by simp⟩
  · -- wasInformedBy
    obtain ⟨rfl, rfl, rfl⟩ := he
    obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
    exact ⟨.single (.c35 hr hx hy), by simp⟩
  · -- wasDerivedFrom
    rcases he with ⟨rfl, rfl, rfl⟩ | he
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c42 hr hx hy), fun _ => .c42 hr hx hy⟩
    · split at he
      · rename_i hn
        simp only [List.mem_cons, List.not_mem_nil, or_false, Prod.mk.injEq] at he
        obtain ⟨rfl, rfl, rfl⟩ := he
        obtain ⟨_, _, _, hu, hg⟩ := E.i11 hn.1 hn.2.1 hn.2.2 hr
        obtain ⟨rfl, _⟩ := hx; obtain ⟨_, _, hy⟩ := hy
        exact ⟨(Graph.Reach.single (.c41 hn.1 hn.2.1 hn.2.2 hr)).tail (.c39 hg hy), by simp⟩
      · simp at he
  · -- specializationOf
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c45 hr hx hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c46 hr hx hy), by simp⟩
  · -- wasAttributedTo
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c48_1 hr hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c48_2 hr hx hy), by simp⟩
  · -- wasAssociatedWith
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c47_1 hr hx hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_2 hr hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_3 hr hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_4 hr hx hy), by simp⟩
  · -- actedOnBehalfOf
    obtain ⟨_, _, _, _, _, ha2, ha1⟩ := E.i14 hr
    rcases he with ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ | ⟨rfl, rfl, rfl⟩ |
      ⟨rfl, rfl, rfl⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c49_1 hr hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c49_2 hr hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c47_1 ha2 hx hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_2 ha2 hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_3 ha2 hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_4 ha2 hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, hy⟩ := hy
      exact ⟨.single (.c47_1 ha1 hx hy), by simp⟩
    · obtain ⟨_, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_2 ha1 hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_3 ha1 hx hy), by simp⟩
    · obtain ⟨_, _, _, hx⟩ := hx; obtain ⟨_, _, _, hy⟩ := hy
      exact ⟨.single (.c47_4 ha1 hx hy), by simp⟩

theorem collapsed_reach {M : Model D} {b : Bool} (hS : M.Sat b) {n m : Node D} {x y : D}
    (h : M.collapsed.Reach n m) (hx : M.EventOf n x) (hy : M.EventOf m y) :
    Graph.Reach M.Edge x y := by
  induction h generalizing y with
  | refl => exact node_simultaneous hx hy
  | tail _ hs ih =>
    obtain ⟨z, hz⟩ := hs.2.1
    exact (ih hz).trans (collapsed_edge hS hs hz hy).1

omit [DecidableEq D] in
theorem eventGraph_eq (M : Model D) : M.eventGraph = M.Edge := by
  funext x y s; exact propext edge_iff

/-- Layer (a) for models. -/
theorem Model.collapse_iff {M : Model D} {b : Bool} (hS : M.Sat b) (hD : M.Disjoint) :
    M.eventGraph.StrictCycle ↔ M.collapsed.StrictCycle := by
  rw [eventGraph_eq]
  constructor
  · intro h
    classical
    let f : D → Node D := fun x => if h : ∃ n, M.EventOf n x then h.choose else .gen x
    have hf : ∀ {n x}, M.EventOf n x → f x = n := by
      intro n x hn
      have : ∃ n, M.EventOf n x := ⟨n, hn⟩
      simp only [f, dif_pos this]
      exact eventOf_unique hS hD this.choose_spec hn
    refine h.transfer f ?_ ?_
    · intro x y s hxy
      obtain ⟨n, m, hn, hm, h⟩ := edge_collapsed hS hxy
      rw [hf hn, hf hm]
      rcases h with h | ⟨rfl, _⟩
      · exact .single h
      · exact .refl _
    · intro x y hxy
      obtain ⟨n, m, hn, hm, h⟩ := edge_collapsed hS hxy
      rw [hf hn, hf hm]
      rcases h with h | ⟨_, h⟩
      · exact h
      · cases h
  · rintro ⟨n, m, h1, h2⟩
    obtain ⟨x, hx⟩ := h1.2.1
    obtain ⟨y, hy⟩ := h1.2.2
    exact ⟨x, y, (collapsed_edge hS h1 hx hy).2 rfl, collapsed_reach hS h2 hy hx⟩

theorem eventGraph_modelOf (N : Inst) : (modelOf N).eventGraph = eventGraph N := by
  funext x y s
  have hcl : ∀ r ∈ Spec.orderings, ∀ p ∈ r.hyps, p.attrs ≠ .attrs := by decide
  apply propext
  constructor
  · rintro ⟨r, hr, θ, A, hf, h⟩
    exact ⟨r, hr, θ, [], fires_modelOf (hcl r hr) hf, h⟩
  · rintro ⟨r, hr, θ, A, hf, h⟩
    have hc : ∀ r ∈ Spec.orderings, ∀ x ∈ r.nonPh, x ∈ patVars r.hyps := by decide
    have morph : (modelOf N).Morph id N :=
      { const := fun _ => rfl, ph := rfl,
        stmt := fun s hs => ⟨s, hs, rfl, by simp⟩, attr := fun s hs a ha => ⟨s, hs, rfl, by simp, ha⟩ }
    exact ⟨r, hr, θ, _, fires_morph hf morph (fun _ _ h => h) (hc r hr), h⟩

/-- The collapsed graph of an instance. -/
def collapsedGraph (N : Inst) : Graph (Node Term) := (modelOf N).collapsed

/-- **Layer (a).** Let `N` be a normal form in which no identifier belongs to statements of two
relations of constraint 53. Then the graph of constraints 30 to 49 on the event identifiers of `N`
has a cycle containing a "strictly precedes" edge if and only if the collapsed graph of `N` has one:
a strict edge `n → m` with a path from `m` back to `n`, that is, inside a strongly connected
component. -/
theorem collapse_iff {N : Inst} (hN : Normal N)
    (h53 : ∀ r ∈ Spec.constraint53, ∀ s ∈ Spec.constraint53, r ≠ s →
      ∀ id, ¬ (Identifies N r id ∧ Identifies N s id)) :
    (eventGraph N).StrictCycle ↔ (collapsedGraph N).StrictCycle := by
  rw [← eventGraph_modelOf]
  exact Model.collapse_iff (normal_sat hN) fun r hr s hs hne id h =>
    h53 r hr s hs hne id ⟨identifies_modelOf h.1, identifies_modelOf h.2⟩

end Prov
