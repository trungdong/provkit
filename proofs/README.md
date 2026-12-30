# A proof of the fast PROV-CONSTRAINTS method

`provkit::validate` decides validity without building the normal form that
[PROV-CONSTRAINTS](https://www.w3.org/TR/2013/REC-prov-constraints-20130430/)
describes. This Lean project states the rules of the Recommendation, defines a
fast method of the same kind, and proves that the two give the same verdict.

**The proof is about the method as written in Lean (`ProvConstraints/Fast.lean`),
not about the Rust source.** Nothing here proves that the Rust code does what the
Lean code does. What links them is testing: `provcheck` runs the proved function
on any document, and its verdicts can be compared with those of `provkit validate`
(see "Compare").

**No proof checks `ProvConstraints/Spec.lean` against the Recommendation either.**
A person has to compare them; the list below says where to look.

## What is proved

`fast_valid_iff_spec_valid`: for every well-formed instance, the fast method
accepts exactly when the instance is valid by section 7.1. That is, some order of
applying definitions 1 to 4, inferences 5 to 21 and constraints 22 to 29 ends in a
normal form that passes constraints 30 to 56.

`doc_fast_valid_iff_spec_valid`: the same for documents (section 7.2), where the top
level and each bundle must be valid and no bundle name occurs twice.

"Well-formed" (`wellFormed`, computed by `provcheck`) means that every statement has
its mandatory arguments, and that no existential variable of the input stands where
`-` could stay. PROV-N and PROV-JSON cannot write such a variable.

Each layer is a theorem of its own:

| Layer | Theorem | It says |
|---|---|---|
| Ordering | `collapse_iff` | In a normal form that passes 53, constraints 30-49 give a cycle with a strict edge exactly when the collapsed graph has one. That graph has one node for all generations of an entity, and so on |
| | `stmtEdges_length` | At most ten edges per statement |
| | `decisive_iff` | On the same normal forms, 34 (first part), 42, 43 (first part), 45 and 48 alone decide |
| Skipped inferences, typing, impossibility | `saturation_sat` | The merged statements extend to a model of every rule |
| | `fast_iff_checks` | The fast checks agree with 30-56 on every normal form |
| Merging | `merge_some`, `merge_none` | If merging succeeds, normalization cannot fail, and both make the same terms equal. If it fails, there is no normal form |
| | `merge_fails_iff` | Merging fails exactly when normalization can fail |
| Normalization | `terminates` | From every instance some order of steps ends in a normal form or a failure |
| | `spec_valid_all` | If one normal form passes the checks, all do |

`Audit.lean` prints the axioms of each: Lean's `propext`, `Classical.choice` and
`Quot.sound` at most. There is no unfinished proof.

The Lean definitions are chosen to be simple, not quick: merging and the search for
cycles take quadratic time or worse here.

Not proved: the reader of the text format (`Main.lean`), `tools/to_text.py`, the
clause names that `provcheck` prints beside a verdict, how long the fast method
takes, and that every order of steps ends (only that one does).

## Check

```
proofs/check.sh
```

It needs Lean 4.24.0 and nothing else, not Mathlib. It deletes the build, proves
everything again, and compares the axioms and the example verdicts with the files
here. It takes a few minutes on two threads.

## Compare

```
python3 tools/to_text.py a.provn b.json | .lake/build/bin/provcheck
python3 tools/to_text.py --jsonl < documents.jsonl | .lake/build/bin/provcheck
```

prints one line per document: name, `valid`, `invalid` or `malformed`, and the
clauses. `malformed` means that the theorem does not cover the document. Compare
with `provkit validate --no-links`: `mentionOf` belongs to PROV-LINKS, and the
converter leaves it out. The converter leaves the definitions to Lean, so `-`
arrives as `-`. The format is described at the top of `Main.lean`.

`examples/` has one document for each way in which skipping an inference without
care gives a wrong verdict.

## For the person who compares `Spec.lean` with the Recommendation

Every clause is one definition with its number and its sentence. All of them need
the comparison. These need judgement:

- **Attributes.** A conclusion with attributes holds when the statement has at
  least those attributes, and `[prov:type='...']` in a hypothesis means that the
  list contains it (12, 21, 50 part 19). Read as equality of lists, 21 and 22 would
  add and merge for ever.
- **Definitions 2 and 3** are notation. Optional arguments are written as `-`.
- **Definition 4 and Table 3**: which arguments may be expanded. `-` stays for the
  plan of an association and for the activity, generation and usage of a derivation
  without activity.
- **5 to 14**: "the conclusion already holds" is tested before new variables are
  made, for the conclusion as a whole.
- **22 and 23**: `-` and a constant do not unify, a variable and `-` do.
- **28 and 29**: the start or end time of the activity against that of the event.
- **42**: the prose speaks of unknown activities, the rule covers every derivation.
  The rule is used.
- **45**: the prose says "after", the rule "precedes", not "strictly precedes". The
  rule is used.
- **47 part 4**: the prose says that the start of the agent precedes the start of the
  activity, the rule the end. The rule is used.
- **50**: the Recommendation types both ends of a derivation as entities. PROV-SEM
  says otherwise. The Recommendation is used.
- **53** does not list `wasDerivedFrom` or `wasInfluencedBy`; 54 does.
- **54** is about `entity`, `activity` and `agent` statements, also those that 21
  derives, not about types.
- **Section 7.1** fixes an order of steps. `Steps` allows any order, and `SpecValid`
  asks for one normal form; `spec_valid_all` shows that the choice does not matter.
- **Constants** are equal when their text is equal. The converter expands names to
  IRIs and writes times in UTC before that.
