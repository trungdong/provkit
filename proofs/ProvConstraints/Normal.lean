import ProvConstraints.Model

/-!
# A normal form is a model of the rules, and checks transfer along homomorphisms
-/

namespace Prov

variable {D : Type}

/-! ## The bound on variables -/

theorem foldr_max_le {α : Type} (f : α → Nat) {l : List α} {x : α} (h : x ∈ l) :
    f x ≤ l.foldr (fun t m => max (f t) m) 0 := by
  induction l with
  | nil => simp at h
  | cons a l ih =>
    simp only [List.foldr_cons]
    rcases List.mem_cons.1 h with rfl | h
    · omega
    · have := ih h; omega

theorem lt_bound {I : Inst} {n : Nat} (h : I.Has (.var n)) : n < I.bound := by
  obtain ⟨s, hs, hn⟩ := h
  have h1 := foldr_max_le Term.bound hn
  have h2 := foldr_max_le (fun s : Stmt => s.args.foldr (fun t m => max t.bound m) 0) hs
  simp only [Inst.bound, Term.bound] at *
  omega

theorem idxOf_inj {l : List String} {x y : String} (hx : x ∈ l) (hy : y ∈ l)
    (h : l.idxOf x = l.idxOf y) : x = y := by
  induction l with
  | nil => simp at hx
  | cons a l ih =>
    simp only [List.idxOf_cons, cond_eq_if, beq_iff_eq] at h
    by_cases h1 : a = x <;> by_cases h2 : a = y
    · exact h1.symm.trans h2
    · rw [if_pos h1, if_neg h2] at h; omega
    · rw [if_neg h1, if_pos h2] at h; omega
    · rw [if_neg h1, if_neg h2, Nat.add_right_cancel_iff] at h
      exact ih (by simpa [Ne.symm h1] using hx) (by simpa [Ne.symm h2] using hy) h

/-- There are always fresh variables. -/
theorem exists_fresh (r : Inference) (I : Inst) (θ : String → Term) :
    ∃ θ', r.FreshExtension I θ θ' := by
  classical
  let f : String → Nat := fun x => I.bound + (patVars r.concl).idxOf x
  refine ⟨fun x => if x ∈ patVars r.hyps then θ x else .var (f x), ?_, f, ?_, ?_⟩
  · intro x hx; simp [hx]
  · intro x _ hx
    refine ⟨by simp [hx], fun h => ?_⟩
    have := lt_bound h
    simp only [f] at this; omega
  · intro x hx _ y hy _ h
    have h' : (patVars r.concl).idxOf x = (patVars r.concl).idxOf y := by simp only [f] at h; omega
    exact idxOf_inj hx hy h'

/-! ## The model of an instance -/

/-- The instance itself as a model. -/
def modelOf (N : Inst) : Model Term where
  stmt r args := ∃ s ∈ N, s.rel = r ∧ s.args = args
  attr r args a := ∃ s ∈ N, s.rel = r ∧ s.args = args ∧ a ∈ s.attrs
  const := .const
  ph := .ph
  const_inj h := by cases h; rfl
  const_ne_ph h := by cases h

theorem eval_eq_inst (θ : String → Term) (p : PTerm) : PTerm.eval .ph θ p = PTerm.inst θ p := by
  cases p <;> rfl

theorem holds_modelOf {N : Inst} {p : Pat} {θ : String → Term} {A : Attr → Prop} :
    (modelOf N).Holds p θ A ↔ (modelOf N).stmt p.rel (p.args.map (PTerm.inst θ)) ∧
      match p.attrs with
      | .any => True
      | .none => True
      | .attrs => ∀ a, A a → (modelOf N).attr p.rel (p.args.map (PTerm.inst θ)) a
      | .has x => (modelOf N).attr p.rel (p.args.map (PTerm.inst θ)) x := by
  have : PTerm.eval (modelOf N).ph θ = PTerm.inst θ := funext (eval_eq_inst θ)
  rw [Model.Holds, this]
  cases p.attrs <;> rfl

/-- Rules without a carried attribute list fire in the instance exactly when they fire in its
model. -/
theorem fires_modelOf {N : Inst} {nonPh hyps θ} {A : Attr → Prop}
    (hc : ∀ p ∈ hyps, p.attrs ≠ .attrs) (h : (modelOf N).Fires nonPh hyps θ A) :
    Fires N nonPh hyps θ [] := by
  refine ⟨h.1, fun p hp => ?_⟩
  have h' := holds_modelOf.1 (h.2 p hp)
  cases hpa : p.attrs with
  | attrs => exact absurd hpa (hc p hp)
  | any => obtain ⟨⟨s, hs, hr, ha⟩, -⟩ := h'; exact ⟨s, hs, hr, ha, by rw [hpa]; trivial⟩
  | none => obtain ⟨⟨s, hs, hr, ha⟩, -⟩ := h'; exact ⟨s, hs, hr, ha, by rw [hpa]; trivial⟩
  | has x =>
    rw [hpa] at h'
    obtain ⟨-, s, hs, hr, ha, hx⟩ := h'
    exact ⟨s, hs, hr, ha, by rw [hpa]; exact hx⟩

/-! ## A normal form is a model -/

/-- `N` is a normal form: nothing applies and nothing fails. -/
def Normal (N : Inst) : Prop := (∀ J, ¬ Step N J) ∧ ¬ Fails N

theorem exists_perm {N : Inst} {s t : Stmt} (hs : s ∈ N) (ht : t ∈ N) (hne : s ≠ t) :
    ∃ N', N.Perm (s :: t :: N') := by
  have h1 := List.perm_cons_erase hs
  have h2 : t ∈ N.erase s := (List.mem_erase_of_ne (Ne.symm hne)).2 ht
  exact ⟨_, h1.trans ((List.perm_cons_erase h2).cons s)⟩

/-- In a normal form one identifier has one statement of each relation. -/
theorem normal_key {N : Inst} (hN : Normal N) {r : Rel} (hr : r ∈ Spec.keyRelations) {id as bs}
    {s t : Stmt} (hs : s ∈ N) (ht : t ∈ N) (rs : s.rel = r) (rt : t.rel = r)
    (as' : s.args = id :: as) (bs' : t.args = id :: bs) : s = t := by
  apply Classical.byContradiction
  intro hne
  obtain ⟨N', hp⟩ := exists_perm hs ht hne
  obtain ⟨r1, a1, A⟩ := s
  obtain ⟨r2, a2, B⟩ := t
  simp only at rs rt as' bs'
  subst rs rt as' bs'
  cases h : unifyAll ((id :: as).zip (id :: bs)) with
  | none => exact hN.2 (.merge _ hr id as bs A B N' hp h)
  | some S => exact hN.1 _ (.merge _ hr id as bs A B N' hp S h)

/-- The rules that carry attributes have one hypothesis with `attrs`, of a keyed relation, and no
existential variable. -/
theorem attrs_rules : ∀ r ∈ Spec.inferences, (∀ p ∈ r.hyps, p.attrs ≠ .attrs) ∧
      (∀ c ∈ r.concl, c.attrs ≠ .attrs) ∨
    ∃ p, r.hyps.filter (fun p => p.attrs = .attrs) = [p] ∧ p.rel ∈ Spec.keyRelations ∧
      p.args ≠ [] := by
  intro r hr
  simp only [Spec.inferences, Spec.inference15, List.mem_append, List.mem_cons, List.not_mem_nil,
    or_false] at hr
  rcases hr with (hr | hr) | hr <;> rcases hr with rfl | hr <;>
    first
    | (left; decide)
    | (right; exact ⟨_, rfl, by decide, by decide⟩)
    | skip
  all_goals repeat' (rcases hr with rfl | hr)
  all_goals first
    | (subst hr; first | (left; decide) | (right; exact ⟨_, rfl, by decide, by decide⟩))
    | (left; decide)
    | (right; exact ⟨_, rfl, by decide, by decide⟩)

/-- A rule firing in the model of a normal form fires in the normal form, with a list of attributes
that contains those of the model. -/
theorem fires_normal {N : Inst} (hN : Normal N) {r : Inference} (hr : r ∈ Spec.inferences) {θ}
    {A : Attr → Prop} (h : (modelOf N).Fires r.nonPh r.hyps θ A) :
    ∃ A' : List Attr, Fires N r.nonPh r.hyps θ A' ∧ ∀ c ∈ r.concl, c.attrs = .attrs →
      ∀ a, A a → a ∈ A' := by
  rcases attrs_rules r hr with ⟨h1, h2⟩ | ⟨p, hp, hk, hne⟩
  · exact ⟨[], fires_modelOf h1 h, fun c hc he => absurd he (h2 c hc)⟩
  · have hmem : ∀ q ∈ r.hyps, q.attrs = .attrs → q = p := by
      intro q hq he
      have : q ∈ r.hyps.filter (fun p => p.attrs = .attrs) := by simp [hq, he]
      rw [hp] at this; simpa using this
    have hpm : p ∈ r.hyps ∧ p.attrs = .attrs := by
      have : p ∈ r.hyps.filter (fun p => p.attrs = .attrs) := by rw [hp]; simp
      simpa using this
    obtain ⟨⟨s, hs, hsr, hsA⟩, hatt⟩ := holds_modelOf.1 (h.2 p hpm.1)
    rw [hpm.2] at hatt; simp only at hatt
    refine ⟨s.attrs, ⟨h.1, fun q hq => ?_⟩, fun _ _ _ a ha => ?_⟩
    · have hq' := holds_modelOf.1 (h.2 q hq)
      cases hqa : q.attrs with
      | attrs => rw [hmem q hq hqa]; exact ⟨s, hs, hsr, hsA, by rw [hpm.2]⟩
      | any => obtain ⟨⟨s, hs, hr, ha⟩, -⟩ := hq'; exact ⟨s, hs, hr, ha, by rw [hqa]; trivial⟩
      | none => obtain ⟨⟨s, hs, hr, ha⟩, -⟩ := hq'; exact ⟨s, hs, hr, ha, by rw [hqa]; trivial⟩
      | has x =>
        rw [hqa] at hq'
        obtain ⟨-, s, hs, hr, ha, hx⟩ := hq'
        exact ⟨s, hs, hr, ha, by rw [hqa]; exact hx⟩
    · obtain ⟨t, ht, htr, hta, hat⟩ := hatt a ha
      cases hargs : p.args with
      | nil => exact absurd hargs hne
      | cons i as =>
        rw [hargs] at hsA hta
        rw [normal_key hN hk hs ht hsr htr hsA hta]
        exact hat

/-- **A normal form satisfies every inference, uniqueness constraint and key.** -/
theorem normal_sat {N : Inst} (hN : Normal N) : (modelOf N).Sat false where
  inferences r hr θ A h := by
    obtain ⟨A', hf, hA⟩ := fires_normal hN hr h
    have hc : r.ConclusionHolds N θ A' := by
      apply Classical.byContradiction
      intro hn
      obtain ⟨θ', hθ'⟩ := exists_fresh r N θ
      exact hN.1 _ (.infer r hr θ θ' A' hf hn hθ')
    obtain ⟨θ', h1, h2⟩ := hc
    refine ⟨θ', h1, by simp, fun c hc => holds_modelOf.2 ?_⟩
    obtain ⟨s, hs, hsr, hsA, hat⟩ := h2 c hc
    refine ⟨⟨s, hs, hsr, hsA⟩, ?_⟩
    cases hca : c.attrs with
    | any => trivial
    | none => trivial
    | attrs => exact fun a ha => ⟨s, hs, hsr, hsA, hat hca a (hA c hc hca a ha)⟩
    | has x =>
      have : ∀ r ∈ Spec.inferences, ∀ c ∈ r.concl, ∀ x ∈ [emptyCollection, revision],
        c.attrs ≠ .has x := by decide
      have h3 : ∀ r ∈ Spec.inferences, ∀ c ∈ r.concl, c.attrs = .any ∨ c.attrs = .none ∨ c.attrs = .attrs := by
        decide
      rcases h3 r hr c hc with h | h | h <;> rw [h] at hca <;> cases hca
  uniqueness r hr θ A h := by
    have hc : ∀ r ∈ Spec.uniqueness, ∀ p ∈ r.hyps, p.attrs ≠ .attrs := by decide
    have hf := fires_modelOf (hc r hr) h
    apply Classical.byContradiction
    intro hne
    cases h : unify (θ r.left) (θ r.right) with
    | none => exact hN.2 (.unique r hr θ [] hf h)
    | some S => exact hN.1 _ (.unique r hr θ [] hf hne S h)
  keys r hr id as bs h1 h2 := by
    obtain ⟨s, hs, rs, as'⟩ := h1
    obtain ⟨t, ht, rt, bs'⟩ := h2
    have := normal_key hN hr hs ht rs rt as' bs'
    subst this
    rw [as'] at bs'; cases bs'; rfl

/-! ## Checks on models -/

def Model.eventGraph (M : Model D) : Graph D := fun x y s =>
  ∃ r ∈ Spec.orderings, ∃ θ A, M.Fires r.nonPh r.hyps θ A ∧
    θ r.first = x ∧ θ r.second = y ∧ r.strict = s

def Model.TypeOf (M : Model D) (x : D) (T : PType) : Prop :=
  ∃ r ∈ Spec.constraint50, ∃ θ A, M.Fires r.nonPh [r.hyp] θ A ∧ ∃ c ∈ r.concl, θ c.1 = x ∧ c.2 = T

def Model.Identifies (M : Model D) (r : Rel) (id : D) : Prop := ∃ as, M.stmt r (id :: as)

/-- The checks of section 7.1 on a model. -/
structure Model.Passes (M : Model D) : Prop where
  ordering : ¬ M.eventGraph.StrictCycle
  derivation : ∀ r ∈ Spec.constraint51, ∀ θ A, ¬ M.Fires r.nonPh r.hyps θ A
  specialization : ∀ θ A, ¬ M.Fires Spec.constraint52.nonPh Spec.constraint52.hyps θ A
  properties : ∀ r ∈ Spec.constraint53, ∀ s ∈ Spec.constraint53, r ≠ s →
    ∀ id, ¬ (M.Identifies r id ∧ M.Identifies s id)
  objects : ∀ p ∈ Spec.constraint54.1, ∀ r ∈ Spec.constraint54.2,
    ∀ id, ¬ (M.Identifies p id ∧ M.Identifies r id)
  disjoint : ∀ id, ¬ (M.TypeOf id .entity ∧ M.TypeOf id .activity)
  membership : ∀ c e, M.stmt .hadMember [c, e] → ¬ M.TypeOf c .emptyCollection

theorem Graph.Reach.map {α β : Type} {G : Graph α} {H : Graph β} (f : α → β)
    (h : ∀ x y s, G x y s → H (f x) (f y) s) {x y : α} (hr : G.Reach x y) :
    H.Reach (f x) (f y) := by
  induction hr with
  | refl => exact .refl _
  | tail _ hs ih => exact ih.tail (h _ _ _ hs)

theorem Graph.StrictCycle.map {α β : Type} {G : Graph α} {H : Graph β} (f : α → β)
    (h : ∀ x y s, G x y s → H (f x) (f y) s) (hc : G.StrictCycle) : H.StrictCycle := by
  obtain ⟨x, y, h1, h2⟩ := hc
  exact ⟨f x, f y, h _ _ _ h1, h2.map f h⟩

theorem typeOf_morph {M : Model D} {g : Term → D} {N : Inst} (hg : M.Morph g N) (hn : M.NonPh g N)
    {x : Term} {T : PType} (h : TypeOf N x T) : M.TypeOf (g x) T := by
  obtain ⟨r, hr, θ, A, hf, c, hc, rfl, rfl⟩ := h
  have hcl : ∀ r ∈ Spec.constraint50, ∀ x ∈ r.nonPh, x ∈ patVars [r.hyp] := by decide
  exact ⟨r, hr, _, _, fires_morph hf hg hn (hcl r hr), c, hc, rfl, rfl⟩

theorem identifies_morph {M : Model D} {g : Term → D} {N : Inst} (hg : M.Morph g N) {r : Rel}
    {id : Term} (h : Identifies N r id) : M.Identifies r (g id) := by
  obtain ⟨s, hs, rfl, hi⟩ := h
  have := hg.stmt s hs
  cases ha : s.args with
  | nil => rw [ha] at hi; simp at hi
  | cons i as => rw [ha] at hi this; simp at hi; subst hi; exact ⟨_, this⟩

/-- **A violation found in the normal form is a violation in every model it maps into.** -/
theorem checks_of_passes {M : Model D} {g : Term → D} {N : Inst} (hg : M.Morph g N)
    (hn : M.NonPh g N) (h : M.Passes) : ChecksPass N where
  ordering hc := by
    have hcl : ∀ r ∈ Spec.orderings, ∀ x ∈ r.nonPh, x ∈ patVars r.hyps := by decide
    refine h.ordering (hc.map g ?_)
    rintro x y s ⟨r, hr, θ, A, hf, rfl, rfl, rfl⟩
    exact ⟨r, hr, _, _, fires_morph hf hg hn (hcl r hr), rfl, rfl, rfl⟩
  derivation r hr θ A hf := by
    have hcl : ∀ r ∈ Spec.constraint51, ∀ x ∈ r.nonPh, x ∈ patVars r.hyps := by decide
    exact h.derivation r hr _ _ (fires_morph hf hg hn (hcl r hr))
  specialization θ A hf := h.specialization _ _ (fires_morph hf hg hn (by decide))
  properties r hr s hs hne id hi :=
    h.properties r hr s hs hne _ ⟨identifies_morph hg hi.1, identifies_morph hg hi.2⟩
  objects p hp r hr id hi :=
    h.objects p hp r hr _ ⟨identifies_morph hg hi.1, identifies_morph hg hi.2⟩
  disjoint id hi := h.disjoint _ ⟨typeOf_morph hg hn hi.1, typeOf_morph hg hn hi.2⟩
  membership s hs c e hr ha ht := by
    have := hg.stmt s hs
    rw [hr, ha] at this
    exact h.membership _ _ this (typeOf_morph hg hn ht)

theorem typeOf_modelOf {N : Inst} {x : Term} {T : PType} (h : (modelOf N).TypeOf x T) :
    TypeOf N x T := by
  obtain ⟨r, hr, θ, A, hf, c, hc, hx, hT⟩ := h
  have hcl : ∀ r ∈ Spec.constraint50, ∀ p ∈ [r.hyp], p.attrs ≠ .attrs := by decide
  exact ⟨r, hr, θ, [], fires_modelOf (hcl r hr) hf, c, hc, hx, hT⟩

theorem identifies_modelOf {N : Inst} {r : Rel} {id : Term} (h : (modelOf N).Identifies r id) :
    Identifies N r id := by
  obtain ⟨as, s, hs, hr, ha⟩ := h
  exact ⟨s, hs, hr, by rw [ha]; rfl⟩

/-- The checks on a normal form are the checks on its model. -/
theorem passes_modelOf {N : Inst} (h : ChecksPass N) : (modelOf N).Passes where
  ordering hc := by
    have hcl : ∀ r ∈ Spec.orderings, ∀ p ∈ r.hyps, p.attrs ≠ .attrs := by decide
    refine h.ordering (hc.map id ?_)
    rintro x y s ⟨r, hr, θ, A, hf, rfl, rfl, rfl⟩
    exact ⟨r, hr, θ, [], fires_modelOf (hcl r hr) hf, rfl, rfl, rfl⟩
  derivation r hr θ A hf := by
    have hcl : ∀ r ∈ Spec.constraint51, ∀ p ∈ r.hyps, p.attrs ≠ .attrs := by decide
    exact h.derivation r hr θ [] (fires_modelOf (hcl r hr) hf)
  specialization θ A hf := h.specialization θ [] (fires_modelOf (by decide) hf)
  properties r hr s hs hne id hi :=
    h.properties r hr s hs hne id ⟨identifies_modelOf hi.1, identifies_modelOf hi.2⟩
  objects p hp r hr id hi :=
    h.objects p hp r hr id ⟨identifies_modelOf hi.1, identifies_modelOf hi.2⟩
  disjoint id hi := h.disjoint id ⟨typeOf_modelOf hi.1, typeOf_modelOf hi.2⟩
  membership c e hm ht := by
    obtain ⟨s, hs, hr, ha⟩ := hm
    exact h.membership s hs c e hr ha (typeOf_modelOf ht)

end Prov
