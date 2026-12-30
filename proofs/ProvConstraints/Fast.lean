import ProvConstraints.Spec

/-!
# The fast method

Everything here is executable, and `provcheck` runs it. It never builds the normal form:

1. expand the optional parameters (the same function as in the specification);
2. add only what can cause a merge: the usage and the generation of a derivation with an activity
   (inference 11), and the influence of every identified statement (inference 15);
3. unify until the keys and uniqueness constraints 22 to 29 hold;
4. build one graph whose nodes are *all generations of an entity*, *all invalidations of an
   entity*, *all starts of an activity*, *all ends of an activity* and each usage, with a constant
   number of edges per statement, and look for a strict edge on a cycle;
5. check typing and impossibility on the merged statements.

Inferences 5 to 10, 12 to 14 and 16 to 21 are never applied. What is left of them: an entity counts as
generated when a statement mentions an event or attribution of it or when it is, or specializes, a
declared entity; and "declared" and "empty collection" are passed down specializations.
-/

namespace Prov

/-! ## Reachability -/

section Closure
variable {α : Type} [DecidableEq α]

omit [DecidableEq α] in
theorem filter_not_lt {l : List α} {p : α → Bool} (h : l.filter p ≠ []) :
    (l.filter fun x => !p x).length < l.length := by
  obtain ⟨e, he⟩ := List.exists_mem_of_ne_nil _ h
  have h1 := List.mem_filter.1 he
  exact List.length_filter_lt_length_iff_exists.2 ⟨e, h1.1, by simpa using h1.2⟩

set_option wf.preprocess false in
/-- The nodes reachable from `seen`; `todo` are the edges not used yet. -/
def closure (todo : List (α × α)) (seen : List α) : List α :=
  if _h : (todo.filter fun e => seen.contains e.1) = [] then seen
  else closure (todo.filter fun e => !seen.contains e.1)
    (seen ++ (todo.filter fun e => seen.contains e.1).map (·.2))
  termination_by todo.length
  decreasing_by exact filter_not_lt _h

/-- Some strict edge lies on a cycle. -/
def hasStrictCycle (E : List (α × α × Bool)) : Bool :=
  E.any fun e => e.2.2 && (closure (E.map fun e => (e.1, e.2.1)) [e.2.1]).contains e.1

end Closure

/-! ## Step 2: what can cause a merge -/

/-- Inference 11, for the derivations whose activity, generation and usage are given. `n` is an unused
variable. -/
def derivationEvents (n : Nat) : Inst → Inst
  | [] => []
  | s :: I => ofStmt s ++ derivationEvents (n + 2) I
where
  ofStmt : Stmt → Inst
    | ⟨.wasDerivedFrom, [_, e2, e1, a, g, u], _⟩ =>
      if a ≠ .ph ∧ g ≠ .ph ∧ u ≠ .ph then
        [⟨.used, [u, a, e1, .var n], []⟩, ⟨.wasGeneratedBy, [g, e2, a, .var (n + 1)], []⟩]
      else []
    | _ => []

/-- The relations of inference 15. In each of them the influence is the identifier with the next
two arguments. -/
def influencing : List Rel :=
  [.wasGeneratedBy, .used, .wasInformedBy, .wasStartedBy, .wasEndedBy, .wasInvalidatedBy,
   .wasDerivedFrom, .wasAttributedTo, .wasAssociatedWith, .actedOnBehalfOf]

/-- Inference 15. -/
def influences (I : Inst) : Inst :=
  (I.filter fun s => s.rel ∈ influencing).map fun s =>
    ⟨.wasInfluencedBy, s.args.take 3, s.attrs⟩

/-- The statements that take part in merging. -/
def core (E : Inst) : Inst :=
  let C := E ++ derivationEvents E.bound E
  C ++ influences C

/-! ## Step 3: merging -/

/-- The equations that keys (22, 23) and uniqueness constraints (24 to 29) ask of two statements. -/
def pairEquations (s t : Stmt) : List (Term × Term) :=
  (if s.rel = t.rel ∧ s.rel ∈ Spec.keyRelations ∧ s.args.head? = t.args.head? then s.args.zip t.args
   else []) ++
  match s.rel, s.args, t.rel, t.args with
  | .wasGeneratedBy, [g, e, a, _], .wasGeneratedBy, [g', e', a', _] =>
    if e = e' ∧ a = a' then [(g, g')] else []
  | .wasInvalidatedBy, [g, e, a, _], .wasInvalidatedBy, [g', e', a', _] =>
    if e = e' ∧ a = a' then [(g, g')] else []
  | .wasStartedBy, [s, a, _, b, _], .wasStartedBy, [s', a', _, b', _] =>
    if a = a' ∧ b = b' then [(s, s')] else []
  | .wasEndedBy, [s, a, _, b, _], .wasEndedBy, [s', a', _, b', _] =>
    if a = a' ∧ b = b' then [(s, s')] else []
  | .activity, [a, t1, _], .wasStartedBy, [_, a', _, _, t] => if a = a' then [(t1, t)] else []
  | .activity, [a, _, t2], .wasEndedBy, [_, a', _, _, t] => if a = a' then [(t2, t)] else []
  | _, _, _, _ => []

/-- All equations between different terms. -/
def equations (B : Inst) : List (Term × Term) :=
  B.flatMap fun s => B.flatMap fun t => (pairEquations s t).filter fun p => p.1 ≠ p.2

/-- Solve all equations at once, substitute, and look again. Each round removes a variable, so
`fuel` above the number of variables is enough. -/
def mergeRounds : Nat → Inst → Option Inst
  | 0, _ => none
  | fuel + 1, B =>
    if equations B = [] then some B
    else match unifyAll (equations B) with
      | none => none
      | some S => mergeRounds fuel (S.inst B)

/-- The merged statements, or `none` if a merge fails. -/
def mergeAll (B : Inst) : Option Inst := mergeRounds (B.bound + 1) B

/-! ## Step 4: the collapsed graph -/

/-- The nodes: events that must be simultaneous (31, 32, 39, 40) are one node. -/
inductive Node (α : Type) where
  | gen (e : α)
  | inv (e : α)
  | start (a : α)
  | ends (a : α)
  | use (u : α)
  deriving DecidableEq, Repr

/-- The edges of one statement, `true` for "strictly precedes". `ph` is the placeholder. -/
def stmtEdges {α : Type} [DecidableEq α] (ph : α) : Rel → List α → List (Node α × Node α × Bool)
  | .entity, [e] => [(.gen e, .inv e, false)]                                      -- 7, 36
  | .activity, [a, _, _] => [(.start a, .ends a, false)]                           -- 8, 30
  | .wasGeneratedBy, [_, e, a, _] => [(.start a, .gen e, false), (.gen e, .ends a, false)]  -- 34
  | .wasInvalidatedBy, [_, e, _, _] => [(.gen e, .inv e, false)]                   -- 36
  | .used, [u, a, e, _] =>
    [(.start a, .use u, false), (.use u, .ends a, false),                          -- 33
     (.gen e, .use u, false), (.use u, .inv e, false)]                             -- 37, 38
  | .wasStartedBy, [_, a, e, b, _] =>
    [(.start a, .ends a, false),                                                   -- 30
     (.gen e, .start a, false), (.start a, .inv e, false),                         -- 43
     (.start b, .gen e, false), (.gen e, .ends b, false)]                          -- 9, 34
  | .wasEndedBy, [_, a, e, b, _] =>
    [(.start a, .ends a, false),                                                   -- 30
     (.gen e, .ends a, false), (.ends a, .inv e, false),                           -- 44
     (.start b, .gen e, false), (.gen e, .ends b, false)]                          -- 10, 34
  | .wasInformedBy, [_, a2, a1] => [(.start a1, .ends a2, false)]                  -- 35
  | .wasDerivedFrom, [_, e2, e1, a, g, u] =>
    (.gen e1, .gen e2, true) ::                                                    -- 42
      if a ≠ ph ∧ g ≠ ph ∧ u ≠ ph then [(.use u, .gen e2, false)] else []          -- 41
  | .specializationOf, [e2, e1] =>
    [(.gen e1, .gen e2, false), (.inv e2, .inv e1, false)]                         -- 45, 46
  | .wasAttributedTo, [_, e, ag] =>
    [(.gen ag, .gen e, false), (.start ag, .gen e, false)]                         -- 48
  | .wasAssociatedWith, [_, a, ag, _] =>
    [(.start a, .inv ag, false), (.gen ag, .ends a, false),                        -- 47
     (.start a, .ends ag, false), (.start ag, .ends a, false)]
  | .actedOnBehalfOf, [_, ag2, ag1, a] =>
    [(.gen ag1, .inv ag2, false), (.start ag1, .ends ag2, false),                  -- 49
     (.start a, .inv ag2, false), (.gen ag2, .ends a, false),                      -- 14, 47
     (.start a, .ends ag2, false), (.start ag2, .ends a, false),
     (.start a, .inv ag1, false), (.gen ag1, .ends a, false),
     (.start a, .ends ag1, false), (.start ag1, .ends a, false)]
  | _, _ => []

/-- `specializationOf` as edges from the general to the specific entity. -/
def specEdges (B : Inst) : List (Term × Term) :=
  B.filterMap fun
    | ⟨.specializationOf, [e2, e1], _⟩ => some (e1, e2)
    | _ => none

/-- Inference 21: the entities that have an `entity` statement in the normal form. -/
def declaredEntities (B : Inst) : List Term :=
  closure (specEdges B) (B.filterMap fun
    | ⟨.entity, [e], _⟩ => some e
    | _ => none)

/-- Inference 21: the entities that are empty collections in the normal form. -/
def emptyCollections (B : Inst) : List Term :=
  closure (specEdges B) (B.filterMap fun
    | ⟨.entity, [e], A⟩ => if emptyCollection ∈ A then some e else none
    | _ => none)

/-- The entities a statement gives a generation: directly, or by 9, 10 or 13. -/
def generates : Stmt → List Term
  | ⟨.wasGeneratedBy, [_, e, _, _], _⟩ => [e]
  | ⟨.wasStartedBy, [_, _, e, _, _], _⟩ => [e]
  | ⟨.wasEndedBy, [_, _, e, _, _], _⟩ => [e]
  | ⟨.wasAttributedTo, [_, e, _], _⟩ => [e]
  | _ => []

/-- The entities that have a generation in the normal form (also 7 and 21). -/
def generated (B : Inst) : List Term := declaredEntities B ++ B.flatMap generates

/-- Whether an edge is kept. The edges of 45 and 46 always are: an entity without a generation
passes them on (inference 19). Any other edge needs the generations it speaks of. -/
def keepEdge (gens : List Term) (r : Rel) (e : Node Term × Node Term × Bool) : Bool :=
  r = .specializationOf ||
    ((match e.1 with
      | .gen x => gens.contains x
      | _ => true) &&
     match e.2.1 with
      | .gen x => gens.contains x
      | _ => true)

/-- The edges of the collapsed graph, a constant number for each statement. -/
def graphEdges (B : Inst) : List (Node Term × Node Term × Bool) :=
  let gens := generated B
  B.flatMap fun s => (stmtEdges .ph s.rel s.args).filter (keepEdge gens s.rel)

/-! ## Step 5: typing and impossibility -/

/-- Constraint 50 for one statement, without the types of empty collections. -/
def stmtTypes : Stmt → List (Term × PType)
  | ⟨.entity, [e], _⟩ => [(e, .entity)]
  | ⟨.agent, [ag], _⟩ => [(ag, .agent)]
  | ⟨.activity, [a, _, _], _⟩ => [(a, .activity)]
  | ⟨.used, [_, a, e, _], _⟩ => [(a, .activity), (e, .entity)]
  | ⟨.wasGeneratedBy, [_, e, a, _], _⟩ => [(e, .entity), (a, .activity)]
  | ⟨.wasInformedBy, [_, a2, a1], _⟩ => [(a2, .activity), (a1, .activity)]
  | ⟨.wasStartedBy, [_, a2, e, a1, _], _⟩ => [(a2, .activity), (e, .entity), (a1, .activity)]
  | ⟨.wasEndedBy, [_, a2, e, a1, _], _⟩ => [(a2, .activity), (e, .entity), (a1, .activity)]
  | ⟨.wasInvalidatedBy, [_, e, a, _], _⟩ => [(e, .entity), (a, .activity)]
  | ⟨.wasDerivedFrom, [_, e2, e1, a, _, _], _⟩ =>
    (e2, .entity) :: (e1, .entity) :: if a = .ph then [] else [(a, .activity)]
  | ⟨.wasAttributedTo, [_, e, ag], _⟩ => [(e, .entity), (ag, .agent)]
  | ⟨.wasAssociatedWith, [_, a, ag, pl], _⟩ =>
    (a, .activity) :: (ag, .agent) :: if pl = .ph then [] else [(pl, .entity)]
  | ⟨.actedOnBehalfOf, [_, ag2, ag1, a], _⟩ => [(ag2, .agent), (ag1, .agent), (a, .activity)]
  | ⟨.alternateOf, [e2, e1], _⟩ => [(e2, .entity), (e1, .entity)]
  | ⟨.specializationOf, [e2, e1], _⟩ => [(e2, .entity), (e1, .entity)]
  | ⟨.hadMember, [c, e], _⟩ => [(c, .collection), (c, .entity), (e, .entity)]
  | _ => []

/-- The checks and the name of the first clause that fails. -/
def failures (B : Inst) : List (String × Bool) :=
  let types := B.flatMap stmtTypes
  let declared := declaredEntities B
  let empty := emptyCollections B
  [("ordering 30-49", hasStrictCycle (graphEdges B)),
   ("51", B.any fun
      | ⟨.wasDerivedFrom, [_, _, _, a, g, u], _⟩ => a = .ph && (g ≠ .ph || u ≠ .ph)
      | _ => false),
   ("52", hasStrictCycle ((specEdges B).map fun e => (e.1, e.2, true))),
   ("53", B.any fun s => s.rel ∈ Spec.constraint53 && B.any fun t =>
      t.rel ∈ Spec.constraint53 && s.rel ≠ t.rel && s.args.head? = t.args.head?),
   ("54", B.any fun s => s.rel ∈ Spec.constraint54.2 &&
      (declared.any (fun e => s.args.head? = some e) || B.any fun t =>
        t.rel ∈ Spec.constraint54.1 && s.args.head? = t.args.head?)),
   ("55", types.any fun x => x.2 = .entity && types.contains (x.1, .activity)),
   ("56", B.any fun
      | ⟨.hadMember, [c, _], _⟩ => empty.contains c
      | _ => false)]

/-- **The fast method.** -/
def fastValid (I : Inst) : Bool :=
  match mergeAll (core (expand I)) with
  | none => false
  | some B => (failures B).all fun f => !f.2

/-- **The fast method for documents**: every instance by itself, and no bundle named twice. -/
def docFastValid (D : Doc) : Bool :=
  fastValid D.top && D.bundles.all (fun b => fastValid b.2) && decide (D.bundles.map (·.1)).Nodup

/-! ## Well-formed input -/

/-- The statement has the arity of its relation; `-` is left, after the definitions, only where
Table 3 lets it stay (the plan of an association; the activity, generation and usage of a
derivation without activity); and no existential variable of the input stands where `-` could stay
(as a plan, as the activity of a derivation, or as the generation or usage of a derivation without
activity). -/
def wellFormedStmt : Stmt → Bool
  | ⟨.entity, a, _⟩ | ⟨.agent, a, _⟩ => a.length = 1 && a.all (· ≠ .ph)
  | ⟨.activity, a, _⟩ | ⟨.wasInformedBy, a, _⟩ | ⟨.wasAttributedTo, a, _⟩
  | ⟨.wasInfluencedBy, a, _⟩ => a.length = 3 && a.all (· ≠ .ph)
  | ⟨.wasGeneratedBy, a, _⟩ | ⟨.used, a, _⟩ | ⟨.wasInvalidatedBy, a, _⟩
  | ⟨.actedOnBehalfOf, a, _⟩ => a.length = 4 && a.all (· ≠ .ph)
  | ⟨.wasStartedBy, a, _⟩ | ⟨.wasEndedBy, a, _⟩ => a.length = 5 && a.all (· ≠ .ph)
  | ⟨.alternateOf, a, _⟩ | ⟨.specializationOf, a, _⟩ | ⟨.hadMember, a, _⟩ =>
    a.length = 2 && a.all (· ≠ .ph)
  | ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], _⟩ =>
    id ≠ .ph && e2 ≠ .ph && e1 ≠ .ph && !isVar a &&
      if a = .ph then !isVar g && !isVar u else g ≠ .ph && u ≠ .ph
  | ⟨.wasAssociatedWith, [id, a, ag, pl], _⟩ => id ≠ .ph && a ≠ .ph && ag ≠ .ph && !isVar pl
  | _ => false
where
  isVar : Term → Bool
    | .var _ => true
    | _ => false

/-- After the definitions, every statement is well-formed. An instance read from PROV-N always is,
unless a mandatory argument is missing. -/
def wellFormed (I : Inst) : Bool := (expand I).all wellFormedStmt

end Prov
