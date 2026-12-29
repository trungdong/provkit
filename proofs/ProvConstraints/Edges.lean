import ProvConstraints.Normal
import ProvConstraints.Fast

/-!
# The ordering constraints, one constructor each

`Model.Edge` restates `Model.eventGraph` without the rule data, so that proofs can take cases.
`edge_iff` shows that the two are the same.
-/

namespace Prov

variable {D : Type}

/-- The first value listed for a name. -/
def look : List (String × D) → D → String → D
  | [], d, _ => d
  | (y, v) :: l, d, x => if x = y then v else look l d x

/-- `Model.eventGraph` with each constraint spelt out. -/
inductive Model.Edge (M : Model D) : D → D → Bool → Prop
  | c30 {start a e1_ a1_ t1_ en e2_ a2_ t2_ : D} (h0 : M.stmt .wasStartedBy [start, a, e1_, a1_, t1_])
      (h1 : M.stmt .wasEndedBy [en, a, e2_, a2_, t2_]) :
      Edge M start en false
  | c31 {start1 a e1_ a1_ t1_ start2 e2_ a2_ t2_ : D} (h0 : M.stmt .wasStartedBy [start1, a, e1_, a1_, t1_])
      (h1 : M.stmt .wasStartedBy [start2, a, e2_, a2_, t2_]) :
      Edge M start1 start2 false
  | c32 {end1 a e1_ a1_ t1_ end2 e2_ a2_ t2_ : D} (h0 : M.stmt .wasEndedBy [end1, a, e1_, a1_, t1_])
      (h1 : M.stmt .wasEndedBy [end2, a, e2_, a2_, t2_]) :
      Edge M end1 end2 false
  | c33_1 {start a e1_ a1_ t1_ use e2_ t2_ : D} (h0 : M.stmt .wasStartedBy [start, a, e1_, a1_, t1_])
      (h1 : M.stmt .used [use, a, e2_, t2_]) :
      Edge M start use false
  | c33_2 {use a e1_ t1_ en e2_ a2_ t2_ : D} (h0 : M.stmt .used [use, a, e1_, t1_])
      (h1 : M.stmt .wasEndedBy [en, a, e2_, a2_, t2_]) :
      Edge M use en false
  | c34_1 {start a e1_ a1_ t1_ gen e2_ t2_ : D} (h0 : M.stmt .wasStartedBy [start, a, e1_, a1_, t1_])
      (h1 : M.stmt .wasGeneratedBy [gen, e2_, a, t2_]) :
      Edge M start gen false
  | c34_2 {gen e_ a t_ en e1_ a1_ t1_ : D} (h0 : M.stmt .wasGeneratedBy [gen, e_, a, t_])
      (h1 : M.stmt .wasEndedBy [en, a, e1_, a1_, t1_]) :
      Edge M gen en false
  | c35 {id_ a2 a1 start e1_ a1p_ t1_ en e2_ a2p_ t2_ : D} (h0 : M.stmt .wasInformedBy [id_, a2, a1])
      (h1 : M.stmt .wasStartedBy [start, a1, e1_, a1p_, t1_])
      (h2 : M.stmt .wasEndedBy [en, a2, e2_, a2p_, t2_]) :
      Edge M start en false
  | c36 {gen e a1_ t1_ inv a2_ t2_ : D} (h0 : M.stmt .wasGeneratedBy [gen, e, a1_, t1_])
      (h1 : M.stmt .wasInvalidatedBy [inv, e, a2_, t2_]) :
      Edge M gen inv false
  | c37 {gen e a1_ t1_ use a2_ t2_ : D} (h0 : M.stmt .wasGeneratedBy [gen, e, a1_, t1_])
      (h1 : M.stmt .used [use, a2_, e, t2_]) :
      Edge M gen use false
  | c38 {use a1_ e t1_ inv a2_ t2_ : D} (h0 : M.stmt .used [use, a1_, e, t1_])
      (h1 : M.stmt .wasInvalidatedBy [inv, e, a2_, t2_]) :
      Edge M use inv false
  | c39 {gen1 e a1_ t1_ gen2 a2_ t2_ : D} (h0 : M.stmt .wasGeneratedBy [gen1, e, a1_, t1_])
      (h1 : M.stmt .wasGeneratedBy [gen2, e, a2_, t2_]) :
      Edge M gen1 gen2 false
  | c40 {inv1 e a1_ t1_ inv2 a2_ t2_ : D} (h0 : M.stmt .wasInvalidatedBy [inv1, e, a1_, t1_])
      (h1 : M.stmt .wasInvalidatedBy [inv2, e, a2_, t2_]) :
      Edge M inv1 inv2 false
  | c41 {d_ e2_ e1_ a_ gen2 use1 : D} (n0 : a_ ≠ M.ph)
      (n1 : gen2 ≠ M.ph)
      (n2 : use1 ≠ M.ph)
      (h3 : M.stmt .wasDerivedFrom [d_, e2_, e1_, a_, gen2, use1]) :
      Edge M use1 gen2 false
  | c42 {d_ e2 e1 a_ g_ u_ gen1 a1_ t1_ gen2 a2_ t2_ : D} (h0 : M.stmt .wasDerivedFrom [d_, e2, e1, a_, g_, u_])
      (h1 : M.stmt .wasGeneratedBy [gen1, e1, a1_, t1_])
      (h2 : M.stmt .wasGeneratedBy [gen2, e2, a2_, t2_]) :
      Edge M gen1 gen2 true
  | c43_1 {gen e a1_ t1_ start a_ a2_ t2_ : D} (h0 : M.stmt .wasGeneratedBy [gen, e, a1_, t1_])
      (h1 : M.stmt .wasStartedBy [start, a_, e, a2_, t2_]) :
      Edge M gen start false
  | c43_2 {start a_ e a1_ t1_ inv a2_ t2_ : D} (h0 : M.stmt .wasStartedBy [start, a_, e, a1_, t1_])
      (h1 : M.stmt .wasInvalidatedBy [inv, e, a2_, t2_]) :
      Edge M start inv false
  | c44_1 {gen e a1_ t1_ en a_ a2_ t2_ : D} (h0 : M.stmt .wasGeneratedBy [gen, e, a1_, t1_])
      (h1 : M.stmt .wasEndedBy [en, a_, e, a2_, t2_]) :
      Edge M gen en false
  | c44_2 {en a_ e a1_ t1_ inv a2_ t2_ : D} (h0 : M.stmt .wasEndedBy [en, a_, e, a1_, t1_])
      (h1 : M.stmt .wasInvalidatedBy [inv, e, a2_, t2_]) :
      Edge M en inv false
  | c45 {e2 e1 gen1 a1_ t1_ gen2 a2_ t2_ : D} (h0 : M.stmt .specializationOf [e2, e1])
      (h1 : M.stmt .wasGeneratedBy [gen1, e1, a1_, t1_])
      (h2 : M.stmt .wasGeneratedBy [gen2, e2, a2_, t2_]) :
      Edge M gen1 gen2 false
  | c46 {e1 e2 inv1 a1_ t1_ inv2 a2_ t2_ : D} (h0 : M.stmt .specializationOf [e1, e2])
      (h1 : M.stmt .wasInvalidatedBy [inv1, e1, a1_, t1_])
      (h2 : M.stmt .wasInvalidatedBy [inv2, e2, a2_, t2_]) :
      Edge M inv1 inv2 false
  | c47_1 {assoc_ a ag pl_ start1 e1_ a1_ t1_ inv2 a2_ t2_ : D} (h0 : M.stmt .wasAssociatedWith [assoc_, a, ag, pl_])
      (h1 : M.stmt .wasStartedBy [start1, a, e1_, a1_, t1_])
      (h2 : M.stmt .wasInvalidatedBy [inv2, ag, a2_, t2_]) :
      Edge M start1 inv2 false
  | c47_2 {assoc_ a ag pl_ gen1 a1_ t1_ end2 e2_ a2_ t2_ : D} (h0 : M.stmt .wasAssociatedWith [assoc_, a, ag, pl_])
      (h1 : M.stmt .wasGeneratedBy [gen1, ag, a1_, t1_])
      (h2 : M.stmt .wasEndedBy [end2, a, e2_, a2_, t2_]) :
      Edge M gen1 end2 false
  | c47_3 {assoc_ a ag pl_ start1 e1_ a1_ t1_ end2 e2_ a2_ t2_ : D} (h0 : M.stmt .wasAssociatedWith [assoc_, a, ag, pl_])
      (h1 : M.stmt .wasStartedBy [start1, a, e1_, a1_, t1_])
      (h2 : M.stmt .wasEndedBy [end2, ag, e2_, a2_, t2_]) :
      Edge M start1 end2 false
  | c47_4 {assoc_ a ag pl_ start1 e1_ a1_ t1_ end2 e2_ a2_ t2_ : D} (h0 : M.stmt .wasAssociatedWith [assoc_, a, ag, pl_])
      (h1 : M.stmt .wasStartedBy [start1, ag, e1_, a1_, t1_])
      (h2 : M.stmt .wasEndedBy [end2, a, e2_, a2_, t2_]) :
      Edge M start1 end2 false
  | c48_1 {at_ e ag gen1 a1_ t1_ gen2 a2_ t2_ : D} (h0 : M.stmt .wasAttributedTo [at_, e, ag])
      (h1 : M.stmt .wasGeneratedBy [gen1, ag, a1_, t1_])
      (h2 : M.stmt .wasGeneratedBy [gen2, e, a2_, t2_]) :
      Edge M gen1 gen2 false
  | c48_2 {at_ e ag start1 e1_ a1_ t1_ gen2 a2_ t2_ : D} (h0 : M.stmt .wasAttributedTo [at_, e, ag])
      (h1 : M.stmt .wasStartedBy [start1, ag, e1_, a1_, t1_])
      (h2 : M.stmt .wasGeneratedBy [gen2, e, a2_, t2_]) :
      Edge M start1 gen2 false
  | c49_1 {del_ ag2 ag1 a_ gen1 a1_ t1_ inv2 a2_ t2_ : D} (h0 : M.stmt .actedOnBehalfOf [del_, ag2, ag1, a_])
      (h1 : M.stmt .wasGeneratedBy [gen1, ag1, a1_, t1_])
      (h2 : M.stmt .wasInvalidatedBy [inv2, ag2, a2_, t2_]) :
      Edge M gen1 inv2 false
  | c49_2 {del_ ag2 ag1 a_ start1 e1_ a1_ t1_ end2 e2_ a2_ t2_ : D} (h0 : M.stmt .actedOnBehalfOf [del_, ag2, ag1, a_])
      (h1 : M.stmt .wasStartedBy [start1, ag1, e1_, a1_, t1_])
      (h2 : M.stmt .wasEndedBy [end2, ag2, e2_, a2_, t2_]) :
      Edge M start1 end2 false

theorem edge_iff {M : Model D} {x y : D} {s : Bool} : M.eventGraph x y s ↔ M.Edge x y s := by
  constructor
  · rintro ⟨r, hr, θ, A, ⟨hn, hf⟩, rfl, rfl, rfl⟩
    simp only [Spec.orderings, List.mem_cons, List.not_mem_nil, or_false] at hr
    rcases hr with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl
    · exact .c30 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c31 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c32 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c33_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c33_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c34_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c34_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c35 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c36 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c37 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c38 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c39 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c40 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c41 (hn "_a" (by decide)) (hn "gen2" (by decide)) (hn "use1" (by decide)) (hf _ (.head _)).1
    · exact .c42 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c43_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c43_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c44_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c44_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1
    · exact .c45 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c46 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c47_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c47_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c47_3 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c47_4 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c48_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c48_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c49_1 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
    · exact .c49_2 (hf _ (.head _)).1 (hf _ (.tail _ (.head _))).1 (hf _ (.tail _ (.tail _ (.head _)))).1
  · intro h
    cases h with
    | @c30 _ a e1_ a1_ t1_ _ e2_ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint30, by simp [Spec.orderings], look [("start", x), ("a", a), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("end", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint30, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c31 _ a e1_ a1_ t1_ _ e2_ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint31, by simp [Spec.orderings], look [("start1", x), ("a", a), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("start2", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint31, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c32 _ a e1_ a1_ t1_ _ e2_ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint32, by simp [Spec.orderings], look [("end1", x), ("a", a), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("end2", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint32, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c33_1 _ a e1_ a1_ t1_ _ e2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint33_1, by simp [Spec.orderings], look [("start", x), ("a", a), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("use", y), ("_e2", e2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint33_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c33_2 _ a e1_ t1_ _ e2_ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint33_2, by simp [Spec.orderings], look [("use", x), ("a", a), ("_e1", e1_), ("_t1", t1_), ("end", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint33_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c34_1 _ a e1_ a1_ t1_ _ e2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint34_1, by simp [Spec.orderings], look [("start", x), ("a", a), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("gen", y), ("_e2", e2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint34_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c34_2 _ e_ a t_ _ e1_ a1_ t1_ h0 h1 =>
      refine ⟨Spec.constraint34_2, by simp [Spec.orderings], look [("gen", x), ("_e", e_), ("a", a), ("_t", t_), ("end", y), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint34_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c35 id_ a2 a1 _ e1_ a1p_ t1_ _ e2_ a2p_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint35, by simp [Spec.orderings], look [("_id", id_), ("a2", a2), ("a1", a1), ("start", x), ("_e1", e1_), ("_a1'", a1p_), ("_t1", t1_), ("end", y), ("_e2", e2_), ("_a2'", a2p_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint35, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c36 _ e a1_ t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint36, by simp [Spec.orderings], look [("gen", x), ("e", e), ("_a1", a1_), ("_t1", t1_), ("inv", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint36, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c37 _ e a1_ t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint37, by simp [Spec.orderings], look [("gen", x), ("e", e), ("_a1", a1_), ("_t1", t1_), ("use", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint37, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c38 _ a1_ e t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint38, by simp [Spec.orderings], look [("use", x), ("_a1", a1_), ("e", e), ("_t1", t1_), ("inv", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint38, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c39 _ e a1_ t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint39, by simp [Spec.orderings], look [("gen1", x), ("e", e), ("_a1", a1_), ("_t1", t1_), ("gen2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint39, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c40 _ e a1_ t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint40, by simp [Spec.orderings], look [("inv1", x), ("e", e), ("_a1", a1_), ("_t1", t1_), ("inv2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint40, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c41 d_ e2_ e1_ a_ _ _ n0 n1 n2 h3 =>
      refine ⟨Spec.constraint41, by simp [Spec.orderings], look [("_d", d_), ("_e2", e2_), ("_e1", e1_), ("_a", a_), ("gen2", y), ("use1", x)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx
        simp only [Spec.constraint41, List.mem_cons, List.not_mem_nil, or_false] at hx
        rcases hx with rfl | rfl | rfl
        · exact n0
        · exact n1
        · exact n2
      · intro p hp
        simp only [Spec.constraint41, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl
        · exact ⟨h3, trivial⟩
    | @c42 d_ e2 e1 a_ g_ u_ _ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint42, by simp [Spec.orderings], look [("_d", d_), ("e2", e2), ("e1", e1), ("_a", a_), ("_g", g_), ("_u", u_), ("gen1", x), ("_a1", a1_), ("_t1", t1_), ("gen2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint42, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c43_1 _ e a1_ t1_ _ a_ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint43_1, by simp [Spec.orderings], look [("gen", x), ("e", e), ("_a1", a1_), ("_t1", t1_), ("start", y), ("_a", a_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint43_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c43_2 _ a_ e a1_ t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint43_2, by simp [Spec.orderings], look [("start", x), ("_a", a_), ("e", e), ("_a1", a1_), ("_t1", t1_), ("inv", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint43_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c44_1 _ e a1_ t1_ _ a_ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint44_1, by simp [Spec.orderings], look [("gen", x), ("e", e), ("_a1", a1_), ("_t1", t1_), ("end", y), ("_a", a_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint44_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c44_2 _ a_ e a1_ t1_ _ a2_ t2_ h0 h1 =>
      refine ⟨Spec.constraint44_2, by simp [Spec.orderings], look [("end", x), ("_a", a_), ("e", e), ("_a1", a1_), ("_t1", t1_), ("inv", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint44_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
    | @c45 e2 e1 _ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint45, by simp [Spec.orderings], look [("e2", e2), ("e1", e1), ("gen1", x), ("_a1", a1_), ("_t1", t1_), ("gen2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint45, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c46 e1 e2 _ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint46, by simp [Spec.orderings], look [("e1", e1), ("e2", e2), ("inv1", x), ("_a1", a1_), ("_t1", t1_), ("inv2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint46, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c47_1 assoc_ a ag pl_ _ e1_ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint47_1, by simp [Spec.orderings], look [("_assoc", assoc_), ("a", a), ("ag", ag), ("_pl", pl_), ("start1", x), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("inv2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint47_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c47_2 assoc_ a ag pl_ _ a1_ t1_ _ e2_ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint47_2, by simp [Spec.orderings], look [("_assoc", assoc_), ("a", a), ("ag", ag), ("_pl", pl_), ("gen1", x), ("_a1", a1_), ("_t1", t1_), ("end2", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint47_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c47_3 assoc_ a ag pl_ _ e1_ a1_ t1_ _ e2_ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint47_3, by simp [Spec.orderings], look [("_assoc", assoc_), ("a", a), ("ag", ag), ("_pl", pl_), ("start1", x), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("end2", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint47_3, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c47_4 assoc_ a ag pl_ _ e1_ a1_ t1_ _ e2_ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint47_4, by simp [Spec.orderings], look [("_assoc", assoc_), ("a", a), ("ag", ag), ("_pl", pl_), ("start1", x), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("end2", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint47_4, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c48_1 at_ e ag _ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint48_1, by simp [Spec.orderings], look [("_at", at_), ("e", e), ("ag", ag), ("gen1", x), ("_a1", a1_), ("_t1", t1_), ("gen2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint48_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c48_2 at_ e ag _ e1_ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint48_2, by simp [Spec.orderings], look [("_at", at_), ("e", e), ("ag", ag), ("start1", x), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("gen2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint48_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c49_1 del_ ag2 ag1 a_ _ a1_ t1_ _ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint49_1, by simp [Spec.orderings], look [("_del", del_), ("ag2", ag2), ("ag1", ag1), ("_a", a_), ("gen1", x), ("_a1", a1_), ("_t1", t1_), ("inv2", y), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint49_1, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩
    | @c49_2 del_ ag2 ag1 a_ _ e1_ a1_ t1_ _ e2_ a2_ t2_ h0 h1 h2 =>
      refine ⟨Spec.constraint49_2, by simp [Spec.orderings], look [("_del", del_), ("ag2", ag2), ("ag1", ag1), ("_a", a_), ("start1", x), ("_e1", e1_), ("_a1", a1_), ("_t1", t1_), ("end2", y), ("_e2", e2_), ("_a2", a2_), ("_t2", t2_)] M.ph,
        fun _ => False, ⟨?_, ?_⟩, rfl, rfl, rfl⟩
      · intro x hx; cases hx
      · intro p hp
        simp only [Spec.constraint49_2, List.mem_cons, List.not_mem_nil, or_false] at hp
        rcases hp with rfl | rfl | rfl
        · exact ⟨h0, trivial⟩
        · exact ⟨h1, trivial⟩
        · exact ⟨h2, trivial⟩

end Prov
