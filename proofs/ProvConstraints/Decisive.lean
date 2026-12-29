import ProvConstraints.Main

/-!
# Which ordering constraints decide the verdict

`decisive_iff`: on a normal form that passes constraint 53, the graph of constraints 30 to 49 has a cycle
with a strict edge exactly when the graph of 34 (first part), 42, 43 (first part), 45 and 48 alone has
one. The other ordering constraints state facts about time, but no instance is invalid because of them.
-/

namespace Prov

/-- 34 (first part), 42, 43 (first part), 45, 48. -/
def decisive : List Ordering := [Spec.constraint34_1, Spec.constraint42, Spec.constraint43_1,
  Spec.constraint45, Spec.constraint48_1, Spec.constraint48_2]

/-- The graph of these constraints on the events of a normalized instance. -/
def decisiveGraph (N : Inst) : Graph Term := fun x y s =>
  ∃ r ∈ decisive, ∃ θ A, Fires N r.nonPh r.hyps θ A ∧ θ r.first = x ∧ θ r.second = y ∧ r.strict = s

section
variable {N : Inst}

theorem fires_of_stmts {hyps : List Pat} {θ : String → Term} (hc : ∀ p ∈ hyps, p.attrs = .any)
    (h : ∀ p ∈ hyps, (modelOf N).stmt p.rel (p.args.map (PTerm.inst θ))) : Fires N [] hyps θ [] := by
  refine ⟨by simp, fun p hp => ?_⟩
  obtain ⟨s, hs, e1, e2⟩ := h p hp
  refine ⟨s, hs, e1, e2, ?_⟩
  rw [hc p hp]; trivial

set_option quotPrecheck false in
local notation "T" => (modelOf N).stmt

theorem d34 {s a e b t g e' t' : Term} (h0 : T .wasStartedBy [s, a, e, b, t])
    (h1 : T .wasGeneratedBy [g, e', a, t']) : decisiveGraph N s g false := by
  refine ⟨Spec.constraint34_1, .head _, look [("start", s), ("a", a), ("_e1", e), ("_a1", b), ("_t1", t),
    ("gen", g), ("_e2", e'), ("_t2", t')] .ph, _, fires_of_stmts (by decide) ?_, rfl, rfl, rfl⟩
  intro p hp
  simp only [Spec.constraint34_1, List.mem_cons, List.not_mem_nil, or_false] at hp
  rcases hp with rfl | rfl
  · exact h0
  · exact h1

theorem d42 {i e2 e1 a g u g1 a1 t1 g2 a2 t2 : Term} (h0 : T .wasDerivedFrom [i, e2, e1, a, g, u])
    (h1 : T .wasGeneratedBy [g1, e1, a1, t1]) (h2 : T .wasGeneratedBy [g2, e2, a2, t2]) :
    decisiveGraph N g1 g2 true := by
  refine ⟨Spec.constraint42, .tail _ (.head _), look [("_d", i), ("e2", e2), ("e1", e1), ("_a", a),
    ("_g", g), ("_u", u), ("gen1", g1), ("_a1", a1), ("_t1", t1), ("gen2", g2), ("_a2", a2),
    ("_t2", t2)] .ph, _, fires_of_stmts (by decide) ?_, rfl, rfl, rfl⟩
  intro p hp
  simp only [Spec.constraint42, List.mem_cons, List.not_mem_nil, or_false] at hp
  rcases hp with rfl | rfl | rfl
  · exact h0
  · exact h1
  · exact h2

theorem d43 {g e a t s a' b t' : Term} (h0 : T .wasGeneratedBy [g, e, a, t])
    (h1 : T .wasStartedBy [s, a', e, b, t']) : decisiveGraph N g s false := by
  refine ⟨Spec.constraint43_1, .tail _ (.tail _ (.head _)), look [("gen", g), ("e", e), ("_a1", a),
    ("_t1", t), ("start", s), ("_a", a'), ("_a2", b), ("_t2", t')] .ph, _,
    fires_of_stmts (by decide) ?_, rfl, rfl, rfl⟩
  intro p hp
  simp only [Spec.constraint43_1, List.mem_cons, List.not_mem_nil, or_false] at hp
  rcases hp with rfl | rfl
  · exact h0
  · exact h1

theorem d45 {e2 e1 g1 a1 t1 g2 a2 t2 : Term} (h0 : T .specializationOf [e2, e1])
    (h1 : T .wasGeneratedBy [g1, e1, a1, t1]) (h2 : T .wasGeneratedBy [g2, e2, a2, t2]) :
    decisiveGraph N g1 g2 false := by
  refine ⟨Spec.constraint45, by simp [decisive], look [("e2", e2), ("e1", e1), ("gen1", g1),
    ("_a1", a1), ("_t1", t1), ("gen2", g2), ("_a2", a2), ("_t2", t2)] .ph, _,
    fires_of_stmts (by decide) ?_, rfl, rfl, rfl⟩
  intro p hp
  simp only [Spec.constraint45, List.mem_cons, List.not_mem_nil, or_false] at hp
  rcases hp with rfl | rfl | rfl
  · exact h0
  · exact h1
  · exact h2

theorem d48_1 {i e ag g1 a1 t1 g2 a2 t2 : Term} (h0 : T .wasAttributedTo [i, e, ag])
    (h1 : T .wasGeneratedBy [g1, ag, a1, t1]) (h2 : T .wasGeneratedBy [g2, e, a2, t2]) :
    decisiveGraph N g1 g2 false := by
  refine ⟨Spec.constraint48_1, by simp [decisive], look [("_at", i), ("e", e), ("ag", ag), ("gen1", g1),
    ("_a1", a1), ("_t1", t1), ("gen2", g2), ("_a2", a2), ("_t2", t2)] .ph, _,
    fires_of_stmts (by decide) ?_, rfl, rfl, rfl⟩
  intro p hp
  simp only [Spec.constraint48_1, List.mem_cons, List.not_mem_nil, or_false] at hp
  rcases hp with rfl | rfl | rfl
  · exact h0
  · exact h1
  · exact h2

theorem d48_2 {i e ag s e1 a1 t1 g2 a2 t2 : Term} (h0 : T .wasAttributedTo [i, e, ag])
    (h1 : T .wasStartedBy [s, ag, e1, a1, t1]) (h2 : T .wasGeneratedBy [g2, e, a2, t2]) :
    decisiveGraph N s g2 false := by
  refine ⟨Spec.constraint48_2, by simp [decisive], look [("_at", i), ("e", e), ("ag", ag), ("start1", s),
    ("_e1", e1), ("_a1", a1), ("_t1", t1), ("gen2", g2), ("_a2", a2), ("_t2", t2)] .ph, _,
    fires_of_stmts (by decide) ?_, rfl, rfl, rfl⟩
  intro p hp
  simp only [Spec.constraint48_2, List.mem_cons, List.not_mem_nil, or_false] at hp
  rcases hp with rfl | rfl | rfl
  · exact h0
  · exact h1
  · exact h2

/-- Some event of `n` is reached, along decisive edges, from some generation of `e0`. -/
def Got (N : Inst) (e0 : Term) (n : Node Term) : Prop := ∃ g x, (modelOf N).EventOf (.gen e0) g ∧
  (modelOf N).EventOf n x ∧ (decisiveGraph N).Reach g x

/-- What a path from a generation of `e0` to a node shows. -/
def Good (N : Inst) (e0 : Term) : Node Term → Prop
  | .gen e => Got N e0 (.gen e)
  | .start a => Got N e0 (.start a)
  | .use u => ∃ a e t, (modelOf N).stmt .used [u, a, e, t] ∧ (Got N e0 (.gen e) ∨ Got N e0 (.start a))
  | .inv _ | .ends _ => True

/-- One step of the search. -/
theorem good_step {b : Bool} (hS : (modelOf N).Sat b) (hD : (modelOf N).Disjoint) {e0 x y : Term}
    {s : Bool} (h : (modelOf N).Edge x y s)
    (hx : ∃ n, (modelOf N).EventOf n x ∧ Good N e0 n) : ∃ n, (modelOf N).EventOf n y ∧ Good N e0 n := by
  have X := hS.shallow
  have at' : ∀ {n}, (modelOf N).EventOf n x → Good N e0 n := by
    intro n hn
    obtain ⟨m, hm, h⟩ := hx
    cases eventOf_unique hS hD hn hm; exact h
  have derive : ∀ {i e2 e1 a g u g2 a2 t2}, T .wasDerivedFrom [i, e2, e1, a, g, u] →
      T .wasGeneratedBy [g2, e2, a2, t2] → Got N e0 (.gen e1) → Got N e0 (.gen e2) := by
    rintro i e2 e1 a g u g2 a2 t2 h0 h2 ⟨p, z, h3, ⟨a1, t1, h1⟩, h4⟩
    exact ⟨p, g2, h3, evGen h2, h4.tail (d42 h0 h1 h2)⟩
  cases h with
  | c30 h0 h1 => exact ⟨_, evEnd h1, trivial⟩
  | c31 h0 h1 => exact ⟨_, evStart h1, at' (evStart h0)⟩
  | c32 h0 h1 => exact ⟨_, evEnd h1, trivial⟩
  | c33_1 h0 h1 => exact ⟨_, evUse h1, _, _, _, h1, .inr (at' (evStart h0))⟩
  | c33_2 h0 h1 => exact ⟨_, evEnd h1, trivial⟩
  | c34_1 h0 h1 =>
    obtain ⟨p, z, h3, ⟨_, _, _, h2⟩, h4⟩ := at' (evStart h0)
    exact ⟨_, evGen h1, p, _, h3, evGen h1, h4.tail (d34 h2 h1)⟩
  | c34_2 h0 h1 => exact ⟨_, evEnd h1, trivial⟩
  | c35 h0 h1 h2 => exact ⟨_, evEnd h2, trivial⟩
  | c36 h0 h1 => exact ⟨_, evInv h1, trivial⟩
  | c37 h0 h1 => exact ⟨_, evUse h1, _, _, _, h1, .inl (at' (evGen h0))⟩
  | c38 h0 h1 => exact ⟨_, evInv h1, trivial⟩
  | c39 h0 h1 => exact ⟨_, evGen h1, at' (evGen h0)⟩
  | c40 h0 h1 => exact ⟨_, evInv h1, trivial⟩
  | c41 n0 n1 n2 h0 =>
    obtain ⟨t1, t2, -, h1, h2⟩ := X.i11 n0 n1 n2 h0
    refine ⟨_, evGen h2, ?_⟩
    obtain ⟨_, _, _, h3, h4⟩ := at' (evUse h1)
    cases hS.key h1 h3
    rcases h4 with h4 | ⟨p, z, h5, ⟨_, _, _, h6⟩, h7⟩
    · exact derive h0 h2 h4
    · exact ⟨p, _, h5, evGen h2, h7.tail (d34 h6 h2)⟩
  | c42 h0 h1 h2 => exact ⟨_, evGen h2, derive h0 h2 (at' (evGen h1))⟩
  | c43_1 h0 h1 =>
    obtain ⟨p, z, h3, ⟨_, _, h2⟩, h4⟩ := at' (evGen h0)
    exact ⟨_, evStart h1, p, _, h3, evStart h1, h4.tail (d43 h2 h1)⟩
  | c43_2 h0 h1 => exact ⟨_, evInv h1, trivial⟩
  | c44_1 h0 h1 => exact ⟨_, evEnd h1, trivial⟩
  | c44_2 h0 h1 => exact ⟨_, evInv h1, trivial⟩
  | c45 h0 h1 h2 =>
    obtain ⟨p, z, h3, ⟨_, _, h5⟩, h4⟩ := at' (evGen h1)
    exact ⟨_, evGen h2, p, _, h3, evGen h2, h4.tail (d45 h0 h5 h2)⟩
  | c46 h0 h1 h2 => exact ⟨_, evInv h2, trivial⟩
  | c47_1 h0 h1 h2 => exact ⟨_, evInv h2, trivial⟩
  | c47_2 h0 h1 h2 => exact ⟨_, evEnd h2, trivial⟩
  | c47_3 h0 h1 h2 => exact ⟨_, evEnd h2, trivial⟩
  | c47_4 h0 h1 h2 => exact ⟨_, evEnd h2, trivial⟩
  | c48_1 h0 h1 h2 =>
    obtain ⟨p, z, h3, ⟨_, _, h5⟩, h4⟩ := at' (evGen h1)
    exact ⟨_, evGen h2, p, _, h3, evGen h2, h4.tail (d48_1 h0 h5 h2)⟩
  | c48_2 h0 h1 h2 =>
    obtain ⟨p, z, h3, ⟨_, _, _, h5⟩, h4⟩ := at' (evStart h1)
    exact ⟨_, evGen h2, p, _, h3, evGen h2, h4.tail (d48_2 h0 h5 h2)⟩
  | c49_1 h0 h1 h2 => exact ⟨_, evInv h2, trivial⟩
  | c49_2 h0 h1 h2 => exact ⟨_, evEnd h2, trivial⟩

/-- **The other ordering constraints never decide.** -/
theorem decisive_iff (hN : Normal N)
    (h53 : ∀ r ∈ Spec.constraint53, ∀ s ∈ Spec.constraint53, r ≠ s →
      ∀ id, ¬ (Identifies N r id ∧ Identifies N s id)) :
    (eventGraph N).StrictCycle ↔ (decisiveGraph N).StrictCycle := by
  have hS := normal_sat hN
  have hD : (modelOf N).Disjoint := fun r hr s hs hne id h =>
    h53 r hr s hs hne id ⟨identifies_modelOf h.1, identifies_modelOf h.2⟩
  constructor
  · rw [← eventGraph_modelOf, eventGraph_eq]
    rintro ⟨x, y, h1, h2⟩
    cases h1 with
    | @c42 _ e2 e1 _ _ _ _ _ _ _ _ _ h0 h1 h3 =>
      have : ∀ {z}, Graph.Reach (modelOf N).Edge y z → ∃ n, (modelOf N).EventOf n z ∧ Good N e2 n := by
        intro z hz
        induction hz with
        | refl => exact ⟨_, evGen h3, _, _, evGen h3, evGen h3, .refl _⟩
        | tail _ he ih => exact good_step hS hD he ih
      obtain ⟨n, hn, h⟩ := this h2
      cases eventOf_unique hS hD hn (evGen h1)
      obtain ⟨g, z, ⟨_, _, h4⟩, ⟨_, _, h5⟩, h6⟩ := h
      exact ⟨z, g, d42 h0 h5 h4, h6⟩
  · rintro ⟨x, y, h1, h2⟩
    have sub : ∀ r ∈ decisive, r ∈ Spec.orderings := by
      intro r hr
      simp only [decisive, List.mem_cons, List.not_mem_nil, or_false] at hr
      rcases hr with rfl | rfl | rfl | rfl | rfl | rfl <;> simp [Spec.orderings]
    have go : ∀ {x y s}, decisiveGraph N x y s → eventGraph N x y s :=
      fun ⟨r, hr, h⟩ => ⟨r, sub r hr, h⟩
    refine ⟨x, y, go h1, ?_⟩
    clear h1
    induction h2 with
    | refl => exact .refl _
    | tail _ h ih => exact ih.tail (go h)

end

end Prov
