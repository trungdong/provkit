import ProvConstraints.Core

/-!
# Normalization of a well-formed instance never turns a term into the placeholder

A placeholder can stand, after the definitions, for a plan and for the activity, generation and usage of
a derivation. The new variables `_pl` of inferences 13 and 14 stand only for plans, so a unification
never equates a variable of the instance with a placeholder.
-/

namespace Prov

section
variable (V : Nat → Prop)

/-- Not the placeholder and not a variable for a plan. -/
def NPt (t : Term) : Prop := t ≠ .ph ∧ ∀ n, t = .var n → ¬ V n
/-- What can stand for a plan. -/
def PLt (t : Term) : Prop := ∀ n, t = .var n → V n

/-- The shape of a statement during normalization. -/
structure Shape (s : Stmt) : Prop where
  len : s.args.length = s.rel.arity
  solid : ∀ (i : Nat) t, s.args[i]? = some t → ¬ (s.rel = .wasAssociatedWith ∧ i = 3) →
    ¬ (s.rel = .wasDerivedFrom ∧ 3 ≤ i) → NPt V t
  plan : s.rel = .wasAssociatedWith → ∀ t, s.args[3]? = some t → PLt V t
  deriv : s.rel = .wasDerivedFrom → ∀ a g u, s.args[3]? = some a → s.args[4]? = some g →
    s.args[5]? = some u → ¬ a.isVar ∧ (a = .ph → ¬ g.isVar ∧ ¬ u.isVar) ∧
      (a ≠ .ph → NPt V g ∧ NPt V u)
end

variable {V : Nat → Prop}

theorem PLt.of_not_isVar {t : Term} (h : ¬ t.isVar) : PLt V t := by
  rintro n rfl; exact absurd trivial h

/-! ## Unification keeps the two classes apart -/

def Keeps (V : Nat → Prop) (S : Subst) : Prop :=
  ∀ x, (NPt V x → NPt V (S.app x)) ∧ (PLt V x → PLt V (S.app x))

theorem keeps_id : Keeps V Subst.id := fun x => by rw [Subst.app_id]; exact ⟨id, id⟩

theorem unify_keeps {t u : Term} {S : Subst} (h : unify t u = some S)
    (hc : NPt V t ∧ NPt V u ∨ PLt V t ∧ PLt V u) : Keeps V S := by
  have hb : ∀ {n v}, (NPt V (.var n) ∧ NPt V v ∨ PLt V (.var n) ∧ PLt V v) →
      Keeps V (Subst.bind n v) := by
    intro n v hc x
    cases x with
    | var m =>
      simp only [Subst.app, Subst.bind]
      split
      · rename_i e; subst e
        rcases hc with ⟨h1, h2⟩ | ⟨h1, h2⟩
        · exact ⟨fun _ => h2, fun h => absurd (h _ rfl) (h1.2 _ rfl)⟩
        · exact ⟨fun h => absurd (h1 _ rfl) (h.2 _ rfl), fun _ => h2⟩
      · exact ⟨id, id⟩
    | _ => exact ⟨id, id⟩
  unfold unify at h
  split at h
  · cases h; exact hb hc
  · cases h; exact hb (hc.imp And.symm And.symm)
  · split at h <;> simp at h; subst h; exact keeps_id
  · cases h; exact keeps_id
  · cases h
  · cases h

theorem unifyAll_keeps : ∀ {l : List (Term × Term)} {S : Subst}, unifyAll l = some S →
    (∀ p ∈ l, NPt V p.1 ∧ NPt V p.2 ∨ PLt V p.1 ∧ PLt V p.2) → Keeps V S
  | [], S, h, _ => by simp [unifyAll] at h; subst h; exact keeps_id
  | (a, b) :: rest, S, h, hl => by
    rw [unifyAll] at h
    split at h
    · cases h
    · rename_i S1 h1
      split at h
      · cases h
      · rename_i T h2
        cases h
        have k1 := unify_keeps h1 (hl (a, b) (by simp))
        have k2 := unifyAll_keeps h2 (by
          intro p hp
          obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
          exact (hl q (by simp [hq])).imp (fun h => ⟨(k1 _).1 h.1, (k1 _).1 h.2⟩)
            fun h => ⟨(k1 _).2 h.1, (k1 _).2 h.2⟩)
        intro x
        rw [Subst.app_comp]
        exact ⟨fun h => (k2 _).1 ((k1 _).1 h), fun h => (k2 _).2 ((k1 _).2 h)⟩
  termination_by l => l.length

theorem Shape.subst {S : Subst} (hS : Keeps V S) {s : Stmt} (h : Shape V s) :
    Shape V (S.stmt s) := by
  have ex : ∀ {i : Nat} {t}, (S.stmt s).args[i]? = some t → ∃ t', s.args[i]? = some t' ∧ t = S.app t' := by
    intro i t ht
    simp only [Subst.stmt, List.getElem?_map, Option.map_eq_some_iff] at ht
    obtain ⟨t', h1, h2⟩ := ht
    exact ⟨t', h1, h2.symm⟩
  refine ⟨by simpa [Subst.stmt] using h.len, ?_, ?_, ?_⟩
  · intro i t ht h1 h2
    obtain ⟨t', ht', rfl⟩ := ex ht
    exact (hS _).1 (h.solid i t' ht' h1 h2)
  · intro hr t ht
    obtain ⟨t', ht', rfl⟩ := ex ht
    exact (hS _).2 (h.plan hr t' ht')
  · intro hr a g u ha hg hu
    obtain ⟨a', ha', rfl⟩ := ex ha
    obtain ⟨g', hg', rfl⟩ := ex hg
    obtain ⟨u', hu', rfl⟩ := ex hu
    obtain ⟨h1, h2, h3⟩ := h.deriv hr a' g' u' ha' hg' hu'
    rw [Subst.app_of_not_isVar h1]
    refine ⟨h1, fun e => ?_, fun e => ⟨(hS _).1 (h3 e).1, (hS _).1 (h3 e).2⟩⟩
    rw [Subst.app_of_not_isVar (h2 e).1, Subst.app_of_not_isVar (h2 e).2]
    exact h2 e

/-- Two statements that merge equate only terms of one class. -/
theorem merge_keeps {s t : Stmt} (hs : Shape V s) (ht : Shape V t) (hr : s.rel = t.rel) {S : Subst}
    (h : unifyAll (s.args.zip t.args) = some S) : Keeps V S := by
  refine unifyAll_keeps h fun p hp => ?_
  obtain ⟨i, hi⟩ := List.mem_iff_getElem?.1 hp
  rw [List.getElem?_zip_eq_some] at hi
  obtain ⟨h1, h2⟩ := hi
  by_cases ha : s.rel = .wasAssociatedWith ∧ i = 3
  · obtain ⟨ha, rfl⟩ := ha
    exact .inr ⟨hs.plan ha _ h1, ht.plan (hr ▸ ha) _ h2⟩
  by_cases hd : s.rel = .wasDerivedFrom ∧ 3 ≤ i
  · obtain ⟨hd, hi⟩ := hd
    have hd' := hr ▸ hd
    have l1 := hs.len; rw [hd] at l1
    have l2 := ht.len; rw [hd'] at l2
    simp only [Rel.arity] at l1 l2
    have g1 := fun j (hj : j < 6) => List.getElem?_eq_getElem (l := s.args) (i := j) (by omega)
    have g2 := fun j (hj : j < 6) => List.getElem?_eq_getElem (l := t.args) (i := j) (by omega)
    obtain ⟨a1, a2, a3⟩ := hs.deriv hd _ _ _ (g1 3 (by omega)) (g1 4 (by omega)) (g1 5 (by omega))
    obtain ⟨b1, b2, b3⟩ := ht.deriv hd' _ _ _ (g2 3 (by omega)) (g2 4 (by omega)) (g2 5 (by omega))
    have hab : s.args[3] = t.args[3] := by
      have := unifyAll_unifies h (s.args[3], t.args[3]) (List.mem_iff_getElem?.2 ⟨3, by
        rw [List.getElem?_zip_eq_some]; exact ⟨g1 3 (by omega), g2 3 (by omega)⟩⟩)
      simpa only [Subst.app_of_not_isVar a1, Subst.app_of_not_isVar b1] using this
    have hi6 : i < 6 := by have := (List.getElem?_eq_some_iff.1 h1).1; omega
    rw [g1 i hi6] at h1
    rw [g2 i hi6] at h2
    simp only [Option.some.injEq] at h1 h2
    rw [← h1, ← h2]
    have : i = 3 ∨ i = 4 ∨ i = 5 := by omega
    by_cases hp : s.args[3] = .ph
    · have a2 := a2 hp
      have b2 := b2 (hab ▸ hp)
      rcases this with rfl | rfl | rfl
      · exact .inr ⟨.of_not_isVar a1, .of_not_isVar b1⟩
      · exact .inr ⟨.of_not_isVar a2.1, .of_not_isVar b2.1⟩
      · exact .inr ⟨.of_not_isVar a2.2, .of_not_isVar b2.2⟩
    · have a3 := a3 hp
      have b3 := b3 (hab ▸ hp)
      rcases this with rfl | rfl | rfl
      · exact .inr ⟨.of_not_isVar a1, .of_not_isVar b1⟩
      · exact .inl ⟨a3.1, b3.1⟩
      · exact .inl ⟨a3.2, b3.2⟩
  · exact .inl ⟨hs.solid i _ h1 ha hd, ht.solid i _ h2 (hr ▸ ha) (hr ▸ hd)⟩

/-! ## What the rules add -/

/-- The variable stands at a position of the hypotheses that is not the plan and not one of the last
three of a derivation. -/
def solidVar (hyps : List Pat) (x : String) : Bool :=
  hyps.any fun p => p.args.zipIdx.any fun q => q.1 = .v x &&
    !(p.rel = .wasAssociatedWith && q.2 = 3) && !(p.rel = .wasDerivedFrom && decide (3 ≤ q.2))

/-- The new variables for plans. -/
def planVars (r : Inference) : List String :=
  r.concl.flatMap fun c => c.args.zipIdx.filterMap fun q => match q.1 with
    | .v x => if c.rel = .wasAssociatedWith ∧ q.2 = 3 then some x else none
    | .ph => none

/-- The rules add no derivation and no placeholder; new variables for plans stand for nothing else; and
other arguments come from solid positions, or are new. -/
def goodRule (r : Inference) : Bool :=
  r.concl.all fun c => c.rel ≠ .wasDerivedFrom && c.args.length = c.rel.arity &&
    c.args.zipIdx.all fun q => match q.1 with
      | .ph => false
      | .v x => if c.rel = .wasAssociatedWith ∧ q.2 = 3 then !(patVars r.hyps).contains x
          else !(planVars r).contains x && (r.nonPh ≠ [] || solidVar r.hyps x || !(patVars r.hyps).contains x)

theorem goodRules : ∀ r ∈ Spec.inferences, goodRule r = true ∧
    (∀ x ∈ planVars r, x ∉ patVars r.hyps ∧ x ∈ patVars r.concl) := by decide

theorem uniq_solid : ∀ r ∈ Spec.uniqueness, solidVar r.hyps r.left = true ∧
    solidVar r.hyps r.right = true := by decide

theorem nonPh_rule : ∀ r ∈ Spec.inferences, r.nonPh ≠ [] → r.nonPh = Spec.inference11.nonPh ∧
    r.hyps = Spec.inference11.hyps := by
  intro r hr h
  simp only [Spec.inferences, Spec.inference15, List.mem_append, List.mem_cons, List.not_mem_nil,
    or_false] at hr
  rcases hr with (hr | hr) | hr
  all_goals repeat' (rcases hr with rfl | hr)
  all_goals first
    | exact absurd rfl h
    | exact ⟨rfl, rfl⟩
    | (subst hr; exact absurd rfl h)

theorem solid_fires {I : Inst} (hI : ∀ s ∈ I, Shape V s) {nonPh hyps θ A}
    (h : Fires I nonPh hyps θ A) {x : String} (hx : solidVar hyps x = true) : NPt V (θ x) := by
  simp only [solidVar, List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true',
    Bool.and_eq_false_iff, decide_eq_false_iff_not] at hx
  obtain ⟨p, hp, ⟨q, i⟩, hq, ⟨rfl, h1⟩, h2⟩ := hx
  obtain ⟨s, hs, hr, ha, -⟩ := h.2 p hp
  have := List.mk_mem_zipIdx_iff_getElem?.1 hq
  refine (hI s hs).solid i _ (by rw [ha, List.getElem?_map, this]; rfl) ?_ ?_
  · rw [hr]; rintro ⟨h3, h4⟩; exact h1.elim (· h3) (· h4)
  · rw [hr]; rintro ⟨h3, h4⟩; exact h2.elim (· h3) (· h4)

/-- What is kept along normalization: the shape of every statement, the image of every statement of the
start, and the class of the images of variables. -/
structure Kept (E J : Inst) (V : Nat → Prop) (ρ : Subst) : Prop where
  shape : ∀ s ∈ J, Shape V s
  sub : ∀ s ∈ E, ∃ s' ∈ J, s'.rel = s.rel ∧ s'.args = s.args.map ρ.app ∧
    ∀ a ∈ s.attrs, a ∈ s'.attrs
  vars : ∀ t, E.Has t → t.isVar → NPt V (ρ.app t)

theorem Kept.subst {E J : Inst} {ρ S : Subst} (h : Kept E J V ρ) (hS : Keeps V S) :
    Kept E (S.inst J) V (S.comp ρ) where
  shape s hs := by obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs; exact (h.shape u hu).subst hS
  sub s hs := by
    obtain ⟨s', h1, h2, h3, h4⟩ := h.sub s hs
    refine ⟨S.stmt s', List.mem_map.2 ⟨_, h1, rfl⟩, h2, ?_, h4⟩
    simp only [Subst.stmt, h3, List.map_map]
    exact List.map_congr_left fun x _ => (Subst.app_comp _ _ _).symm
  vars t ht hv := by rw [Subst.app_comp]; exact (hS _).1 (h.vars t ht hv)

theorem step_kept {E J K : Inst} {ρ : Subst} (h : Kept E J V ρ) (hs : Step J K) :
    ∃ V' ρ', Kept E K V' ρ' := by
  cases hs with
  | unique r hr θ A fires ne S hS =>
    exact ⟨V, _, h.subst (unify_keeps hS (.inl ⟨solid_fires h.shape fires (uniq_solid r hr).1,
      solid_fires h.shape fires (uniq_solid r hr).2⟩))⟩
  | merge r hr id as bs A B I' occ S hS =>
    have m1 : (⟨r, id :: as, A⟩ : Stmt) ∈ J := occ.mem_iff.2 (by simp)
    have m2 : (⟨r, id :: bs, B⟩ : Stmt) ∈ J := occ.mem_iff.2 (by simp)
    have hk : Keeps V S := merge_keeps (h.shape _ m1) (h.shape _ m2) rfl hS
    have h' := h.subst hk
    have hab : (id :: as).map S.app = (id :: bs).map S.app := by
      have hu := unifyAll_unifies hS
      have hl : (id :: as).length = (id :: bs).length :=
        (h.shape _ m1).len.trans (h.shape _ m2).len.symm
      apply eq_of_zip (by simpa using hl)
      intro p hp
      rw [List.zip_map] at hp
      obtain ⟨q, hq, rfl⟩ := List.mem_map.1 hp
      exact hu q hq
    refine ⟨V, S.comp ρ, ?_, ?_, h'.vars⟩
    · intro s hs
      rcases List.mem_cons.1 hs with rfl | hs
      · obtain ⟨h1, h2, h3, h4⟩ := (h.shape _ m1).subst hk
        exact ⟨h1, h2, h3, h4⟩
      · obtain ⟨u, hu, rfl⟩ := List.mem_map.1 hs
        exact (h.shape u (occ.mem_iff.2 (by simp [hu]))).subst hk
    · intro s hs
      obtain ⟨s', h1, h2, h3, h4⟩ := h'.sub s hs
      obtain ⟨u, hu, rfl⟩ := List.mem_map.1 h1
      rcases List.mem_cons.1 (occ.mem_iff.1 hu) with rfl | hu
      · exact ⟨_, List.mem_cons_self, h2, h3, fun a ha => List.mem_append_left _ (h4 a ha)⟩
      rcases List.mem_cons.1 hu with rfl | hu
      · exact ⟨_, List.mem_cons_self, h2, hab.trans h3, fun a ha => List.mem_append_right _ (h4 a ha)⟩
      · exact ⟨S.stmt u, List.mem_cons_of_mem _ (List.mem_map.2 ⟨u, hu, rfl⟩), h2, h3, h4⟩
  | infer r hr θ θ' A fires new fresh =>
    obtain ⟨hθ', f, hf1, hf2⟩ := fresh
    obtain ⟨good, hpl⟩ := goodRules r hr
    let V' : Nat → Prop := fun n => (V n ∧ J.HasVar n) ∨ ∃ x ∈ planVars r, n = f x
    have hNP : ∀ {t}, J.Has t → NPt V t → NPt V' t := by
      rintro t ht ⟨h1, h2⟩
      refine ⟨h1, ?_⟩
      rintro n rfl (⟨h3, -⟩ | ⟨x, hx, rfl⟩)
      · exact h2 n rfl h3
      · exact (hf1 x (hpl x hx).2 (hpl x hx).1).2 ht
    have hPL : ∀ {t}, J.Has t → PLt V t → PLt V' t := by
      rintro t ht h n rfl; exact .inl ⟨h n rfl, ht⟩
    -- values of variables that do not stand for plans
    have val : ∀ x, x ∈ patVars r.concl → x ∉ planVars r →
        (r.nonPh ≠ [] ∨ solidVar r.hyps x = true ∨ x ∉ patVars r.hyps) → NPt V' (θ' x) := by
      intro x hx hxp hc
      by_cases hh : x ∈ patVars r.hyps
      · rw [hθ' x hh]
        refine hNP (fires_has fires hh) ?_
        rcases hc with hc | hc | hc
        · obtain ⟨e1, e2⟩ := nonPh_rule r hr hc
          rw [e1, e2] at fires
          rw [e2] at hh
          have : x ∈ ["_id", "e2", "e1", "a", "gen2", "use1"] := hh
          obtain ⟨s, hs, hrel, ha, -⟩ := fires.2 _ (.head _)
          have ha : s.args = [θ "_id", θ "e2", θ "e1", θ "a", θ "gen2", θ "use1"] := ha
          have n := fires.1 "a" (by decide)
          have sh := h.shape s hs
          obtain ⟨d1, -, d3⟩ := sh.deriv hrel (θ "a") (θ "gen2") (θ "use1") (by rw [ha]; rfl)
            (by rw [ha]; rfl) (by rw [ha]; rfl)
          simp only [List.mem_cons, List.not_mem_nil, or_false] at this
          rcases this with rfl | rfl | rfl | rfl | rfl | rfl
          · exact sh.solid 0 _ (by rw [ha]; rfl) (by simp) (by simp)
          · exact sh.solid 1 _ (by rw [ha]; rfl) (by simp) (by simp)
          · exact sh.solid 2 _ (by rw [ha]; rfl) (by simp) (by simp)
          · exact ⟨n, fun m e => absurd (by rw [e]; trivial) d1⟩
          · exact (d3 n).1
          · exact (d3 n).2
        · exact solid_fires h.shape fires hc
        · exact absurd hh hc
      · obtain ⟨h1, h2⟩ := hf1 x hx hh
        rw [h1]
        refine ⟨nofun, ?_⟩
        rintro n ⟨⟩ (⟨-, h3⟩ | ⟨y, hy, h3⟩)
        · exact h2 h3
        · have := hf2 x hx hh y (hpl y hy).2 (hpl y hy).1 h3
          subst this; exact hxp hy
    refine ⟨V', ρ, ?_, ?_, ?_⟩
    · intro s hs
      rcases List.mem_append.1 hs with hs | hs
      · obtain ⟨h1, h2, h3, h4⟩ := h.shape s hs
        have has : ∀ {i : Nat} {t}, s.args[i]? = some t → J.Has t := fun ht =>
          ⟨s, hs, List.mem_iff_getElem?.2 ⟨_, ht⟩⟩
        exact ⟨h1, fun i t ht c1 c2 => hNP (has ht) (h2 i t ht c1 c2),
          fun hr t ht => hPL (has ht) (h3 hr t ht), fun hr a g u ha hg hu =>
          ⟨(h4 hr a g u ha hg hu).1, (h4 hr a g u ha hg hu).2.1, fun e =>
            ⟨hNP (has hg) ((h4 hr a g u ha hg hu).2.2 e).1,
              hNP (has hu) ((h4 hr a g u ha hg hu).2.2 e).2⟩⟩⟩
      · obtain ⟨c, hc, rfl⟩ := List.mem_map.1 hs
        have gc := List.all_eq_true.1 good c hc
        simp only [Bool.and_eq_true, decide_eq_true_eq, List.all_eq_true, ne_eq] at gc
        obtain ⟨⟨g1, g2⟩, g3⟩ := gc
        have pos : ∀ {i : Nat} {t}, (c.toStmt θ' A).args[i]? = some t → ∃ x, t = θ' x ∧
            x ∈ patVars r.concl ∧ (PTerm.v x, i) ∈ c.args.zipIdx := by
          intro i t ht
          simp only [Pat.toStmt, List.getElem?_map, Option.map_eq_some_iff] at ht
          obtain ⟨p, hp, rfl⟩ := ht
          have hm := List.mk_mem_zipIdx_iff_getElem?.2 hp
          cases p with
          | ph => have := g3 _ hm; simp at this
          | v x => exact ⟨x, rfl, mem_patVars.2 ⟨c, hc, List.mem_iff_getElem?.2 ⟨_, hp⟩⟩, hm⟩
        refine ⟨by simpa [Pat.toStmt] using g2, ?_, ?_, fun h => absurd h g1⟩
        · intro i t ht c1 _
          obtain ⟨x, rfl, hx, hm⟩ := pos ht
          have := g3 _ hm
          simp only at this
          rw [if_neg (show ¬ (c.rel = .wasAssociatedWith ∧ i = 3) from c1)] at this
          simp only [Bool.and_eq_true, Bool.not_eq_true', List.contains_eq_mem,
            decide_eq_false_iff_not, Bool.or_eq_true, decide_eq_true_eq] at this
          exact val x hx this.1 (by
            rcases this.2 with (h | h) | h
            · exact .inl h
            · exact .inr (.inl h)
            · exact .inr (.inr h))
        · intro hr' t ht
          obtain ⟨x, rfl, hx, hm⟩ := pos ht
          have := g3 _ hm
          simp only at this
          have hr'' : c.rel = .wasAssociatedWith := hr'
          simp only [hr'', and_self, if_true] at this
          simp only [Bool.not_eq_true', List.contains_eq_mem, decide_eq_false_iff_not] at this
          rw [(hf1 x hx this).1]
          rintro n ⟨⟩
          refine .inr ⟨x, ?_, rfl⟩
          exact List.mem_flatMap.2 ⟨c, hc, List.mem_filterMap.2 ⟨_, hm, by
            have : c.rel = .wasAssociatedWith := hr'
            simp [this]⟩⟩
    · intro s hs
      obtain ⟨s', h1, h2⟩ := h.sub s hs
      exact ⟨s', List.mem_append_left _ h1, h2⟩
    · intro t ht hv
      refine hNP ?_ (h.vars t ht hv)
      obtain ⟨s, hs, ht⟩ := ht
      obtain ⟨s', h1, -, h2, -⟩ := h.sub s hs
      exact ⟨s', h1, by rw [h2]; exact List.mem_map.2 ⟨t, ht, rfl⟩⟩

theorem shape_of_wf {s : Stmt} (h : WF s) : Shape (fun _ => False) s := by
  have np : ∀ {t}, t ≠ .ph → NPt (fun _ => False) t := fun h => ⟨h, fun _ _ => id⟩
  refine ⟨h.length, ?_, ?_, ?_⟩
  · intro i t ht c1 c2
    have hm := List.mem_iff_getElem?.2 ⟨_, ht⟩
    by_cases hd : s.rel = .wasDerivedFrom
    · obtain ⟨_, _, _, _, _, _, ha, n1, n2, n3, -⟩ := h.derivation hd
      have : i < 3 := by
        apply Classical.byContradiction; intro h; exact c2 ⟨hd, by omega⟩
      rw [ha] at ht
      have : i = 0 ∨ i = 1 ∨ i = 2 := by omega
      rcases this with rfl | rfl | rfl <;> cases ht <;> exact np ‹_›
    by_cases ha : s.rel = .wasAssociatedWith
    · obtain ⟨_, _, _, _, ha', n1, n2, n3, -⟩ := h.association ha
      have h3 : i ≠ 3 := fun e => c1 ⟨ha, e⟩
      rw [ha'] at ht
      have : i < 4 := by have := (List.getElem?_eq_some_iff.1 ht).1; simpa using this
      have : i = 0 ∨ i = 1 ∨ i = 2 := by omega
      rcases this with rfl | rfl | rfl <;> cases ht <;> exact np ‹_›
    exact np ((h.nonPh hd ha).2 t hm)
  · intro ha t ht
    obtain ⟨_, _, _, _, ha', -, -, -, n4⟩ := h.association ha
    rw [ha'] at ht; cases ht; exact .of_not_isVar n4
  · intro hd a g u h1 h2 h3
    obtain ⟨_, _, _, _, _, _, ha, -, -, -, n4, n5, n6⟩ := h.derivation hd
    rw [ha] at h1 h2 h3; cases h1; cases h2; cases h3
    exact ⟨n4, n5, fun e => ⟨np (n6 e).1, np (n6 e).2⟩⟩

/-- **A normal form of a well-formed instance is a homomorphic image in which only the placeholder
becomes the placeholder.** -/
theorem steps_morph {E N : Inst} (hE : ∀ s ∈ E, WF s) (h : Steps E N) :
    ∃ g : Term → Term, (modelOf N).Morph g E ∧ (modelOf N).NonPh g E := by
  have : ∃ V ρ, Kept E N V ρ := by
    induction h with
    | refl =>
      refine ⟨fun _ => False, Subst.id, fun s hs => shape_of_wf (hE s hs), ?_, ?_⟩
      · intro s hs
        exact ⟨s, hs, rfl, by simp [show Subst.id.app = id from funext Subst.app_id], fun _ h => h⟩
      · intro t _ hv
        rw [Subst.app_id]
        exact ⟨by rintro rfl; exact hv, fun _ _ => id⟩
    | tail _ hs ih =>
      obtain ⟨V, ρ, h⟩ := ih
      exact step_kept h hs
  obtain ⟨V, ρ, h⟩ := this
  refine ⟨ρ.app, ⟨⟨fun _ => rfl, rfl⟩, ?_, ?_⟩, ?_⟩
  · intro s hs
    obtain ⟨s', h1, h2, h3, -⟩ := h.sub s hs
    exact ⟨s', h1, h2, h3⟩
  · intro s hs a ha
    obtain ⟨s', h1, h2, h3, h4⟩ := h.sub s hs
    exact ⟨s', h1, h2, h3, h4 a ha⟩
  · intro t ht he
    cases t with
    | const c => cases he
    | ph => rfl
    | var n => exact absurd he (h.vars _ ht trivial).1

end Prov
