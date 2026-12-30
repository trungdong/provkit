import ProvConstraints.Spec

/-!
# Models: the tool that connects the normal form with the fast method

A model is a possibly infinite set of ground statements over some type `D`, with every attribute a
separate fact. An instance maps into a model by a homomorphism. The two facts proved here are the
standard ones for the chase: normalization keeps a homomorphism into any model of the rules (and so
cannot fail when there is one), and a normal form is itself a model of the rules.

Nothing in this file is part of the statement of the main theorem.
-/

namespace Prov

structure Model (D : Type) where
  stmt : Rel → List D → Prop
  attr : Rel → List D → Attr → Prop
  const : String → D
  ph : D
  const_inj : ∀ {c d}, const c = const d → c = d
  const_ne_ph : ∀ {c}, const c ≠ ph

variable {D : Type}

def PTerm.eval (ph : D) (θ : String → D) : PTerm → D
  | .v x => θ x
  | .ph => ph

/-- The pattern holds under `θ`, with the attributes `A` for the variable `attrs`. -/
def Model.Holds (M : Model D) (p : Pat) (θ : String → D) (A : Attr → Prop) : Prop :=
  M.stmt p.rel (p.args.map (PTerm.eval M.ph θ)) ∧
    match p.attrs with
    | .any => True
    | .none => True
    | .attrs => ∀ a, A a → M.attr p.rel (p.args.map (PTerm.eval M.ph θ)) a
    | .has x => M.attr p.rel (p.args.map (PTerm.eval M.ph θ)) x

def Model.Fires (M : Model D) (nonPh : List String) (hyps : List Pat) (θ : String → D)
    (A : Attr → Prop) : Prop :=
  (∀ x ∈ nonPh, θ x ≠ M.ph) ∧ ∀ p ∈ hyps, M.Holds p θ A

/-- The inference holds in the model. With `strong`, the existential variables can be chosen
different from the placeholder. -/
def Model.SatInference (M : Model D) (strong : Bool) (r : Inference) : Prop :=
  ∀ θ A, M.Fires r.nonPh r.hyps θ A →
    ∃ θ' : String → D, (∀ x ∈ patVars r.hyps, θ' x = θ x) ∧
      (strong = true → ∀ x ∈ patVars r.concl, x ∉ patVars r.hyps → θ' x ≠ M.ph) ∧
      ∀ c ∈ r.concl, M.Holds c θ' A

def Model.SatUniqueness (M : Model D) (r : Uniqueness) : Prop :=
  ∀ θ A, M.Fires [] r.hyps θ A → θ r.left = θ r.right

def Model.SatKey (M : Model D) (r : Rel) : Prop :=
  ∀ id as bs, M.stmt r (id :: as) → M.stmt r (id :: bs) → as = bs

structure Model.Sat (M : Model D) (strong : Bool) : Prop where
  inferences : ∀ r ∈ Spec.inferences, M.SatInference strong r
  uniqueness : ∀ r ∈ Spec.uniqueness, M.SatUniqueness r
  keys : ∀ r ∈ Spec.keyRelations, M.SatKey r

/-! ## Homomorphisms -/

/-- `g` sends constants and the placeholder to themselves. -/
structure Model.Fixes (M : Model D) (g : Term → D) : Prop where
  const : ∀ c, g (.const c) = M.const c
  ph : g .ph = M.ph

structure Model.Morph (M : Model D) (g : Term → D) (I : Inst) : Prop extends M.Fixes g where
  stmt : ∀ s ∈ I, M.stmt s.rel (s.args.map g)
  attr : ∀ s ∈ I, ∀ a ∈ s.attrs, M.attr s.rel (s.args.map g) a

/-- Terms of `I`. -/
def Inst.Has (I : Inst) (t : Term) : Prop := ∃ s ∈ I, t ∈ s.args

/-- No term of `I` other than the placeholder is sent to the placeholder. -/
def Model.NonPh (M : Model D) (g : Term → D) (I : Inst) : Prop :=
  ∀ t, I.Has t → g t = M.ph → t = .ph

theorem mem_patVars {ps : List Pat} {x : String} :
    x ∈ patVars ps ↔ ∃ p ∈ ps, PTerm.v x ∈ p.args := by
  simp only [patVars, List.mem_flatMap, List.mem_filterMap]
  constructor
  · rintro ⟨p, hp, a, ha, h⟩
    cases a <;> simp at h
    subst h; exact ⟨p, hp, ha⟩
  · rintro ⟨p, hp, h⟩
    exact ⟨p, hp, _, h, rfl⟩

theorem eval_inst {M : Model D} {g : Term → D} (hg : M.Fixes g) (θ : String → Term) (p : PTerm) :
    PTerm.eval M.ph (fun x => g (θ x)) p = g (PTerm.inst θ p) := by
  cases p <;> simp [PTerm.eval, PTerm.inst, hg.ph]

theorem map_eval_inst {M : Model D} {g : Term → D} (hg : M.Fixes g) (θ : String → Term)
    (ps : List PTerm) :
    ps.map (PTerm.eval M.ph fun x => g (θ x)) = (ps.map (PTerm.inst θ)).map g := by
  simp only [List.map_map]
  exact List.map_congr_left fun p _ => eval_inst hg θ p

/-- Rules are closed: a variable that must not be a placeholder occurs in the hypotheses. -/
theorem fires_has {I : Inst} {nonPh hyps θ A} (h : Fires I nonPh hyps θ A) {x : String}
    (hx : x ∈ patVars hyps) : I.Has (θ x) := by
  obtain ⟨p, hp, hx⟩ := mem_patVars.1 hx
  obtain ⟨s, hs, -, ha, -⟩ := h.2 p hp
  exact ⟨s, hs, by rw [ha]; exact List.mem_map.2 ⟨_, hx, rfl⟩⟩

theorem fires_morph {M : Model D} {g : Term → D} {I : Inst} {nonPh hyps θ A}
    (h : Fires I nonPh hyps θ A) (hg : M.Morph g I) (hn : M.NonPh g I)
    (hc : ∀ x ∈ nonPh, x ∈ patVars hyps) :
    M.Fires nonPh hyps (fun x => g (θ x)) (· ∈ A) := by
  refine ⟨fun x hx he => h.1 x hx (hn _ (fires_has h (hc x hx)) he), fun p hp => ?_⟩
  obtain ⟨s, hs, hr, ha, hm⟩ := h.2 p hp
  have h1 := hg.stmt s hs
  have h2 := hg.attr s hs
  rw [Model.Holds, map_eval_inst hg.toFixes, ← ha, ← hr]
  refine ⟨h1, ?_⟩
  cases hpa : p.attrs with
  | any => trivial
  | none => trivial
  | attrs => rw [hpa] at hm; simp only at hm; subst hm; exact h2
  | has x => rw [hpa] at hm; exact h2 x hm

/-! ## Unification -/

theorem Subst.app_id (t : Term) : Subst.id.app t = t := by cases t <;> rfl

theorem Subst.app_comp (T S : Subst) (t : Term) : (T.comp S).app t = T.app (S.app t) := by
  cases t <;> rfl

theorem bind_absorb {g : Term → D} {n : Nat} {u : Term} (h : g (.var n) = g u) (t : Term) :
    g ((Subst.bind n u).app t) = g t := by
  cases t with
  | const c => rfl
  | ph => rfl
  | var m =>
    simp only [Subst.app, Subst.bind]
    split
    · rename_i h'; subst h'; exact h.symm
    · rfl

theorem unify_absorb {g : Term → D} {t u : Term} {S : Subst} (h : unify t u = some S)
    (he : g t = g u) (x : Term) : g (S.app x) = g x := by
  unfold unify at h
  split at h
  · cases h; exact bind_absorb he x
  · cases h; exact bind_absorb he.symm x
  · split at h <;> simp at h; subst h; rw [Subst.app_id]
  · cases h; rw [Subst.app_id]
  · cases h
  · cases h

theorem unify_some {M : Model D} {g : Term → D} (hg : M.Fixes g) {t u : Term} (he : g t = g u) :
    ∃ S, unify t u = some S := by
  unfold unify
  split
  · exact ⟨_, rfl⟩
  · exact ⟨_, rfl⟩
  · rename_i c d
    rw [hg.const, hg.const] at he
    simp [M.const_inj he]
  · exact ⟨_, rfl⟩
  · rw [hg.const, hg.ph] at he; exact absurd he M.const_ne_ph
  · rw [hg.const, hg.ph] at he; exact absurd he.symm M.const_ne_ph

theorem unify_unifies {t u : Term} {S : Subst} (h : unify t u = some S) : S.app t = S.app u := by
  unfold unify at h
  split at h
  · cases h
    cases u with
    | var m => simp only [Subst.app, Subst.bind]; split <;> simp_all
    | _ => simp [Subst.app, Subst.bind]
  · rename_i n _
    cases h
    cases t with
    | var m => simp_all
    | _ => simp [Subst.app, Subst.bind]
  · split at h <;> simp at h; rename_i hcd; rw [hcd]
  · rfl
  · cases h
  · cases h

theorem unifyAll_absorb {g : Term → D} : ∀ {l : List (Term × Term)} {S : Subst},
    unifyAll l = some S → (∀ p ∈ l, g p.1 = g p.2) → ∀ x, g (S.app x) = g x
  | [], S, h, _, x => by simp [unifyAll] at h; subst h; rw [Subst.app_id]
  | (a, b) :: rest, S, h, he, x => by
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        have h3 := unify_absorb h1 (he (a, b) (by simp))
        have h4 := unifyAll_absorb (g := g) h2 (by
          intro p hp
          obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
          simp only [h3]
          exact he q (by simp [hq]))
        rw [Subst.app_comp, h4, h3]
  termination_by l => l.length

theorem unifyAll_some {M : Model D} {g : Term → D} (hg : M.Fixes g) :
    ∀ {l : List (Term × Term)}, (∀ p ∈ l, g p.1 = g p.2) → ∃ S, unifyAll l = some S
  | [], _ => ⟨_, by rw [unifyAll]⟩
  | (a, b) :: rest, he => by
    obtain ⟨S1, h1⟩ := unify_some hg (he (a, b) (by simp))
    have h3 := unify_absorb h1 (he (a, b) (by simp))
    obtain ⟨T, h2⟩ := unifyAll_some hg (l := rest.map fun p => (S1.app p.1, S1.app p.2)) (by
      intro p hp
      obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
      simp only [h3]
      exact he q (by simp [hq]))
    exact ⟨T.comp S1, by rw [unifyAll]; simp only [h1, h2]⟩
  termination_by l => l.length

theorem unifyAll_unifies : ∀ {l : List (Term × Term)} {S : Subst},
    unifyAll l = some S → ∀ p ∈ l, S.app p.1 = S.app p.2
  | [], _, _, p, hp => by simp at hp
  | (a, b) :: rest, S, h, p, hp => by
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        simp only [Subst.app_comp]
        rcases List.mem_cons.1 hp with rfl | hp
        · rw [unify_unifies h1]
        · exact unifyAll_unifies h2 _ (List.mem_map.2 ⟨p, hp, rfl⟩)
  termination_by l => l.length

theorem map_app_absorb {g : Term → D} {S : Subst} (h : ∀ x, g (S.app x) = g x) (ts : List Term) :
    (ts.map S.app).map g = ts.map g := by
  simp only [List.map_map]
  exact List.map_congr_left fun x _ => h x

theorem Model.Morph.subst {M : Model D} {g : Term → D} {I : Inst} (hg : M.Morph g I) {S : Subst}
    (h : ∀ x, g (S.app x) = g x) : M.Morph g (S.inst I) := by
  refine { toFixes := hg.toFixes, stmt := ?_, attr := ?_ }
  · intro s hs
    obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
    simpa only [Subst.stmt, map_app_absorb h] using hg.stmt u hu
  · intro s hs a ha
    obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
    simpa only [Subst.stmt, map_app_absorb h] using hg.attr u hu a ha

theorem has_subst {I : Inst} {S : Subst} {t : Term} (h : (S.inst I).Has t) :
    ∃ u, I.Has u ∧ S.app u = t := by
  obtain ⟨s', hs', ht⟩ := h
  obtain ⟨s, hs, rfl⟩ := List.mem_map.1 hs'
  obtain ⟨u, hu, rfl⟩ := List.mem_map.1 ht
  exact ⟨u, ⟨s, hs, hu⟩, rfl⟩

theorem Model.NonPh.subst {M : Model D} {g : Term → D} {I : Inst} (hn : M.NonPh g I) {S : Subst}
    (h : ∀ x, g (S.app x) = g x) : M.NonPh g (S.inst I) := by
  intro t ht he
  obtain ⟨u, hu, rfl⟩ := has_subst ht
  rw [h] at he
  rw [hn u hu he]; rfl

/-! ## Normalization preserves homomorphisms -/

/-- Closedness of the rules, checked by evaluation. -/
theorem nonPh_closed : ∀ r ∈ Spec.inferences, ∀ x ∈ r.nonPh, x ∈ patVars r.hyps := by decide

theorem zip_map_eq {g : Term → D} : ∀ {as bs : List Term}, as.map g = bs.map g →
    ∀ p ∈ as.zip bs, g p.1 = g p.2
  | [], _, _, p, hp => by simp at hp
  | _ :: _, [], h, _, _ => by simp at h
  | a :: as, b :: bs, h, p, hp => by
    simp only [List.map_cons, List.cons.injEq] at h
    simp only [List.zip_cons_cons, List.mem_cons] at hp
    rcases hp with rfl | hp
    · exact h.1
    · exact zip_map_eq h.2 p hp

/-- What a sequence of steps leaves behind: `ρ` carries the old instance into the new one, and `g'`
carries on `g`. -/
structure Carries (M : Model D) (g : Term → D) (I : Inst) (ρ : Subst) (g' : Term → D) (N : Inst) :
    Prop where
  morph : M.Morph g' N
  nonPh : M.NonPh g' N
  sub : ∀ s ∈ I, ∃ s' ∈ N, s'.rel = s.rel ∧ s'.args = s.args.map ρ.app ∧ ∀ a ∈ s.attrs, a ∈ s'.attrs
  agree : ∀ t, I.Has t → g' (ρ.app t) = g t

theorem carries_refl {M : Model D} {g : Term → D} {I : Inst} (hg : M.Morph g I) (hn : M.NonPh g I) :
    Carries M g I Subst.id g I where
  morph := hg
  nonPh := hn
  sub s hs := ⟨s, hs, rfl, by simp [show Subst.id.app = id from funext Subst.app_id], fun _ h => h⟩
  agree t _ := by rw [Subst.app_id]

theorem Carries.trans {M : Model D} {g g' g'' : Term → D} {I J K : Inst} {ρ σ : Subst}
    (h1 : Carries M g I ρ g' J) (h2 : Carries M g' J σ g'' K) :
    Carries M g I (σ.comp ρ) g'' K where
  morph := h2.morph
  nonPh := h2.nonPh
  sub s hs := by
    obtain ⟨s1, hs1, r1, a1, t1⟩ := h1.sub s hs
    obtain ⟨s2, hs2, r2, a2, t2⟩ := h2.sub s1 hs1
    refine ⟨s2, hs2, r2.trans r1, ?_, fun a ha => t2 a (t1 a ha)⟩
    rw [a2, a1, List.map_map]
    exact List.map_congr_left fun x _ => (Subst.app_comp _ _ _).symm
  agree t ht := by
    rw [Subst.app_comp, h2.agree _ ?_, h1.agree t ht]
    obtain ⟨s, hs, ht⟩ := ht
    obtain ⟨s1, hs1, -, a1, -⟩ := h1.sub s hs
    exact ⟨s1, hs1, by rw [a1]; exact List.mem_map.2 ⟨t, ht, rfl⟩⟩

theorem step_carries {M : Model D} (hM : M.Sat true) {g : Term → D} {I J : Inst}
    (hg : M.Morph g I) (hn : M.NonPh g I) (h : Step I J) : ∃ ρ g', Carries M g I ρ g' J := by
  cases h with
  | infer r hr θ θ' A fires new fresh =>
    obtain ⟨hθ', f, hf1, hf2⟩ := fresh
    obtain ⟨η, hη1, hη2, hη3⟩ :=
      hM.inferences r hr _ _ (fires_morph fires hg hn (nonPh_closed r hr))
    classical
    let new? : Nat → Option String := fun n =>
      (patVars r.concl).find? fun x => decide (x ∉ patVars r.hyps ∧ f x = n)
    let g' : Term → D := fun
      | .var n => match new? n with
        | some x => η x
        | none => g (.var n)
      | t => g t
    have hnew : ∀ x ∈ patVars r.concl, x ∉ patVars r.hyps → g' (.var (f x)) = η x := by
      intro x hx hx'
      have : new? (f x) = some x := by
        cases h : new? (f x) with
        | none =>
          have := List.find?_eq_none.1 h x hx
          simp [hx'] at this
        | some y =>
          have h1 := List.find?_some h
          have h2 := List.mem_of_find?_eq_some h
          simp only [decide_eq_true_eq] at h1
          rw [hf2 y h2 h1.1 x hx hx' h1.2]
      simp only [g', this]
    have hold : ∀ t, I.Has t → g' t = g t := by
      intro t ht
      cases t with
      | const c => rfl
      | ph => rfl
      | var n =>
        cases h : new? n with
        | none => simp only [g', h]
        | some y =>
          have h1 := List.find?_some h
          have h2 := List.mem_of_find?_eq_some h
          simp only [decide_eq_true_eq] at h1
          exact absurd (h1.2 ▸ ht) (hf1 y h2 h1.1).2
    have hval : ∀ x ∈ patVars r.concl, g' (θ' x) = η x := by
      intro x hx
      by_cases hx' : x ∈ patVars r.hyps
      · rw [hθ' x hx', hold _ (fires_has fires hx'), hη1 x hx']
      · rw [(hf1 x hx hx').1, hnew x hx hx']
    have hfix : M.Fixes g' := ⟨hg.const, hg.ph⟩
    have hargs : ∀ c ∈ r.concl,
        (c.toStmt θ' A).args.map g' = c.args.map (PTerm.eval M.ph η) := by
      intro c hc
      simp only [Pat.toStmt, List.map_map]
      apply List.map_congr_left
      intro p hp
      cases p with
      | ph => simp [PTerm.inst, PTerm.eval, hfix.ph]
      | v x =>
        simp only [PTerm.inst, PTerm.eval, Function.comp]
        exact hval x (mem_patVars.2 ⟨c, hc, hp⟩)
    refine ⟨Subst.id, g', { morph := { toFixes := hfix, stmt := ?_, attr := ?_ }, nonPh := ?_, sub := ?_, agree := ?_ }⟩
    · intro s hs
      rcases List.mem_append.1 hs with hs | hs
      · rw [show s.args.map g' = s.args.map g from
          List.map_congr_left fun t ht => hold t ⟨s, hs, ht⟩]
        exact hg.stmt s hs
      · obtain ⟨c, hc, rfl⟩ := List.mem_map.1 hs
        rw [hargs c hc]; exact (hη3 c hc).1
    · intro s hs a ha
      rcases List.mem_append.1 hs with hs | hs
      · rw [show s.args.map g' = s.args.map g from
          List.map_congr_left fun t ht => hold t ⟨s, hs, ht⟩]
        exact hg.attr s hs a ha
      · obtain ⟨c, hc, rfl⟩ := List.mem_map.1 hs
        rw [hargs c hc]
        have := (hη3 c hc).2
        simp only [Pat.toStmt] at ha
        split at ha
        · rename_i h'; rw [h'] at this; exact this a ha
        · simp at ha
    · intro t ht he
      by_cases hI : I.Has t
      · rw [hold t hI] at he; exact hn t hI he
      · obtain ⟨s, hs, ht⟩ := ht
        rcases List.mem_append.1 hs with hs | hs
        · exact absurd ⟨s, hs, ht⟩ hI
        · obtain ⟨c, hc, rfl⟩ := List.mem_map.1 hs
          obtain ⟨p, hp, rfl⟩ := List.mem_map.1 ht
          cases p with
          | ph => rfl
          | v x =>
            have hx := mem_patVars.2 ⟨c, hc, hp⟩
            simp only [PTerm.inst] at he hI ⊢
            by_cases hx' : x ∈ patVars r.hyps
            · exact absurd (hθ' x hx' ▸ fires_has fires hx') hI
            · rw [hval x hx] at he
              exact absurd he (hη2 rfl x hx hx')
    · intro s hs
      exact ⟨s, List.mem_append_left _ hs, rfl,
        by simp [show Subst.id.app = id from funext Subst.app_id], fun _ h => h⟩
    · intro t ht
      rw [Subst.app_id]; exact hold t ht
  | unique r hr θ A fires ne S hS =>
    have he := hM.uniqueness r hr _ _ (fires_morph fires hg hn (by simp))
    have h := unify_absorb hS he
    exact ⟨S, g, ⟨hg.subst h, hn.subst h,
      fun s hs => ⟨S.stmt s, List.mem_map.2 ⟨s, hs, rfl⟩, rfl, rfl, fun _ h => h⟩,
      fun t _ => h t⟩⟩
  | merge r hr id as bs A B I' occ S hS =>
    have m1 : (⟨r, id :: as, A⟩ : Stmt) ∈ I := occ.mem_iff.2 (by simp)
    have m2 : (⟨r, id :: bs, B⟩ : Stmt) ∈ I := occ.mem_iff.2 (by simp)
    have hk : as.map g = bs.map g :=
      hM.keys r hr _ _ _ (by simpa using hg.stmt _ m1) (by simpa using hg.stmt _ m2)
    have h := unifyAll_absorb hS (g := g) (zip_map_eq (by simp [hk]))
    have hu := unifyAll_unifies hS
    have hlen : as.length = bs.length := by simpa using congrArg List.length hk
    have hab : (id :: as).map S.app = (id :: bs).map S.app := by
      have : ∀ (as bs : List Term), as.length = bs.length →
          (∀ p ∈ as.zip bs, S.app p.1 = S.app p.2) → as.map S.app = bs.map S.app := by
        intro as
        induction as with
        | nil => intro bs h _; cases bs <;> simp_all
        | cons a as ih =>
          intro bs h hp
          cases bs with
          | nil => simp at h
          | cons b bs =>
            simp only [List.map_cons]
            rw [hp (a, b) (by simp), ih bs (by simpa using h) fun p hp' => hp p (by simp [hp'])]
      exact this _ _ (by simp [hlen]) hu
    refine ⟨S, g, ⟨⟨hg.toFixes, ?_, ?_⟩, ?_, ?_, fun t _ => h t⟩⟩
    · intro s hs
      rcases List.mem_cons.1 hs with rfl | hs'
      · simpa only [Subst.stmt, map_app_absorb h] using hg.stmt _ m1
      · obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs'
        simpa only [Subst.stmt, map_app_absorb h] using hg.stmt u (occ.mem_iff.2 (by simp [hu]))
    · intro s hs a ha
      rcases List.mem_cons.1 hs with rfl | hs'
      · simp only [Subst.stmt, map_app_absorb h]
        rcases List.mem_append.1 ha with ha | ha
        · exact hg.attr _ m1 a ha
        · have := hg.attr _ m2 a ha
          simpa [hk] using this
      · obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs'
        simpa only [Subst.stmt, map_app_absorb h] using
          hg.attr u (occ.mem_iff.2 (by simp [hu])) a ha
    · intro t ht he
      refine hn.subst h t ?_ he
      obtain ⟨s, hs, ht⟩ := ht
      rcases List.mem_cons.1 hs with rfl | hs'
      · exact ⟨_, List.mem_map.2 ⟨_, m1, rfl⟩, ht⟩
      · obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs'
        exact ⟨_, List.mem_map.2 ⟨u, occ.mem_iff.2 (by simp [hu]), rfl⟩, ht⟩
    · intro s hs
      rcases List.mem_cons.1 (occ.mem_iff.1 hs) with rfl | hs
      · exact ⟨_, List.mem_cons_self, rfl, rfl, fun a ha => List.mem_append_left _ ha⟩
      · rcases List.mem_cons.1 hs with rfl | hs
        · exact ⟨_, List.mem_cons_self, rfl, hab, fun a ha => List.mem_append_right _ ha⟩
        · exact ⟨S.stmt s, List.mem_cons_of_mem _ (List.mem_map.2 ⟨s, hs, rfl⟩), rfl, rfl,
            fun _ h => h⟩

theorem steps_carries {M : Model D} (hM : M.Sat true) {g : Term → D} {I J : Inst}
    (hg : M.Morph g I) (hn : M.NonPh g I) (h : Steps I J) : ∃ ρ g', Carries M g I ρ g' J := by
  induction h with
  | refl => exact ⟨_, _, carries_refl hg hn⟩
  | tail _ hs ih =>
    obtain ⟨ρ, g', h1⟩ := ih
    obtain ⟨σ, g'', h2⟩ := step_carries hM h1.morph h1.nonPh hs
    exact ⟨_, _, h1.trans h2⟩

/-- Normalization cannot fail when the instance maps into a model of the rules. -/
theorem not_fails {M : Model D} {b : Bool} (hM : M.Sat b) {g : Term → D} {I : Inst}
    (hg : M.Morph g I) (hn : M.NonPh g I) : ¬ Fails I := by
  intro h
  cases h with
  | unique r hr θ A fires hS =>
    have he := hM.uniqueness r hr _ _ (fires_morph fires hg hn (by simp))
    obtain ⟨S, h⟩ := unify_some hg.toFixes he
    rw [hS] at h; cases h
  | merge r hr id as bs A B I' occ hS =>
    have m1 : (⟨r, id :: as, A⟩ : Stmt) ∈ I := occ.mem_iff.2 (by simp)
    have m2 : (⟨r, id :: bs, B⟩ : Stmt) ∈ I := occ.mem_iff.2 (by simp)
    have hk : as.map g = bs.map g :=
      hM.keys r hr _ _ _ (by simpa using hg.stmt _ m1) (by simpa using hg.stmt _ m2)
    obtain ⟨S, h⟩ := unifyAll_some hg.toFixes (zip_map_eq (g := g) (as := id :: as) (bs := id :: bs) (by simp [hk]))
    rw [hS] at h; cases h

end Prov
