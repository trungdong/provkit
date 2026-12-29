/-!
# Terms, statements, substitution and unification

Section 4 ("Basic concepts") of W3C PROV-CONSTRAINTS, REC 30 April 2013.
-/

namespace Prov

/-- Section 4: "A PROV term is a constant identifier c, a placeholder -, a literal value,
or an existential variable x."

Identifiers and literal values (here only times) are both `const`: the specification treats
"distinct URIs or literal values" alike, as distinct (section 5). The reader of the text
format keeps them apart by a prefix. -/
inductive Term where
  | const (name : String)
  | var (index : Nat)
  | ph
  deriving DecidableEq, Repr, Inhabited, Hashable

/-- The relation names of PROV statements. -/
inductive Rel where
  | entity | activity | agent
  | wasGeneratedBy | used | wasInformedBy | wasStartedBy | wasEndedBy | wasInvalidatedBy
  | wasDerivedFrom | wasAttributedTo | wasAssociatedWith | actedOnBehalfOf | wasInfluencedBy
  | alternateOf | specializationOf | hadMember
  deriving DecidableEq, Repr, Inhabited, Hashable

/-- An attribute-value pair. -/
structure Attr where
  name : String
  value : String
  deriving DecidableEq, Repr, Inhabited

/-- `[prov:type='prov:EmptyCollection']` -/
def emptyCollection : Attr := ⟨"prov:type", "prov:EmptyCollection"⟩
/-- `[prov:type='prov:Revision']` -/
def revision : Attr := ⟨"prov:type", "prov:Revision"⟩

/-- Section 4: "A PROV statement is an expression of the form p(t1,...,tn) or
p(id;t1,...,tn)". `args` holds every position in the order of the specification, the
identifier first, without the attribute list:

| relation | `args` |
|---|---|
| `entity`, `agent` | `id` |
| `activity` | `id, t1, t2` |
| `wasGeneratedBy`, `wasInvalidatedBy` | `id, e, a, t` |
| `used` | `id, a, e, t` |
| `wasInformedBy` | `id, a2, a1` |
| `wasStartedBy`, `wasEndedBy` | `id, a2, e, a1, t` |
| `wasDerivedFrom` | `id, e2, e1, a, g, u` |
| `wasAttributedTo` | `id, e, ag` |
| `wasAssociatedWith` | `id, a, ag, pl` |
| `actedOnBehalfOf` | `id, ag2, ag1, a` |
| `wasInfluencedBy` | `id, o2, o1` |
| `alternateOf`, `specializationOf` | `e2, e1` |
| `hadMember` | `c, e` | -/
structure Stmt where
  rel : Rel
  args : List Term
  attrs : List Attr
  deriving DecidableEq, Repr, Inhabited

/-- Section 4: "A PROV instance is a set of PROV statements ... without regard to order or
repetition." A list; every definition below looks only at membership, except merging, which
takes two occurrences and leaves one. -/
abbrev Inst := List Stmt

/-! ## Substitution -/

/-- Section 4: "A substitution S is a mapping [x1=t1,...,xn=tn] associating existential
variables with terms." An unbound variable is sent to itself. -/
abbrev Subst := Nat → Term

/-- "S(c) = c if c is a constant identifier. S(xi) = ti if xi is one of the variables bound
to a term ti in S. S(x) = x if x is a variable not bound in S." -/
def Subst.app (S : Subst) : Term → Term
  | .const c => .const c
  | .var x => S x
  | .ph => .ph

/-- "S(p(t1,...,tn)) = p(S(t1),...,S(tn))" -/
def Subst.stmt (S : Subst) (s : Stmt) : Stmt := { s with args := s.args.map S.app }

/-- "S(I) = { S(A) | A ∈ I } if I is an instance." -/
def Subst.inst (S : Subst) (I : Inst) : Inst := I.map S.stmt

/-- The empty substitution. -/
def Subst.id : Subst := .var

/-- `[x=t]` -/
def Subst.bind (x : Nat) (t : Term) : Subst := fun y => if y = x then t else .var y

/-- `T` after `S`. -/
def Subst.comp (T S : Subst) : Subst := fun x => T.app (S x)

/-! ## Unification -/

/-- Section 4: "If t and t' are constant identifiers or literal values (including the
placeholder -), then there are two cases. If t = t' then their unifier is the empty
substitution, otherwise unification fails. If x is an existential variable and t' is any term
(identifier, constant, placeholder -, or existential variable), then their unifier is [x=t'].
In the special case where t'=x, the unifier is the empty substitution. If t is any term ...
and x' is an existential variable, then their unifier is the same as the unifier of x and t."

(`bind x (var x)` is the empty substitution.) -/
def unify : Term → Term → Option Subst
  | .var x, t => some (.bind x t)
  | t, .var x => some (.bind x t)
  | .const c, .const d => if c = d then some .id else none
  | .ph, .ph => some .id
  | .const _, .ph => none
  | .ph, .const _ => none

/-- Section 6.1: "Attempt to unify all of the corresponding parameters": one pair after the
other, applying what is found so far. Statements of one relation have equally many
parameters; lists of different length do not unify. -/
def unifyAll : List (Term × Term) → Option Subst
  | [] => some .id
  | (a, b) :: rest =>
    match unify a b with
    | none => none
    | some S =>
      match unifyAll (rest.map fun p => (S.app p.1, S.app p.2)) with
      | none => none
      | some T => some (T.comp S)
  termination_by l => l.length

end Prov
