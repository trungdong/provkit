import ProvConstraints.Fast

/-!
# `provcheck`: the proved method as a program

Reads the text format of `tools/to_text.py` from files or standard input and prints one line per
document: label, `valid`, `invalid` or `malformed`, and the clauses that fail. The verdict comes from
`Prov.docFastValid`, the function `doc_fast_valid_iff_spec_valid` is about; the clause list is
information only.

Format, one item per line, fields separated by tabs:

    document	LABEL
    bundle	NAME                        the statements that follow belong to this bundle
    RELATION	ARG ... 	|	NAME	VALUE ...     all positions, the identifier first, then attributes

An ARG is `-` (left out), `_N` (existential variable number N) or a constant: `i` and an IRI, or `t`
and a time. Reading this format is not part of the proof.
-/

open Prov

def relations : List (String × Rel) :=
  [("entity", .entity), ("activity", .activity), ("agent", .agent),
   ("wasGeneratedBy", .wasGeneratedBy), ("used", .used), ("wasInformedBy", .wasInformedBy),
   ("wasStartedBy", .wasStartedBy), ("wasEndedBy", .wasEndedBy),
   ("wasInvalidatedBy", .wasInvalidatedBy), ("wasDerivedFrom", .wasDerivedFrom),
   ("wasAttributedTo", .wasAttributedTo), ("wasAssociatedWith", .wasAssociatedWith),
   ("actedOnBehalfOf", .actedOnBehalfOf), ("wasInfluencedBy", .wasInfluencedBy),
   ("alternateOf", .alternateOf), ("specializationOf", .specializationOf),
   ("hadMember", .hadMember)]

def readTerm (s : String) : Except String Term :=
  if s = "-" then .ok .ph
  else if s.startsWith "_" then
    match (s.drop 1).toNat? with
    | some n => .ok (.var n)
    | none => .error s!"not a variable: {s}"
  else if s.startsWith "i" || s.startsWith "t" then .ok (.const s)
  else .error s!"not a term: {s}"

def readAttrs : List String → Except String (List Attr)
  | [] => .ok []
  | n :: v :: rest => do return ⟨n, v⟩ :: (← readAttrs rest)
  | [_] => .error "an attribute without a value"

def readStmt (fields : List String) : Except String Stmt := do
  let name :: rest := fields | .error "empty line"
  let some rel := relations.lookup name | .error s!"unknown relation: {name}"
  let args := rest.takeWhile (· ≠ "|")
  let attrs := (rest.dropWhile (· ≠ "|")).drop 1
  return ⟨rel, ← args.mapM readTerm, ← readAttrs attrs⟩

/-- A document while it is read: label, statements of the top level, bundles; newest first. -/
structure Draft where
  label : String
  top : Inst := []
  bundles : List (String × Inst) := []

def Draft.doc (d : Draft) : Doc := ⟨d.top.reverse, d.bundles.reverse.map fun b => (b.1, b.2.reverse)⟩

def clauses (I : Inst) : List String :=
  match mergeAll (core (expand I)) with
  | none => ["22-29"]
  | some B => (failures B).filterMap fun f => if f.2 then some f.1 else none

def answer (d : Draft) : String :=
  let doc := d.doc
  if !(doc.top :: doc.bundles.map (·.2)).all wellFormed then s!"{d.label}\tmalformed"
  else if docFastValid doc then s!"{d.label}\tvalid"
  else
    let all := (doc.top :: doc.bundles.map (·.2)).flatMap clauses
    s!"{d.label}\tinvalid\t{", ".intercalate (if all = [] then ["7.2 repeated bundle"] else all)}"

partial def readAll (h : IO.FS.Stream) (source : String) : IO UInt32 := do
  let rec loop (n : Nat) (cur : Option Draft) (code : UInt32) : IO UInt32 := do
    let line ← h.getLine
    let finish := do if let some d := cur then IO.println (answer d); (← IO.getStdout).flush
    if line.isEmpty then finish; return code
    let line := if line.endsWith "\n" then line.dropRight 1 else line
    if line.isEmpty then loop (n + 1) cur code
    else
      let fields := line.splitOn "\t"
      match fields with
      | "document" :: label => finish; loop (n + 1) (some { label := "\t".intercalate label }) code
      | ["bundle", name] =>
        let d := cur.getD { label := source }
        loop (n + 1) (some { d with bundles := (name, []) :: d.bundles }) code
      | _ =>
        match readStmt fields with
        | .error e => IO.eprintln s!"{source}:{n}: {e}"; return 2
        | .ok s =>
          let d := cur.getD { label := source }
          let d := match d.bundles with
            | [] => { d with top := s :: d.top }
            | (b, I) :: rest => { d with bundles := (b, s :: I) :: rest }
          loop (n + 1) (some d) code
  loop 1 none 0

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then return ← readAll (← IO.getStdin) "<stdin>"
  let mut code := 0
  for path in args do
    let h ← IO.FS.Handle.mk path .read
    let c ← readAll (IO.FS.Stream.ofHandle h) path
    if c ≠ 0 then code := c
  return code
