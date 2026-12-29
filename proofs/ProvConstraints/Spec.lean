import ProvConstraints.Syntax

/-!
# The rules of W3C PROV-CONSTRAINTS, one definition per clause

Source: <https://www.w3.org/TR/2013/REC-prov-constraints-20130430/>. Each definition quotes the
sentence it copies, so a person can compare the two line by line. **No proof checks this file
against the specification; that comparison is a person's job.** Nothing here is about the fast
method.

A rule is data: a list of hypothesis patterns and a conclusion. A quoted name such as `"_a1"`
is a variable of the rule, scoped to that rule. In the attribute position of a pattern:

* `any` matches every attribute list and stands for the `_attrs` of the specification;
* `attrs` is the variable `attrs`, for the rules that carry it to their conclusion;
* `has x` is the list pattern `[prov:type='...']`. It is read as "the list contains x";
* `none` is `[]` in a conclusion.

Reading of attributes in "the conclusion holds". A conclusion with attributes `attrs` holds when
the instance has the statement with *at least* these attributes. Read as equality of lists,
normalization would not terminate on `entity(e1,[a=1])`, `entity(e2,[b=2])`,
`specializationOf(e2,e1)`: inference 21 adds `entity(e2,[a=1])`, constraint 22 merges it into
`entity(e2,[b=2,a=1])`, and 21 would apply again. The proof in Appendix A of the specification,
which treats each attribute as a separate fact, uses the reading taken here; so does PROV-SEM,
section 4.2.
-/

namespace Prov

/-! ## Patterns -/

/-- A term of a rule: a variable of the rule, or the placeholder `-`. -/
inductive PTerm where
  | v (name : String)
  | ph
  deriving DecidableEq, Repr

instance : Coe String PTerm := ⟨.v⟩

/-- The attribute position of a pattern. -/
inductive PAttrs where
  | any
  | attrs
  | has (a : Attr)
  | none
  deriving DecidableEq, Repr

/-- A statement pattern. -/
structure Pat where
  rel : Rel
  args : List PTerm
  attrs : PAttrs
  deriving Repr

namespace Pat
def entity (id : PTerm) (A : PAttrs) : Pat := ⟨.entity, [id], A⟩
def activity (id t1 t2 : PTerm) (A : PAttrs) : Pat := ⟨.activity, [id, t1, t2], A⟩
def agent (id : PTerm) (A : PAttrs) : Pat := ⟨.agent, [id], A⟩
def wasGeneratedBy (id e a t : PTerm) (A : PAttrs) : Pat := ⟨.wasGeneratedBy, [id, e, a, t], A⟩
def used (id a e t : PTerm) (A : PAttrs) : Pat := ⟨.used, [id, a, e, t], A⟩
def wasInformedBy (id a2 a1 : PTerm) (A : PAttrs) : Pat := ⟨.wasInformedBy, [id, a2, a1], A⟩
def wasStartedBy (id a2 e a1 t : PTerm) (A : PAttrs) : Pat := ⟨.wasStartedBy, [id, a2, e, a1, t], A⟩
def wasEndedBy (id a2 e a1 t : PTerm) (A : PAttrs) : Pat := ⟨.wasEndedBy, [id, a2, e, a1, t], A⟩
def wasInvalidatedBy (id e a t : PTerm) (A : PAttrs) : Pat := ⟨.wasInvalidatedBy, [id, e, a, t], A⟩
def wasDerivedFrom (id e2 e1 a g u : PTerm) (A : PAttrs) : Pat :=
  ⟨.wasDerivedFrom, [id, e2, e1, a, g, u], A⟩
def wasAttributedTo (id e ag : PTerm) (A : PAttrs) : Pat := ⟨.wasAttributedTo, [id, e, ag], A⟩
def wasAssociatedWith (id a ag pl : PTerm) (A : PAttrs) : Pat :=
  ⟨.wasAssociatedWith, [id, a, ag, pl], A⟩
def actedOnBehalfOf (id ag2 ag1 a : PTerm) (A : PAttrs) : Pat :=
  ⟨.actedOnBehalfOf, [id, ag2, ag1, a], A⟩
def wasInfluencedBy (id o2 o1 : PTerm) (A : PAttrs) : Pat := ⟨.wasInfluencedBy, [id, o2, o1], A⟩
def alternateOf (e2 e1 : PTerm) : Pat := ⟨.alternateOf, [e2, e1], .any⟩
def specializationOf (e2 e1 : PTerm) : Pat := ⟨.specializationOf, [e2, e1], .any⟩
def hadMember (c e : PTerm) : Pat := ⟨.hadMember, [c, e], .any⟩
end Pat

/-- The value of a rule's term under an assignment of terms to its variables. -/
def PTerm.inst (θ : String → Term) : PTerm → Term
  | .v x => θ x
  | .ph => .ph

/-- Statement `s` is the hypothesis pattern `p` under `θ`, with `A` for the variable `attrs`. -/
def Pat.Matches (p : Pat) (θ : String → Term) (A : List Attr) (s : Stmt) : Prop :=
  s.rel = p.rel ∧ s.args = p.args.map (PTerm.inst θ) ∧
    match p.attrs with
    | .any => True
    | .none => True
    | .attrs => s.attrs = A
    | .has x => x ∈ s.attrs

/-- `I` contains every hypothesis of a rule, and the variables that "MUST NOT be a
placeholder" are not. -/
def Fires (I : Inst) (nonPh : List String) (hyps : List Pat) (θ : String → Term)
    (A : List Attr) : Prop :=
  (∀ x ∈ nonPh, θ x ≠ .ph) ∧ ∀ p ∈ hyps, ∃ s ∈ I, p.Matches θ A s

/-- The variables of a list of patterns. -/
def patVars (ps : List Pat) : List String :=
  ps.flatMap fun p => p.args.filterMap fun
    | .v x => some x
    | .ph => none

/-! ## Definitions 1 to 4: optional parameters

In the input a missing identifier or parameter is written `ph`, that is `-`. -/

/-- **Definition 1 (optional-identifiers).** "For each r in { used, wasGeneratedBy,
wasInvalidatedBy, wasInfluencedBy, wasStartedBy, wasEndedBy, wasInformedBy, wasDerivedFrom,
wasAttributedTo, wasAssociatedWith, actedOnBehalfOf}, the following definitional rules hold:
r(a1,...,an) IF AND ONLY IF there exists id such that r(id; a1,...,an).
r(-; a1,...,an) IF AND ONLY IF there exists id such that r(id; a1,...,an)." -/
def definition1 : List Rel :=
  [.used, .wasGeneratedBy, .wasInvalidatedBy, .wasInfluencedBy, .wasStartedBy, .wasEndedBy,
   .wasInformedBy, .wasDerivedFrom, .wasAttributedTo, .wasAssociatedWith, .actedOnBehalfOf]

/-! **Definition 2 (optional-attributes)** ("entity(id) IF AND ONLY IF entity(id,[])", ...) and
**Definition 3 (definition-short-forms)** ("activity(id,attrs) IF AND ONLY IF
activity(id,-,-,attrs)", ...) are notation: a `Stmt` always has all its positions and an
attribute list, and whoever builds it writes `ph` and `[]` for what is left out. -/

/-- **Table 3 / Definition 4 (optional-placeholders).** Which positions of `args` other than the
identifier are expandable, given the statement's arguments. "activity(id,-,t2,attrs) IF AND ONLY
IF there exists t1 such that activity(id,t1,t2,attrs)"; the same for t2; "For each r in { used,
wasGeneratedBy, wasStartedBy, wasEndedBy, wasInvalidatedBy, wasAssociatedWith, actedOnBehalfOf },
if the ith parameter of r is an expandable parameter of r as specified in Table 3 then the
following definition holds: r(a0;...,ai-1, -, ai+1, ...,an) IF AND ONLY IF there exists a' such
that r(a0;...,ai-1,a',ai+1,...,an)"; "If a is not the placeholder -, and u is any term, then
...: wasDerivedFrom(id; e2,e1,a,-,u,attrs) IF AND ONLY IF there exists g such that
wasDerivedFrom(id; e2,e1,a,g,u,attrs)", and the same for u.

Table 3, expandable: used e,t; wasGeneratedBy a,t; wasStartedBy e,a1,t; wasEndedBy e,a1,t;
wasInvalidatedBy a,t; wasDerivedFrom g,u where a is not placeholder; wasAssociatedWith ag;
actedOnBehalfOf a. Not expandable: wasDerivedFrom g,u without a, and a; wasAssociatedWith pl. -/
def definition4 : Rel → List Term → List Nat
  | .activity, _ => [1, 2]
  | .used, _ => [2, 3]
  | .wasGeneratedBy, _ => [2, 3]
  | .wasStartedBy, _ => [2, 3, 4]
  | .wasEndedBy, _ => [2, 3, 4]
  | .wasInvalidatedBy, _ => [2, 3]
  | .wasDerivedFrom, [_, _, _, a, _, _] => if a = .ph then [] else [4, 5]
  | .wasAssociatedWith, _ => [2]
  | .actedOnBehalfOf, _ => [3]
  | _, _ => []

/-- Replaces `-` at the listed positions by the variables `n`, `n+1`, ...; `i` is the position
of the head of the list. Returns the next unused variable. -/
def expandArgs (positions : List Nat) (i n : Nat) : List Term → List Term × Nat
  | [] => ([], n)
  | t :: ts =>
    if t = .ph ∧ i ∈ positions then
      let r := expandArgs positions (i + 1) (n + 1) ts
      (.var n :: r.1, r.2)
    else
      let r := expandArgs positions (i + 1) n ts
      (t :: r.1, r.2)

/-- All expandable positions of a statement: Definition 1 for the identifier, Definition 4. -/
def expandable (s : Stmt) : List Nat :=
  (if s.rel ∈ definition1 then [0] else []) ++ definition4 s.rel s.args

/-- Definitions 1 to 4 applied to a list of statements. "Thus, before proceeding to apply other
definitions or inferences, most occurrences of - are to be replaced by fresh existential
variables, distinct from any others occurring in the instance." -/
def expandFrom (n : Nat) : Inst → Inst
  | [] => []
  | s :: I =>
    let r := expandArgs (expandable s) 0 n s.args
    { s with args := r.1 } :: expandFrom r.2 I

/-- A number above every variable of a term. -/
def Term.bound : Term → Nat
  | .var n => n + 1
  | _ => 0

/-- A number above every variable of an instance. -/
def Inst.bound (I : Inst) : Nat :=
  I.foldr (fun s n => max (s.args.foldr (fun t m => max t.bound m) 0) n) 0

/-- Step 1 of normalization (section 7.1): "Apply all definitions to I by replacing each defined
statement by its definition (possibly introducing fresh existential variables in the process),
yielding an instance I1." -/
def expand (I : Inst) : Inst := expandFrom I.bound I

/-! ## Inferences 5 to 21 -/

/-- "IF hyp1 and ... and hypk THEN there exists a1 and ... and am such that concl1 and ... and
concln." The existential variables are the variables of `concl` that are not in `hyps`. -/
structure Inference where
  /-- Variables that the rule says are not placeholders. -/
  nonPh : List String := []
  hyps : List Pat
  concl : List Pat

namespace Spec
open Pat PAttrs

/-- **Inference 5 (communication-generation-use-inference).** "IF wasInformedBy(_id; a2,a1,_attrs)
THEN there exist e, _gen, _t1, _use, and _t2, such that wasGeneratedBy(_gen; e,a1,_t1,[]) and
used(_use; a2,e,_t2,[]) hold." -/
def inference5 : Inference where
  hyps := [wasInformedBy "_id" "a2" "a1" any]
  concl := [wasGeneratedBy "_gen" "e" "a1" "_t1" none, used "_use" "a2" "e" "_t2" none]

/-- **Inference 6 (generation-use-communication-inference).** "IF wasGeneratedBy(_gen;
e,a1,_t1,_attrs1) and used(_use; a2,e,_t2,_attrs2) hold THEN there exists _id such that
wasInformedBy(_id; a2,a1,[])" -/
def inference6 : Inference where
  hyps := [wasGeneratedBy "_gen" "e" "a1" "_t1" any, used "_use" "a2" "e" "_t2" any]
  concl := [wasInformedBy "_id" "a2" "a1" none]

/-- **Inference 7 (entity-generation-invalidation-inference).** "IF entity(e,_attrs) THEN there
exist _gen, _a1, _t1, _inv, _a2, and _t2 such that wasGeneratedBy(_gen; e,_a1,_t1,[]) and
wasInvalidatedBy(_inv; e,_a2,_t2,[])." -/
def inference7 : Inference where
  hyps := [entity "e" any]
  concl := [wasGeneratedBy "_gen" "e" "_a1" "_t1" none, wasInvalidatedBy "_inv" "e" "_a2" "_t2" none]

/-- **Inference 8 (activity-start-end-inference).** "IF activity(a,t1,t2,_attrs) THEN there exist
_start, _e1, _a1, _end, _a2, and _e2 such that wasStartedBy(_start; a,_e1,_a1,t1,[]) and
wasEndedBy(_end; a,_e2,_a2,t2,[])." -/
def inference8 : Inference where
  hyps := [activity "a" "t1" "t2" any]
  concl := [wasStartedBy "_start" "a" "_e1" "_a1" "t1" none, wasEndedBy "_end" "a" "_e2" "_a2" "t2" none]

/-- **Inference 9 (wasStartedBy-inference).** "IF wasStartedBy(_id; _a,e1,a1,_t,_attrs), THEN
there exist _gen and _t1 such that wasGeneratedBy(_gen; e1,a1,_t1,[])." -/
def inference9 : Inference where
  hyps := [wasStartedBy "_id" "_a" "e1" "a1" "_t" any]
  concl := [wasGeneratedBy "_gen" "e1" "a1" "_t1" none]

/-- **Inference 10 (wasEndedBy-inference).** "IF wasEndedBy(_id; _a,e1,a1,_t,_attrs), THEN there
exist _gen and _t1 such that wasGeneratedBy(_gen; e1,a1,_t1,[])." -/
def inference10 : Inference where
  hyps := [wasEndedBy "_id" "_a" "e1" "a1" "_t" any]
  concl := [wasGeneratedBy "_gen" "e1" "a1" "_t1" none]

/-- **Inference 11 (derivation-generation-use-inference).** "In this inference, none of a, gen2 or
use1 can be placeholders -. IF wasDerivedFrom(_id; e2,e1,a,gen2,use1,_attrs), THEN there exists
_t1 and _t2 such that used(use1; a,e1,_t1,[]) and wasGeneratedBy(gen2; e2,a,_t2,[])." -/
def inference11 : Inference where
  nonPh := ["a", "gen2", "use1"]
  hyps := [wasDerivedFrom "_id" "e2" "e1" "a" "gen2" "use1" any]
  concl := [used "use1" "a" "e1" "_t1" none, wasGeneratedBy "gen2" "e2" "a" "_t2" none]

/-- **Inference 12 (revision-is-alternate-inference).** "In this inference, any of _a, _g or _u MAY
be placeholders. IF wasDerivedFrom(_id; e2,e1,_a,_g,_u,[prov:type='prov:Revision']), THEN
alternateOf(e2,e1)." -/
def inference12 : Inference where
  hyps := [wasDerivedFrom "_id" "e2" "e1" "_a" "_g" "_u" (has revision)]
  concl := [alternateOf "e2" "e1"]

/-- **Inference 13 (attribution-inference).** "IF wasAttributedTo(_att; e,ag,_attrs) THEN there
exist a, _t, _gen, _assoc, _pl, such that wasGeneratedBy(_gen; e,a,_t,[]) and
wasAssociatedWith(_assoc; a,ag,_pl,[])." -/
def inference13 : Inference where
  hyps := [wasAttributedTo "_att" "e" "ag" any]
  concl := [wasGeneratedBy "_gen" "e" "a" "_t" none, wasAssociatedWith "_assoc" "a" "ag" "_pl" none]

/-- **Inference 14 (delegation-inference).** "IF actedOnBehalfOf(_id; ag1, ag2, a, _attrs) THEN
there exist _id1, _pl1, _id2, and _pl2 such that wasAssociatedWith(_id1; a, ag1, _pl1, []) and
wasAssociatedWith(_id2; a, ag2, _pl2, [])." -/
def inference14 : Inference where
  hyps := [actedOnBehalfOf "_id" "ag1" "ag2" "a" any]
  concl := [wasAssociatedWith "_id1" "a" "ag1" "_pl1" none, wasAssociatedWith "_id2" "a" "ag2" "_pl2" none]

/-- **Inference 15 (influence-inference)**, ten rules in the order of the specification:
"IF wasGeneratedBy(id; e,a,_t,attrs) THEN wasInfluencedBy(id; e, a, attrs)."
"IF used(id; a,e,_t,attrs) THEN wasInfluencedBy(id; a, e, attrs)."
"IF wasInformedBy(id; a2,a1,attrs) THEN wasInfluencedBy(id; a2, a1, attrs)."
"IF wasStartedBy(id; a2,e,_a1,_t,attrs) THEN wasInfluencedBy(id; a2, e, attrs)."
"IF wasEndedBy(id; a2,e,_a1,_t,attrs) THEN wasInfluencedBy(id; a2, e, attrs)."
"IF wasInvalidatedBy(id; e,a,_t,attrs) THEN wasInfluencedBy(id; e, a, attrs)."
"IF wasDerivedFrom(id; e2, e1, _a, _g, _u, attrs) THEN wasInfluencedBy(id; e2, e1, attrs). Here,
_a, _g, _u MAY be placeholders -."
"IF wasAttributedTo(id; e,ag,attrs) THEN wasInfluencedBy(id; e, ag, attrs)."
"IF wasAssociatedWith(id; a,ag,_pl,attrs) THEN wasInfluencedBy(id; a, ag, attrs). Here, _pl MAY be
a placeholder -."
"IF actedOnBehalfOf(id; ag2,ag1,_a,attrs) THEN wasInfluencedBy(id; ag2, ag1, attrs)." -/
def inference15 : List Inference := [
  { hyps := [wasGeneratedBy "id" "e" "a" "_t" attrs],
    concl := [wasInfluencedBy "id" "e" "a" attrs] },
  { hyps := [used "id" "a" "e" "_t" attrs],
    concl := [wasInfluencedBy "id" "a" "e" attrs] },
  { hyps := [wasInformedBy "id" "a2" "a1" attrs],
    concl := [wasInfluencedBy "id" "a2" "a1" attrs] },
  { hyps := [wasStartedBy "id" "a2" "e" "_a1" "_t" attrs],
    concl := [wasInfluencedBy "id" "a2" "e" attrs] },
  { hyps := [wasEndedBy "id" "a2" "e" "_a1" "_t" attrs],
    concl := [wasInfluencedBy "id" "a2" "e" attrs] },
  { hyps := [wasInvalidatedBy "id" "e" "a" "_t" attrs],
    concl := [wasInfluencedBy "id" "e" "a" attrs] },
  { hyps := [wasDerivedFrom "id" "e2" "e1" "_a" "_g" "_u" attrs],
    concl := [wasInfluencedBy "id" "e2" "e1" attrs] },
  { hyps := [wasAttributedTo "id" "e" "ag" attrs],
    concl := [wasInfluencedBy "id" "e" "ag" attrs] },
  { hyps := [wasAssociatedWith "id" "a" "ag" "_pl" attrs],
    concl := [wasInfluencedBy "id" "a" "ag" attrs] },
  { hyps := [actedOnBehalfOf "id" "ag2" "ag1" "_a" attrs],
    concl := [wasInfluencedBy "id" "ag2" "ag1" attrs] }]

/-- **Inference 16 (alternate-reflexive).** "IF entity(e) THEN alternateOf(e,e)." -/
def inference16 : Inference where
  hyps := [entity "e" any]
  concl := [alternateOf "e" "e"]

/-- **Inference 17 (alternate-transitive).** "IF alternateOf(e1,e2) and alternateOf(e2,e3) THEN
alternateOf(e1,e3)." -/
def inference17 : Inference where
  hyps := [alternateOf "e1" "e2", alternateOf "e2" "e3"]
  concl := [alternateOf "e1" "e3"]

/-- **Inference 18 (alternate-symmetric).** "IF alternateOf(e1,e2) THEN alternateOf(e2,e1)." -/
def inference18 : Inference where
  hyps := [alternateOf "e1" "e2"]
  concl := [alternateOf "e2" "e1"]

/-- **Inference 19 (specialization-transitive).** "IF specializationOf(e1,e2) and
specializationOf(e2,e3) THEN specializationOf(e1,e3)." -/
def inference19 : Inference where
  hyps := [specializationOf "e1" "e2", specializationOf "e2" "e3"]
  concl := [specializationOf "e1" "e3"]

/-- **Inference 20 (specialization-alternate-inference).** "IF specializationOf(e1,e2) THEN
alternateOf(e1,e2)." -/
def inference20 : Inference where
  hyps := [specializationOf "e1" "e2"]
  concl := [alternateOf "e1" "e2"]

/-- **Inference 21 (specialization-attributes-inference).** "IF entity(e1, attrs) and
specializationOf(e2,e1), THEN entity(e2, attrs)." -/
def inference21 : Inference where
  hyps := [entity "e1" attrs, specializationOf "e2" "e1"]
  concl := [entity "e2" attrs]

/-- Inferences 5 to 21. -/
def inferences : List Inference :=
  [inference5, inference6, inference7, inference8, inference9, inference10, inference11,
   inference12, inference13, inference14] ++ inference15 ++
  [inference16, inference17, inference18, inference19, inference20, inference21]

/-! ## Uniqueness constraints 22 to 29 -/

/-- **Constraint 22 (key-object).** "The identifier field id is a KEY for the entity(id,attrs)
statement. The identifier field id is a KEY for the activity(id,t1,t2,attrs) statement. The
identifier field id is a KEY for the agent(id,attrs) statement." -/
def constraint22 : List Rel := [.entity, .activity, .agent]

/-- **Constraint 23 (key-properties).** "The identifier field id is a KEY for the" statement of
"wasGeneratedBy(id; e,a,t,attrs)", "used(id; a,e,t,attrs)", "wasInformedBy(id; a2,a1,attrs)",
"wasStartedBy(id; a2,e,a1,t,attrs)", "wasEndedBy(id; a2,e,a1,t,attrs)",
"wasInvalidatedBy(id; e,a,t,attrs)", "wasDerivedFrom(id; e2, e1, a, g2, u1, attrs)",
"wasAttributedTo(id; e,ag,attr)", "wasAssociatedWith(id; a,ag,pl,attrs)",
"actedOnBehalfOf(id; ag2,ag1,a,attrs)", "wasInfluencedBy(id; o2,o1,attrs)". -/
def constraint23 : List Rel :=
  [.wasGeneratedBy, .used, .wasInformedBy, .wasStartedBy, .wasEndedBy, .wasInvalidatedBy,
   .wasDerivedFrom, .wasAttributedTo, .wasAssociatedWith, .actedOnBehalfOf, .wasInfluencedBy]

/-- The relations whose identifier is a key. -/
def keyRelations : List Rel := constraint22 ++ constraint23

end Spec

/-- "IF hyp1 and ... and hypn THEN t = u." -/
structure Uniqueness where
  hyps : List Pat
  left : String
  right : String

namespace Spec
open Pat PAttrs

/-- **Constraint 24 (unique-generation).** "IF wasGeneratedBy(gen1; e,a,_t1,_attrs1) and
wasGeneratedBy(gen2; e,a,_t2,_attrs2), THEN gen1 = gen2." -/
def constraint24 : Uniqueness where
  hyps := [wasGeneratedBy "gen1" "e" "a" "_t1" any, wasGeneratedBy "gen2" "e" "a" "_t2" any]
  left := "gen1"
  right := "gen2"

/-- **Constraint 25 (unique-invalidation).** "IF wasInvalidatedBy(inv1; e,a,_t1,_attrs1) and
wasInvalidatedBy(inv2; e,a,_t2,_attrs2), THEN inv1 = inv2." -/
def constraint25 : Uniqueness where
  hyps := [wasInvalidatedBy "inv1" "e" "a" "_t1" any, wasInvalidatedBy "inv2" "e" "a" "_t2" any]
  left := "inv1"
  right := "inv2"

/-- **Constraint 26 (unique-wasStartedBy).** "IF wasStartedBy(start1; a,_e1,a0,_t1,_attrs1) and
wasStartedBy(start2; a,_e2,a0,_t2,_attrs2), THEN start1 = start2." -/
def constraint26 : Uniqueness where
  hyps := [wasStartedBy "start1" "a" "_e1" "a0" "_t1" any, wasStartedBy "start2" "a" "_e2" "a0" "_t2" any]
  left := "start1"
  right := "start2"

/-- **Constraint 27 (unique-wasEndedBy).** "IF wasEndedBy(end1; a,_e1,a0,_t1,_attrs1) and
wasEndedBy(end2; a,_e2,a0,_t2,_attrs2), THEN end1 = end2." -/
def constraint27 : Uniqueness where
  hyps := [wasEndedBy "end1" "a" "_e1" "a0" "_t1" any, wasEndedBy "end2" "a" "_e2" "a0" "_t2" any]
  left := "end1"
  right := "end2"

/-- **Constraint 28 (unique-startTime).** "IF activity(a2,t1,_t2,_attrs) and
wasStartedBy(_start; a2,_e,_a1,t,_attrs), THEN t1=t." (The specification writes `_attrs` twice;
it is read as two "do not care" positions, as in constraint 29.) -/
def constraint28 : Uniqueness where
  hyps := [activity "a2" "t1" "_t2" any, wasStartedBy "_start" "a2" "_e" "_a1" "t" any]
  left := "t1"
  right := "t"

/-- **Constraint 29 (unique-endTime).** "IF activity(a2,_t1,t2,_attrs) and
wasEndedBy(_end; a2,_e,_a1,t,_attrs1), THEN t2 = t." -/
def constraint29 : Uniqueness where
  hyps := [activity "a2" "_t1" "t2" any, wasEndedBy "_end" "a2" "_e" "_a1" "t" any]
  left := "t2"
  right := "t"

/-- Constraints 24 to 29. -/
def uniqueness : List Uniqueness :=
  [constraint24, constraint25, constraint26, constraint27, constraint28, constraint29]

end Spec

/-! ## Normalization (sections 2.4, 6.1 and 7.1) -/

/-- "the entire conclusion does not already hold (for some y1,...,ym)": some assignment `θ'`
that agrees with `θ` on the variables of the hypotheses makes every conclusion a statement of the
instance, with at least the attributes asked for. -/
def Inference.ConclusionHolds (r : Inference) (I : Inst) (θ : String → Term) (A : List Attr) : Prop :=
  ∃ θ' : String → Term, (∀ x ∈ patVars r.hyps, θ' x = θ x) ∧
    ∀ c ∈ r.concl, ∃ s ∈ I, s.rel = c.rel ∧ s.args = c.args.map (PTerm.inst θ') ∧
      (c.attrs = .attrs → ∀ a ∈ A, a ∈ s.attrs)

/-- Variable `n` occurs in `I`. -/
def Inst.HasVar (I : Inst) (n : Nat) : Prop := ∃ s ∈ I, .var n ∈ s.args

/-- `θ'` extends `θ` by "fresh existential variables y1,...,ym": different variables that do not
occur in the instance. -/
def Inference.FreshExtension (r : Inference) (I : Inst) (θ θ' : String → Term) : Prop :=
  (∀ x ∈ patVars r.hyps, θ' x = θ x) ∧
  ∃ f : String → Nat,
    (∀ x ∈ patVars r.concl, x ∉ patVars r.hyps → θ' x = .var (f x) ∧ ¬ I.HasVar (f x)) ∧
    (∀ x ∈ patVars r.concl, x ∉ patVars r.hyps → ∀ y ∈ patVars r.concl, y ∉ patVars r.hyps →
      f x = f y → x = y)

/-- The statement a conclusion adds. -/
def Pat.toStmt (c : Pat) (θ : String → Term) (A : List Attr) : Stmt :=
  ⟨c.rel, c.args.map (PTerm.inst θ), if c.attrs = .attrs then A else []⟩

/-- One application of an inference, a uniqueness constraint or a key constraint. -/
inductive Step (I : Inst) : Inst → Prop
  /-- Section 2.4: "An inference ... can be applied by searching for any occurrences of
  A1 ∧ ... ∧ Ap in the instance and, for each such match for which the entire conclusion does not
  already hold (for some y1,...,ym), adding B1 ∧ ... ∧ Bk to the instance, generating fresh
  existential variables y1,...,ym." -/
  | infer (r : Inference) (hr : r ∈ Spec.inferences) (θ θ' : String → Term) (A : List Attr)
      (fires : Fires I r.nonPh r.hyps θ A) (new : ¬ r.ConclusionHolds I θ A)
      (fresh : r.FreshExtension I θ θ') :
      Step I (I ++ r.concl.map fun c => c.toStmt θ' A)
  /-- Section 2.4: "A uniqueness constraint ... can be applied by searching for an occurrence
  A1 ∧ ... ∧ Ap in the instance, and if one is found, unifying the terms t and t'. If successful,
  the resulting substitution is applied to the instance". Applying it to equal terms changes
  nothing and is not a step. -/
  | unique (r : Uniqueness) (hr : r ∈ Spec.uniqueness) (θ : String → Term) (A : List Attr)
      (fires : Fires I [] r.hyps θ A) (ne : θ r.left ≠ θ r.right) (S : Subst)
      (hS : unify (θ r.left) (θ r.right) = some S) :
      Step I (S.inst I)
  /-- Section 6.1: "Suppose r(a0; a1,...an,attrs1) and r(b0; b1,...bn,attrs2) hold in PROV instance
  I, where the key fields ak = bk are equal. Attempt to unify all of the corresponding parameters
  a0 = b0 and ... and an = bn. ... If unification succeeds with substitution S, then we remove
  r(a0; a1,...an,attrs1) and r(b0; b1,...bn,attrs2) from I, obtaining instance I', and return
  instance {r(S(a0); S(a1),...S(an),attrs1 ∪ attrs2)} ∪ S(I')." -/
  | merge (r : Rel) (hr : r ∈ Spec.keyRelations) (id : Term) (as bs : List Term)
      (A B : List Attr) (I' : Inst)
      (occ : I.Perm (⟨r, id :: as, A⟩ :: ⟨r, id :: bs, B⟩ :: I')) (S : Subst)
      (hS : unifyAll ((id :: as).zip (id :: bs)) = some S) :
      Step I (S.stmt ⟨r, id :: as, A ++ B⟩ :: S.inst I')

/-- "If unification fails, then the constraint is unsatisfiable, so application of the constraint
to I fails." -/
inductive Fails (I : Inst) : Prop
  | unique (r : Uniqueness) (hr : r ∈ Spec.uniqueness) (θ : String → Term) (A : List Attr)
      (fires : Fires I [] r.hyps θ A) (hS : unify (θ r.left) (θ r.right) = none)
  | merge (r : Rel) (hr : r ∈ Spec.keyRelations) (id : Term) (as bs : List Term)
      (A B : List Attr) (I' : Inst)
      (occ : I.Perm (⟨r, id :: as, A⟩ :: ⟨r, id :: bs, B⟩ :: I'))
      (hS : unifyAll ((id :: as).zip (id :: bs)) = none)

/-- Any number of steps. -/
inductive Steps : Inst → Inst → Prop
  | refl (I : Inst) : Steps I I
  | tail {I J K : Inst} : Steps I J → Step J K → Steps I K

/-- Section 7.1: "If no definitions, inferences, or uniqueness constraints can be applied to
instance I3, then I3 is the normal form of I." The algorithm there fixes an order (all inferences,
then all uniqueness constraints, again until nothing applies) and says that it terminates
"independently of the order in which inferences and constraints are applied"; no order is fixed
here. -/
def NormalFormOf (I N : Inst) : Prop :=
  Steps (expand I) N ∧ (∀ J, ¬ Step N J) ∧ ¬ Fails N

/-! ## Event ordering constraints 30 to 49 -/

/-- "IF hyp1 and ... and hypn THEN evt1 precedes/strictly precedes evt2." -/
structure Ordering where
  nonPh : List String := []
  hyps : List Pat
  first : String
  strict : Bool := false
  second : String

namespace Spec
open Pat PAttrs

/-- **Constraint 30 (start-precedes-end).** "IF wasStartedBy(start; a,_e1,_a1,_t1,_attrs1) and
wasEndedBy(end; a,_e2,_a2,_t2,_attrs2) THEN start precedes end." -/
def constraint30 : Ordering where
  hyps := [wasStartedBy "start" "a" "_e1" "_a1" "_t1" any, wasEndedBy "end" "a" "_e2" "_a2" "_t2" any]
  first := "start"
  second := "end"

/-- **Constraint 31 (start-start-ordering).** "IF wasStartedBy(start1; a,_e1,_a1,_t1,_attrs1) and
wasStartedBy(start2; a,_e2,_a2,_t2,_attrs2) THEN start1 precedes start2." -/
def constraint31 : Ordering where
  hyps := [wasStartedBy "start1" "a" "_e1" "_a1" "_t1" any,
           wasStartedBy "start2" "a" "_e2" "_a2" "_t2" any]
  first := "start1"
  second := "start2"

/-- **Constraint 32 (end-end-ordering).** "IF wasEndedBy(end1; a,_e1,_a1,_t1,_attrs1) and
wasEndedBy(end2; a,_e2,_a2,_t2,_attrs2) THEN end1 precedes end2." -/
def constraint32 : Ordering where
  hyps := [wasEndedBy "end1" "a" "_e1" "_a1" "_t1" any, wasEndedBy "end2" "a" "_e2" "_a2" "_t2" any]
  first := "end1"
  second := "end2"

/-- **Constraint 33 (usage-within-activity), 1.** "IF wasStartedBy(start; a,_e1,_a1,_t1,_attrs1)
and used(use; a,_e2,_t2,_attrs2) THEN start precedes use." -/
def constraint33_1 : Ordering where
  hyps := [wasStartedBy "start" "a" "_e1" "_a1" "_t1" any, used "use" "a" "_e2" "_t2" any]
  first := "start"
  second := "use"

/-- **Constraint 33 (usage-within-activity), 2.** "IF used(use; a,_e1,_t1,_attrs1) and
wasEndedBy(end; a,_e2,_a2,_t2,_attrs2) THEN use precedes end." -/
def constraint33_2 : Ordering where
  hyps := [used "use" "a" "_e1" "_t1" any, wasEndedBy "end" "a" "_e2" "_a2" "_t2" any]
  first := "use"
  second := "end"

/-- **Constraint 34 (generation-within-activity), 1.** "IF wasStartedBy(start; a,_e1,_a1,_t1,_attrs1)
and wasGeneratedBy(gen; _e2,a,_t2,_attrs2) THEN start precedes gen." -/
def constraint34_1 : Ordering where
  hyps := [wasStartedBy "start" "a" "_e1" "_a1" "_t1" any, wasGeneratedBy "gen" "_e2" "a" "_t2" any]
  first := "start"
  second := "gen"

/-- **Constraint 34 (generation-within-activity), 2.** "IF wasGeneratedBy(gen; _e,a,_t,_attrs) and
wasEndedBy(end; a,_e1,_a1,_t1,_attrs1) THEN gen precedes end." -/
def constraint34_2 : Ordering where
  hyps := [wasGeneratedBy "gen" "_e" "a" "_t" any, wasEndedBy "end" "a" "_e1" "_a1" "_t1" any]
  first := "gen"
  second := "end"

/-- **Constraint 35 (wasInformedBy-ordering).** "IF wasInformedBy(_id; a2,a1,_attrs) and
wasStartedBy(start; a1,_e1,_a1',_t1,_attrs1) and wasEndedBy(end; a2,_e2,_a2',_t2,_attrs2) THEN
start precedes end." -/
def constraint35 : Ordering where
  hyps := [wasInformedBy "_id" "a2" "a1" any, wasStartedBy "start" "a1" "_e1" "_a1'" "_t1" any,
           wasEndedBy "end" "a2" "_e2" "_a2'" "_t2" any]
  first := "start"
  second := "end"

/-- **Constraint 36 (generation-precedes-invalidation).** "IF wasGeneratedBy(gen; e,_a1,_t1,_attrs1)
and wasInvalidatedBy(inv; e,_a2,_t2,_attrs2) THEN gen precedes inv." -/
def constraint36 : Ordering where
  hyps := [wasGeneratedBy "gen" "e" "_a1" "_t1" any, wasInvalidatedBy "inv" "e" "_a2" "_t2" any]
  first := "gen"
  second := "inv"

/-- **Constraint 37 (generation-precedes-usage).** "IF wasGeneratedBy(gen; e,_a1,_t1,_attrs1) and
used(use; _a2,e,_t2,_attrs2) THEN gen precedes use." -/
def constraint37 : Ordering where
  hyps := [wasGeneratedBy "gen" "e" "_a1" "_t1" any, used "use" "_a2" "e" "_t2" any]
  first := "gen"
  second := "use"

/-- **Constraint 38 (usage-precedes-invalidation).** "IF used(use; _a1,e,_t1,_attrs1) and
wasInvalidatedBy(inv; e,_a2,_t2,_attrs2) THEN use precedes inv." -/
def constraint38 : Ordering where
  hyps := [used "use" "_a1" "e" "_t1" any, wasInvalidatedBy "inv" "e" "_a2" "_t2" any]
  first := "use"
  second := "inv"

/-- **Constraint 39 (generation-generation-ordering).** "IF wasGeneratedBy(gen1; e,_a1,_t1,_attrs1)
and wasGeneratedBy(gen2; e,_a2,_t2,_attrs2) THEN gen1 precedes gen2." -/
def constraint39 : Ordering where
  hyps := [wasGeneratedBy "gen1" "e" "_a1" "_t1" any, wasGeneratedBy "gen2" "e" "_a2" "_t2" any]
  first := "gen1"
  second := "gen2"

/-- **Constraint 40 (invalidation-invalidation-ordering).** "IF wasInvalidatedBy(inv1;
e,_a1,_t1,_attrs1) and wasInvalidatedBy(inv2; e,_a2,_t2,_attrs2) THEN inv1 precedes inv2." -/
def constraint40 : Ordering where
  hyps := [wasInvalidatedBy "inv1" "e" "_a1" "_t1" any, wasInvalidatedBy "inv2" "e" "_a2" "_t2" any]
  first := "inv1"
  second := "inv2"

/-- **Constraint 41 (derivation-usage-generation-ordering).** "In this constraint, _a, gen2, use1
MUST NOT be placeholders. IF wasDerivedFrom(_d; _e2,_e1,_a,gen2,use1,_attrs) THEN use1 precedes
gen2." -/
def constraint41 : Ordering where
  nonPh := ["_a", "gen2", "use1"]
  hyps := [wasDerivedFrom "_d" "_e2" "_e1" "_a" "gen2" "use1" any]
  first := "use1"
  second := "gen2"

/-- **Constraint 42 (derivation-generation-generation-ordering).** "In this constraint, any of _a,
_g, _u MAY be placeholders. IF wasDerivedFrom(_d; e2,e1,_a,_g,_u,attrs) and wasGeneratedBy(gen1;
e1,_a1,_t1,_attrs1) and wasGeneratedBy(gen2; e2,_a2,_t2,_attrs2) THEN gen1 strictly precedes
gen2." -/
def constraint42 : Ordering where
  hyps := [wasDerivedFrom "_d" "e2" "e1" "_a" "_g" "_u" any,
           wasGeneratedBy "gen1" "e1" "_a1" "_t1" any, wasGeneratedBy "gen2" "e2" "_a2" "_t2" any]
  first := "gen1"
  strict := true
  second := "gen2"

/-- **Constraint 43 (wasStartedBy-ordering), 1.** "IF wasGeneratedBy(gen; e,_a1,_t1,_attrs1) and
wasStartedBy(start; _a,e,_a2,_t2,_attrs2) THEN gen precedes start." -/
def constraint43_1 : Ordering where
  hyps := [wasGeneratedBy "gen" "e" "_a1" "_t1" any, wasStartedBy "start" "_a" "e" "_a2" "_t2" any]
  first := "gen"
  second := "start"

/-- **Constraint 43 (wasStartedBy-ordering), 2.** "IF wasStartedBy(start; _a,e,_a1,_t1,_attrs1) and
wasInvalidatedBy(inv; e,_a2,_t2,_attrs2) THEN start precedes inv." -/
def constraint43_2 : Ordering where
  hyps := [wasStartedBy "start" "_a" "e" "_a1" "_t1" any, wasInvalidatedBy "inv" "e" "_a2" "_t2" any]
  first := "start"
  second := "inv"

/-- **Constraint 44 (wasEndedBy-ordering), 1.** "IF wasGeneratedBy(gen; e,_a1,_t1,_attrs1) and
wasEndedBy(end; _a,e,_a2,_t2,_attrs2) THEN gen precedes end." -/
def constraint44_1 : Ordering where
  hyps := [wasGeneratedBy "gen" "e" "_a1" "_t1" any, wasEndedBy "end" "_a" "e" "_a2" "_t2" any]
  first := "gen"
  second := "end"

/-- **Constraint 44 (wasEndedBy-ordering), 2.** "IF wasEndedBy(end; _a,e,_a1,_t1,_attrs1) and
wasInvalidatedBy(inv; e,_a2,_t2,_attrs2) THEN end precedes inv." -/
def constraint44_2 : Ordering where
  hyps := [wasEndedBy "end" "_a" "e" "_a1" "_t1" any, wasInvalidatedBy "inv" "e" "_a2" "_t2" any]
  first := "end"
  second := "inv"

/-- **Constraint 45 (specialization-generation-ordering).** "IF specializationOf(e2,e1) and
wasGeneratedBy(gen1; e1,_a1,_t1,_attrs1) and wasGeneratedBy(gen2; e2,_a2,_t2,_attrs2) THEN gen1
precedes gen2." -/
def constraint45 : Ordering where
  hyps := [specializationOf "e2" "e1", wasGeneratedBy "gen1" "e1" "_a1" "_t1" any,
           wasGeneratedBy "gen2" "e2" "_a2" "_t2" any]
  first := "gen1"
  second := "gen2"

/-- **Constraint 46 (specialization-invalidation-ordering).** "IF specializationOf(e1,e2) and
wasInvalidatedBy(inv1; e1,_a1,_t1,_attrs1) and wasInvalidatedBy(inv2; e2,_a2,_t2,_attrs2) THEN inv1
precedes inv2." -/
def constraint46 : Ordering where
  hyps := [specializationOf "e1" "e2", wasInvalidatedBy "inv1" "e1" "_a1" "_t1" any,
           wasInvalidatedBy "inv2" "e2" "_a2" "_t2" any]
  first := "inv1"
  second := "inv2"

/-- **Constraint 47 (wasAssociatedWith-ordering), 1.** "In the following inferences, _pl MAY be a
placeholder -. IF wasAssociatedWith(_assoc; a,ag,_pl,_attrs) and wasStartedBy(start1;
a,_e1,_a1,_t1,_attrs1) and wasInvalidatedBy(inv2; ag,_a2,_t2,_attrs2) THEN start1 precedes
inv2." -/
def constraint47_1 : Ordering where
  hyps := [wasAssociatedWith "_assoc" "a" "ag" "_pl" any,
           wasStartedBy "start1" "a" "_e1" "_a1" "_t1" any,
           wasInvalidatedBy "inv2" "ag" "_a2" "_t2" any]
  first := "start1"
  second := "inv2"

/-- **Constraint 47 (wasAssociatedWith-ordering), 2.** "IF wasAssociatedWith(_assoc;
a,ag,_pl,_attrs) and wasGeneratedBy(gen1; ag,_a1,_t1,_attrs1) and wasEndedBy(end2;
a,_e2,_a2,_t2,_attrs2) THEN gen1 precedes end2." -/
def constraint47_2 : Ordering where
  hyps := [wasAssociatedWith "_assoc" "a" "ag" "_pl" any,
           wasGeneratedBy "gen1" "ag" "_a1" "_t1" any,
           wasEndedBy "end2" "a" "_e2" "_a2" "_t2" any]
  first := "gen1"
  second := "end2"

/-- **Constraint 47 (wasAssociatedWith-ordering), 3.** "IF wasAssociatedWith(_assoc;
a,ag,_pl,_attrs) and wasStartedBy(start1; a,_e1,_a1,_t1,_attrs1) and wasEndedBy(end2;
ag,_e2,_a2,_t2,_attrs2) THEN start1 precedes end2." -/
def constraint47_3 : Ordering where
  hyps := [wasAssociatedWith "_assoc" "a" "ag" "_pl" any,
           wasStartedBy "start1" "a" "_e1" "_a1" "_t1" any,
           wasEndedBy "end2" "ag" "_e2" "_a2" "_t2" any]
  first := "start1"
  second := "end2"

/-- **Constraint 47 (wasAssociatedWith-ordering), 4.** "IF wasAssociatedWith(_assoc;
a,ag,_pl,_attrs) and wasStartedBy(start1; ag,_e1,_a1,_t1,_attrs1) and wasEndedBy(end2;
a,_e2,_a2,_t2,_attrs2) THEN start1 precedes end2." -/
def constraint47_4 : Ordering where
  hyps := [wasAssociatedWith "_assoc" "a" "ag" "_pl" any,
           wasStartedBy "start1" "ag" "_e1" "_a1" "_t1" any,
           wasEndedBy "end2" "a" "_e2" "_a2" "_t2" any]
  first := "start1"
  second := "end2"

/-- **Constraint 48 (wasAttributedTo-ordering), 1.** "IF wasAttributedTo(_at; e,ag,_attrs) and
wasGeneratedBy(gen1; ag,_a1,_t1,_attrs1) and wasGeneratedBy(gen2; e,_a2,_t2,_attrs2) THEN gen1
precedes gen2." -/
def constraint48_1 : Ordering where
  hyps := [wasAttributedTo "_at" "e" "ag" any, wasGeneratedBy "gen1" "ag" "_a1" "_t1" any,
           wasGeneratedBy "gen2" "e" "_a2" "_t2" any]
  first := "gen1"
  second := "gen2"

/-- **Constraint 48 (wasAttributedTo-ordering), 2.** "IF wasAttributedTo(_at; e,ag,_attrs) and
wasStartedBy(start1; ag,_e1,_a1,_t1,_attrs1) and wasGeneratedBy(gen2; e,_a2,_t2,_attrs2) THEN
start1 precedes gen2." -/
def constraint48_2 : Ordering where
  hyps := [wasAttributedTo "_at" "e" "ag" any, wasStartedBy "start1" "ag" "_e1" "_a1" "_t1" any,
           wasGeneratedBy "gen2" "e" "_a2" "_t2" any]
  first := "start1"
  second := "gen2"

/-- **Constraint 49 (actedOnBehalfOf-ordering), 1.** "IF actedOnBehalfOf(_del; ag2,ag1,_a,_attrs)
and wasGeneratedBy(gen1; ag1,_a1,_t1,_attrs1) and wasInvalidatedBy(inv2; ag2,_a2,_t2,_attrs2) THEN
gen1 precedes inv2." -/
def constraint49_1 : Ordering where
  hyps := [actedOnBehalfOf "_del" "ag2" "ag1" "_a" any, wasGeneratedBy "gen1" "ag1" "_a1" "_t1" any,
           wasInvalidatedBy "inv2" "ag2" "_a2" "_t2" any]
  first := "gen1"
  second := "inv2"

/-- **Constraint 49 (actedOnBehalfOf-ordering), 2.** "IF actedOnBehalfOf(_del; ag2,ag1,_a,_attrs)
and wasStartedBy(start1; ag1,_e1,_a1,_t1,_attrs1) and wasEndedBy(end2; ag2,_e2,_a2,_t2,_attrs2)
THEN start1 precedes end2." -/
def constraint49_2 : Ordering where
  hyps := [actedOnBehalfOf "_del" "ag2" "ag1" "_a" any,
           wasStartedBy "start1" "ag1" "_e1" "_a1" "_t1" any,
           wasEndedBy "end2" "ag2" "_e2" "_a2" "_t2" any]
  first := "start1"
  second := "end2"

/-- Constraints 30 to 49. -/
def orderings : List Ordering :=
  [constraint30, constraint31, constraint32, constraint33_1, constraint33_2, constraint34_1,
   constraint34_2, constraint35, constraint36, constraint37, constraint38, constraint39,
   constraint40, constraint41, constraint42, constraint43_1, constraint43_2, constraint44_1,
   constraint44_2, constraint45, constraint46, constraint47_1, constraint47_2, constraint47_3,
   constraint47_4, constraint48_1, constraint48_2, constraint49_1, constraint49_2]

end Spec

/-- A directed graph with edges marked `false` for "precedes" and `true` for "strictly
precedes". -/
abbrev Graph (α : Type) := α → α → Bool → Prop

/-- There is a path, possibly empty, along edges of either kind. -/
inductive Graph.Reach {α : Type} (G : Graph α) : α → α → Prop
  | refl (x : α) : Reach G x x
  | tail {x y z : α} {s : Bool} : Reach G x y → G y z s → Reach G x z

/-- "a cycle in G that contains a 'strictly precedes' edge": a strict edge from `x` to `y` and a
path from `y` back to `x`. (With `x = y` the edge alone is the cycle.) -/
def Graph.StrictCycle {α : Type} (G : Graph α) : Prop := ∃ x y, G x y true ∧ G.Reach y x

/-- Section 7.1, step 2: "Apply all event ordering constraints to I' to build a graph G whose nodes
are event identifiers and edges are labeled by 'precedes' and 'strictly precedes' relationships
among events induced by the constraints." -/
def eventGraph (N : Inst) : Graph Term := fun x y s =>
  ∃ r ∈ Spec.orderings, ∃ θ A, Fires N r.nonPh r.hyps θ A ∧
    θ r.first = x ∧ θ r.second = y ∧ r.strict = s

/-! ## Typing: constraint 50 -/

/-- "typeOf(id) is a subset of {'entity', 'activity', 'agent', 'prov:Collection',
'prov:EmptyCollection'}." -/
inductive PType where
  | entity | activity | agent | collection | emptyCollection
  deriving DecidableEq, Repr

/-- "IF statement THEN 'type' ∈ typeOf(x) AND ..." -/
structure Typing where
  nonPh : List String := []
  hyp : Pat
  concl : List (String × PType)

namespace Spec
open Pat PAttrs

/-- **Constraint 50 (typing)**, in the order of the specification:
1. "IF entity(e,attrs) THEN 'entity' ∈ typeOf(e)."
2. "IF agent(ag,attrs) THEN 'agent' ∈ typeOf(ag)."
3. "IF activity(a,t1,t2,attrs) THEN 'activity' ∈ typeOf(a)."
4. "IF used(u; a,e,t,attrs) THEN 'activity' ∈ typeOf(a) AND 'entity' ∈ typeOf(e)."
5. "IF wasGeneratedBy(gen; e,a,t,attrs) THEN 'entity' ∈ typeOf(e) AND 'activity' ∈ typeOf(a)."
6. "IF wasInformedBy(id; a2,a1,attrs) THEN 'activity' ∈ typeOf(a2) AND 'activity' ∈ typeOf(a1)."
7. "IF wasStartedBy(id; a2,e,a1,t,attrs) THEN 'activity' ∈ typeOf(a2) AND 'entity' ∈ typeOf(e) AND
   'activity' ∈ typeOf(a1)."
8. "IF wasEndedBy(id; a2,e,a1,t,attrs) THEN 'activity' ∈ typeOf(a2) AND 'entity' ∈ typeOf(e) AND
   'activity' ∈ typeOf(a1)."
9. "IF wasInvalidatedBy(id; e,a,t,attrs) THEN 'entity' ∈ typeOf(e) AND 'activity' ∈ typeOf(a)."
10. "IF wasDerivedFrom(id; e2, e1, a, g2, u1, attrs) THEN 'entity' ∈ typeOf(e2) AND 'entity' ∈
   typeOf(e1) AND 'activity' ∈ typeOf(a). In this constraint, a, g2, and u1 MUST NOT be
   placeholders."
11. "IF wasDerivedFrom(id; e2, e1, -, -, -, attrs) THEN 'entity' ∈ typeOf(e2) AND 'entity' ∈
   typeOf(e1)."
12. "IF wasAttributedTo(id; e,ag,attr) THEN 'entity' ∈ typeOf(e) AND 'agent' ∈ typeOf(ag)."
13. "IF wasAssociatedWith(id; a,ag,pl,attrs) THEN 'activity' ∈ typeOf(a) AND 'agent' ∈ typeOf(ag)
   AND 'entity' ∈ typeOf(pl). In this constraint, pl MUST NOT be a placeholder."
14. "IF wasAssociatedWith(id; a,ag,-,attrs) THEN 'activity' ∈ typeOf(a) AND 'agent' ∈ typeOf(ag)."
15. "IF actedOnBehalfOf(id; ag2,ag1,a,attrs) THEN 'agent' ∈ typeOf(ag2) AND 'agent' ∈ typeOf(ag1)
   AND 'activity' ∈ typeOf(a)."
16. "IF alternateOf(e2, e1) THEN 'entity' ∈ typeOf(e2) AND 'entity' ∈ typeOf(e1)."
17. "IF specializationOf(e2, e1) THEN 'entity' ∈ typeOf(e2) AND 'entity' ∈ typeOf(e1)."
18. "IF hadMember(c,e) THEN 'prov:Collection' ∈ typeOf(c) AND 'entity' ∈ typeOf(c) AND 'entity' ∈
   typeOf(e)."
19. "IF entity(c,[prov:type='prov:EmptyCollection']) THEN 'entity' ∈ typeOf(c) AND
   'prov:Collection' ∈ typeOf(c) AND 'prov:EmptyCollection' ∈ typeOf(c)." -/
def constraint50 : List Typing := [
  { hyp := entity "e" any, concl := [("e", .entity)] },
  { hyp := agent "ag" any, concl := [("ag", .agent)] },
  { hyp := activity "a" "t1" "t2" any, concl := [("a", .activity)] },
  { hyp := used "u" "a" "e" "t" any, concl := [("a", .activity), ("e", .entity)] },
  { hyp := wasGeneratedBy "gen" "e" "a" "t" any, concl := [("e", .entity), ("a", .activity)] },
  { hyp := wasInformedBy "id" "a2" "a1" any, concl := [("a2", .activity), ("a1", .activity)] },
  { hyp := wasStartedBy "id" "a2" "e" "a1" "t" any,
    concl := [("a2", .activity), ("e", .entity), ("a1", .activity)] },
  { hyp := wasEndedBy "id" "a2" "e" "a1" "t" any,
    concl := [("a2", .activity), ("e", .entity), ("a1", .activity)] },
  { hyp := wasInvalidatedBy "id" "e" "a" "t" any, concl := [("e", .entity), ("a", .activity)] },
  { nonPh := ["a", "g2", "u1"], hyp := wasDerivedFrom "id" "e2" "e1" "a" "g2" "u1" any,
    concl := [("e2", .entity), ("e1", .entity), ("a", .activity)] },
  { hyp := wasDerivedFrom "id" "e2" "e1" .ph .ph .ph any,
    concl := [("e2", .entity), ("e1", .entity)] },
  { hyp := wasAttributedTo "id" "e" "ag" any, concl := [("e", .entity), ("ag", .agent)] },
  { nonPh := ["pl"], hyp := wasAssociatedWith "id" "a" "ag" "pl" any,
    concl := [("a", .activity), ("ag", .agent), ("pl", .entity)] },
  { hyp := wasAssociatedWith "id" "a" "ag" .ph any, concl := [("a", .activity), ("ag", .agent)] },
  { hyp := actedOnBehalfOf "id" "ag2" "ag1" "a" any,
    concl := [("ag2", .agent), ("ag1", .agent), ("a", .activity)] },
  { hyp := alternateOf "e2" "e1", concl := [("e2", .entity), ("e1", .entity)] },
  { hyp := specializationOf "e2" "e1", concl := [("e2", .entity), ("e1", .entity)] },
  { hyp := hadMember "c" "e", concl := [("c", .collection), ("c", .entity), ("e", .entity)] },
  { hyp := entity "c" (has Prov.emptyCollection),
    concl := [("c", .entity), ("c", .collection), ("c", .emptyCollection)] }]

end Spec

/-- `T ∈ typeOf(x)` in the instance `N`. -/
def TypeOf (N : Inst) (x : Term) (T : PType) : Prop :=
  ∃ r ∈ Spec.constraint50, ∃ θ A, Fires N r.nonPh [r.hyp] θ A ∧ ∃ c ∈ r.concl, θ c.1 = x ∧ c.2 = T

/-! ## Impossibility constraints 51 to 56 -/

/-- "IF hyp1 and ... and hypn THEN INVALID." -/
structure Impossible where
  nonPh : List String := []
  hyps : List Pat

namespace Spec
open Pat PAttrs

/-- **Constraint 51 (impossible-unspecified-derivation-generation-use).** "In the following rules, g
and u MUST NOT be -. IF wasDerivedFrom(_id;_e2,_e1,-,g,-,attrs) THEN INVALID.
IF wasDerivedFrom(_id;_e2,_e1,-,-,u,attrs) THEN INVALID.
IF wasDerivedFrom(_id;_e2,_e1,-,g,u,attrs) THEN INVALID." -/
def constraint51 : List Impossible := [
  { nonPh := ["g"], hyps := [wasDerivedFrom "_id" "_e2" "_e1" .ph "g" .ph any] },
  { nonPh := ["u"], hyps := [wasDerivedFrom "_id" "_e2" "_e1" .ph .ph "u" any] },
  { nonPh := ["g", "u"], hyps := [wasDerivedFrom "_id" "_e2" "_e1" .ph "g" "u" any] }]

/-- **Constraint 52 (impossible-specialization-reflexive).** "IF specializationOf(e,e) THEN
INVALID." -/
def constraint52 : Impossible where
  hyps := [specializationOf "e" "e"]

/-- **Constraint 53 (impossible-property-overlap).** "For each r and s in { used, wasGeneratedBy,
wasInvalidatedBy, wasStartedBy, wasEndedBy, wasInformedBy, wasAttributedTo, wasAssociatedWith,
actedOnBehalfOf} such that r and s are different relation names, the following constraint holds:
IF r(id; a1,...,am) and s(id; b1,...,bn) THEN INVALID." The list of relations; wasDerivedFrom and
wasInfluencedBy are not in it. -/
def constraint53 : List Rel :=
  [.used, .wasGeneratedBy, .wasInvalidatedBy, .wasStartedBy, .wasEndedBy, .wasInformedBy,
   .wasAttributedTo, .wasAssociatedWith, .actedOnBehalfOf]

/-- **Constraint 54 (impossible-object-property-overlap).** "For each p in {entity, activity or
agent} and for each r in { used, wasGeneratedBy, wasInvalidatedBy, wasInfluencedBy, wasStartedBy,
wasEndedBy, wasInformedBy, wasDerivedFrom, wasAttributedTo, wasAssociatedWith, actedOnBehalfOf},
the following impossibility constraint holds: IF p(id,a1,...,am) and r(id; b1,...,bn) THEN
INVALID." The two lists. -/
def constraint54 : List Rel × List Rel :=
  ([.entity, .activity, .agent],
   [.used, .wasGeneratedBy, .wasInvalidatedBy, .wasInfluencedBy, .wasStartedBy, .wasEndedBy,
    .wasInformedBy, .wasDerivedFrom, .wasAttributedTo, .wasAssociatedWith, .actedOnBehalfOf])

end Spec

/-- `N` has a statement of relation `r` whose identifier is `id`. -/
def Identifies (N : Inst) (r : Rel) (id : Term) : Prop :=
  ∃ s ∈ N, s.rel = r ∧ s.args.head? = some id

/-- **Section 7.1**, steps 2 to 5: a normal form passes every check. -/
structure ChecksPass (N : Inst) : Prop where
  /-- "Determine whether there is a cycle in G that contains a 'strictly precedes' edge. If so,
  then I is not valid." -/
  ordering : ¬ (eventGraph N).StrictCycle
  /-- Constraint 51 -/
  derivation : ∀ r ∈ Spec.constraint51, ∀ θ A, ¬ Fires N r.nonPh r.hyps θ A
  /-- Constraint 52 -/
  specialization : ∀ θ A, ¬ Fires N Spec.constraint52.nonPh Spec.constraint52.hyps θ A
  /-- Constraint 53 -/
  properties : ∀ r ∈ Spec.constraint53, ∀ s ∈ Spec.constraint53, r ≠ s →
    ∀ id, ¬ (Identifies N r id ∧ Identifies N s id)
  /-- Constraint 54 -/
  objects : ∀ p ∈ Spec.constraint54.1, ∀ r ∈ Spec.constraint54.2,
    ∀ id, ¬ (Identifies N p id ∧ Identifies N r id)
  /-- **Constraint 55 (entity-activity-disjoint).** "IF 'entity' ∈ typeOf(id) AND 'activity' ∈
  typeOf(id) THEN INVALID." -/
  disjoint : ∀ id, ¬ (TypeOf N id .entity ∧ TypeOf N id .activity)
  /-- **Constraint 56 (membership-empty-collection).** "IF hadMember(c,e) and 'prov:EmptyCollection'
  ∈ typeOf(c) THEN INVALID." -/
  membership : ∀ s ∈ N, ∀ c e, s.rel = .hadMember → s.args = [c, e] →
    ¬ TypeOf N c .emptyCollection

/-- Section 7.1: "A PROV instance is valid if its normal form exists and all of the validity
constraints succeed on the normal form." -/
def SpecValid (I : Inst) : Prop := ∃ N, NormalFormOf I N ∧ ChecksPass N

/-- Section 7.2: "a tuple (I0,[b1=I1,...,bn=In]) where I0 is the toplevel instance, and for each i,
Ii is the instance associated with bundle bi." -/
structure Doc where
  top : Inst
  bundles : List (String × Inst)

/-- Section 7.2: "A PROV document is valid if each of the bundles I0, ..., In are valid and none of
the bundle identifiers bi are repeated." -/
def DocSpecValid (D : Doc) : Prop :=
  SpecValid D.top ∧ (∀ b ∈ D.bundles, SpecValid b.2) ∧ (D.bundles.map (·.1)).Nodup

end Prov
