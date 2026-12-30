#!/bin/sh
# Rebuilds every proof from nothing and checks what it rests on.
#
#   proofs/check.sh
#
# Needs Lean 4.24.0 on PATH (elan picks it from lean-toolchain). Uses no network
# and no other package. Fails on an unfinished proof, an axiom beyond Lean's
# three standard ones, a changed headline statement, or a wrong example verdict.
set -eu
cd "$(dirname "$0")"
export LEAN_NUM_THREADS="${LEAN_NUM_THREADS:-2}"

fail() { echo "check.sh: $*" >&2; exit 1; }

want=$(sed 's/.*:v//' lean-toolchain)
lean --version | grep -q "version $want," || fail "needs Lean $want, found: $(lean --version)"

# Ways to get past the kernel, or to run other code than the code proved.
# Main.lean only reads text and may loop, so `partial` is allowed there.
escape='sorry|admit|axiom|native_decide|implemented_by|extern|unsafe|opaque|csimp|skipKernelTC|ofReduceBool'
if grep -nwE "$escape|partial" ProvConstraints.lean ProvConstraints/*.lean; then
    fail "a word above is not allowed"
fi
if grep -nwE "$escape" Main.lean || grep -vE '^(import|#print axioms|--)' Audit.lean | grep -nwE "$escape|partial"; then
    fail "a word above is not allowed"
fi

rm -rf .lake/build
lake build --wfail

out=$(lake env lean Audit.lean 2>&1) || { echo "$out"; fail "Audit.lean does not compile"; }
echo "$out" | diff Audit.expected - || fail "the audit differs from Audit.expected"
if echo "$out" | grep -o '\[.*\]' | tr -d '[] ' | tr ',' '\n' \
    | grep -vxE 'propext|Classical.choice|Quot.sound'; then
    fail "an axiom above is not one of Lean's three"
fi

.lake/build/bin/provcheck <examples/examples.txt | diff examples/expected.txt - \
    || fail "a verdict differs from examples/expected.txt"
echo "check.sh: all proofs rebuilt; $(wc -l <Audit.expected) theorems audited"
