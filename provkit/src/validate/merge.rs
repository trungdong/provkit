//! The terms of one instance and the merging that the uniqueness constraints
//! force on them (section 6.1).
//!
//! Terms are numbers. A name and a time are constants, `-` is the constant
//! [`NONE`] in the four positions Table 3 calls non-expandable, and every
//! other argument that is left out is a variable of its own (Definitions 1,
//! 3 and 4). `label` maps each term to the representative of its class. A
//! class holds at most one constant, which is then its representative, so two
//! constants never join and each variable moves to a constant at most once.
//! Between two classes of variables the smaller moves. A term is therefore
//! relabelled O(log n) times and merging takes O(n log n) in all.
//!
//! Every union keeps the equation that caused it as an edge of a forest over
//! the terms. The path between two terms is the proof that they are equal,
//! from which an explanation is read.

use std::collections::HashMap;
use std::hash::{BuildHasher, BuildHasherDefault, Hash, Hasher, RandomState};
use std::sync::LazyLock;

use super::rows::{self, ID, NIL, NONE, Row, at, event_key, number};
use crate::well_known::{PROV, PROV_TYPE};
use crate::{DateTime, Kind, QName, Record, Value};

static EMPTY_COLLECTION: LazyLock<QName> =
    LazyLock::new(|| QName::new(PROV, "EmptyCollection").expect("a valid local part"));

/// A name as a hash key, with its hash, so that a growing table does not read
/// every name again. It agrees with the equality of [`QName`], which is that
/// of the joined IRI.
#[derive(Clone, Copy)]
struct Iri<'a> {
    hash: u64,
    name: &'a QName,
}

impl<'a> Iri<'a> {
    /// The hash is keyed at random where the platform has a source of
    /// randomness, and then names cannot be chosen to collide. Without one,
    /// as on `wasm32-unknown-unknown`, the keys can be guessed.
    fn new(name: &'a QName, keys: &RandomState) -> Self {
        // In one buffer, so that the hash does not depend on where the name
        // is split.
        let mut buffer = [0u8; 128];
        let (namespace, local) = (name.namespace().as_bytes(), name.local().as_bytes());
        let length = namespace.len() + local.len();
        let hash = if let Some(iri) = buffer.get_mut(..length) {
            iri[..namespace.len()].copy_from_slice(namespace);
            iri[namespace.len()..].copy_from_slice(local);
            keys.hash_one(&*iri)
        } else {
            keys.hash_one([namespace, local].concat().as_slice())
        };
        Iri { hash, name }
    }
}

impl PartialEq for Iri<'_> {
    fn eq(&self, other: &Self) -> bool {
        let (a, b) = (self.name, other.name);
        self.hash == other.hash
            && if a.local().len() == b.local().len() {
                a.local() == b.local() && a.namespace() == b.namespace()
            } else {
                a == b
            }
    }
}

impl Eq for Iri<'_> {}

impl Hash for Iri<'_> {
    fn hash<H: Hasher>(&self, state: &mut H) {
        state.write_u64(self.hash);
    }
}

/// Passes on the hash that an [`Iri`] holds.
#[derive(Default)]
struct Kept(u64);

impl Hasher for Kept {
    fn finish(&self) -> u64 {
        self.0
    }

    fn write(&mut self, _: &[u8]) {
        unreachable!("an `Iri` writes one `u64`")
    }

    fn write_u64(&mut self, hash: u64) {
        self.0 = hash;
    }
}

/// Where a term comes from.
#[derive(Clone, Copy, Debug)]
pub(super) enum Origin<'a> {
    /// The placeholder `-` as a constant.
    Placeholder,
    Name(&'a QName),
    Time(&'a DateTime),
    /// An argument (or identifier) that this row leaves out.
    Left {
        row: u32,
        position: u8,
    },
}

/// Why two terms are equated: the constraint, and the two rows it is applied
/// to. The terms are the same position of both rows for 22 and 23, the first
/// two arguments for 15, the identifiers for 24 to 27, and a time for 28 and
/// 29. 0 stands for the unique mention of PROV-LINKS.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub(super) struct Reason {
    pub(super) rule: u8,
    pub(super) first: u32,
    pub(super) second: u32,
}

/// Inference 15 with Constraint 23 for `wasInfluencedBy`.
pub(super) const INFLUENCE: u8 = 15;
/// The unique mention of PROV-LINKS.
pub(super) const MENTION: u8 = 0;

#[derive(Clone, Copy, Debug)]
struct Equation {
    a: u32,
    b: u32,
    position: u8,
    reason: Reason,
}

/// Two constants that a constraint equates.
#[derive(Clone, Copy, Debug)]
pub(super) struct Clash {
    pub(super) reason: Reason,
    /// The argument position in which the rows differ.
    pub(super) position: u8,
    pub(super) a: u32,
    pub(super) b: u32,
}

/// The edges of the proof forest that an explanation already holds, as a map
/// from the lower end of each to the upper. It lets a later search jump over
/// them, so that a whole explanation takes time in the edges it uses.
#[derive(Default)]
pub(super) struct Told(HashMap<u32, u32>);

impl Told {
    /// The highest term that edges already told connect to `term`.
    fn top(&mut self, term: u32) -> u32 {
        let mut top = term;
        while let Some(&above) = self.0.get(&top) {
            top = above;
        }
        // Points what was passed at the top. Only `path` asks for the edge
        // itself, and it does so in the forest.
        let mut passed = term;
        while passed != top {
            passed = self.0.insert(passed, top).unwrap_or(top);
        }
        top
    }
}

/// The rows and terms of one instance.
#[derive(Default)]
pub(super) struct Merge<'a> {
    keys: RandomState,
    names: HashMap<Iri<'a>, u32, BuildHasherDefault<Kept>>,
    times: HashMap<&'a DateTime, u32>,
    /// Row by event key, the labels of the two determining arguments.
    events: HashMap<(u8, u32, u32), u32>,

    pub(super) rows: Vec<Row>,
    /// Rows of `entity` statements with the type `prov:EmptyCollection`.
    pub(super) empty_collections: Vec<u32>,
    /// Rows and argument positions that lack a mandatory argument.
    pub(super) missing: Vec<(u32, u8)>,
    pub(super) clashes: Vec<Clash>,
    /// Whether a clash was left out of `clashes` for its limit.
    pub(super) more_clashes: bool,

    // Per term.
    pub(super) origin: Vec<Origin<'a>>,
    pub(super) label: Vec<u32>,
    /// The other members of the class, as a ring.
    ring: Vec<u32>,
    /// The first of the rows whose identifier is in the class, one per kind.
    /// Meaningful for a label.
    id_head: Vec<u32>,
    /// The first entry in `uses` of a variable.
    use_head: Vec<u32>,
    // Per term, and empty until the first union.
    size: Vec<u32>,
    proof_parent: Vec<u32>,
    proof_reason: Vec<Reason>,

    // Per row: the next row in the list that starts at `id_head`.
    id_next: Vec<u32>,
    /// Rows with a variable in their event key, linked per variable.
    uses: Vec<(u32, u32)>,
    queue: Vec<Equation>,
}

/// A map without its entries. A table much larger than the next instance
/// needs is dropped, because clearing one takes time in its capacity and a
/// document can hold many small bundles after a large one.
fn reset<K, V, S: Default>(map: &mut HashMap<K, V, S>, expected: usize) {
    if map.capacity() / 8 > expected + 64 {
        *map = HashMap::default();
    } else {
        map.clear();
    }
}

impl<'a> Merge<'a> {
    /// Forgets the last instance and reads `records`.
    pub(super) fn read(&mut self, records: impl ExactSizeIterator<Item = &'a Record>, links: bool) {
        let n = records.len();
        reset(&mut self.names, n);
        reset(&mut self.times, n);
        reset(&mut self.events, n);
        self.rows.clear();
        self.empty_collections.clear();
        self.missing.clear();
        self.clashes.clear();
        self.more_clashes = false;
        self.origin.clear();
        self.label.clear();
        self.ring.clear();
        self.id_head.clear();
        self.use_head.clear();
        self.size.clear();
        self.proof_parent.clear();
        self.proof_reason.clear();
        self.id_next.clear();
        self.uses.clear();
        self.queue.clear();
        self.rows.reserve(n);
        self.term(Origin::Placeholder);
        for (i, record) in records.enumerate() {
            self.row(number(i), record, links);
        }
    }

    fn term(&mut self, origin: Origin<'a>) -> u32 {
        let t = number(self.origin.len());
        self.origin.push(origin);
        self.label.push(t);
        self.ring.push(t);
        self.id_head.push(NIL);
        self.use_head.push(NIL);
        t
    }

    fn name(&mut self, name: &'a QName) -> u32 {
        let iri = Iri::new(name, &self.keys);
        if let Some(&t) = self.names.get(&iri) {
            return t;
        }
        let t = self.term(Origin::Name(name));
        self.names.insert(iri, t);
        t
    }

    fn time(&mut self, time: &'a DateTime) -> u32 {
        if let Some(&t) = self.times.get(time) {
            return t;
        }
        let t = self.term(Origin::Time(time));
        self.times.insert(time, t);
        t
    }

    // One arm per kind, in the order of the table of kinds.
    #[allow(clippy::too_many_lines)]
    fn row(&mut self, record: u32, statement: &'a Record, links: bool) {
        let row = number(self.rows.len());
        let kind = statement.kind();
        let mut args = [NONE; 5];
        let mut id = NONE;

        // An argument that may be left out, which is then unknown.
        macro_rules! open {
            ($at:literal, $value:expr) => {
                args[$at] = match &$value {
                    Some(name) => self.name(name),
                    None => self.term(Origin::Left { row, position: $at }),
                }
            };
        }
        // An argument that is always given.
        macro_rules! given {
            ($at:literal, $value:expr) => {
                if $value.is_none() {
                    self.missing.push((row, $at));
                }
                open!($at, $value);
            };
        }
        macro_rules! time {
            ($at:literal, $value:expr) => {
                args[$at] = match &$value {
                    Some(time) => self.time(time),
                    None => self.term(Origin::Left { row, position: $at }),
                }
            };
        }
        // An argument whose absence is a value of its own.
        macro_rules! constant {
            ($at:literal, $value:expr) => {
                args[$at] = $value.as_ref().map_or(NONE, |name| self.name(name))
            };
        }
        macro_rules! id {
            ($value:expr) => {
                id = match &$value {
                    Some(name) => self.name(name),
                    None => self.term(Origin::Left { row, position: ID }),
                }
            };
        }

        match statement {
            Record::Entity(r) => {
                id = self.name(&r.id);
                let empty =
                    |value: &Value| matches!(value, Value::QName(q) if *q == *EMPTY_COLLECTION);
                if r.attributes
                    .iter()
                    .any(|(n, v)| empty(v) && *n == *PROV_TYPE)
                {
                    self.empty_collections.push(row);
                }
            }
            Record::Agent(r) => id = self.name(&r.id),
            Record::Activity(r) => {
                id = self.name(&r.id);
                time!(0, r.start_time);
                time!(1, r.end_time);
            }
            Record::Generation(r) => {
                id!(r.id);
                given!(0, r.entity);
                open!(1, r.activity);
                time!(2, r.time);
            }
            Record::Usage(r) => {
                id!(r.id);
                given!(0, r.activity);
                open!(1, r.entity);
                time!(2, r.time);
            }
            Record::Communication(r) => {
                id!(r.id);
                given!(0, r.informed);
                given!(1, r.informant);
            }
            Record::Start(r) => {
                id!(r.id);
                given!(0, r.activity);
                open!(1, r.trigger);
                open!(2, r.starter);
                time!(3, r.time);
            }
            Record::End(r) => {
                id!(r.id);
                given!(0, r.activity);
                open!(1, r.trigger);
                open!(2, r.ender);
                time!(3, r.time);
            }
            Record::Invalidation(r) => {
                id!(r.id);
                given!(0, r.entity);
                open!(1, r.activity);
                time!(2, r.time);
            }
            Record::Derivation(r) => {
                id!(r.id);
                given!(0, r.generated_entity);
                given!(1, r.used_entity);
                constant!(2, r.activity);
                if args[2] == NONE {
                    constant!(3, r.generation);
                    constant!(4, r.usage);
                } else {
                    open!(3, r.generation);
                    open!(4, r.usage);
                }
            }
            Record::Attribution(r) => {
                id!(r.id);
                given!(0, r.entity);
                given!(1, r.agent);
            }
            Record::Association(r) => {
                id!(r.id);
                given!(0, r.activity);
                open!(1, r.agent);
                constant!(2, r.plan);
            }
            Record::Delegation(r) => {
                id!(r.id);
                given!(0, r.delegate);
                given!(1, r.responsible);
                open!(2, r.activity);
            }
            Record::Influence(r) => {
                id!(r.id);
                given!(0, r.influencee);
                given!(1, r.influencer);
            }
            Record::Specialization(r) => {
                given!(0, r.specific_entity);
                given!(1, r.general_entity);
            }
            Record::Alternate(r) => {
                given!(0, r.alternate1);
                given!(1, r.alternate2);
            }
            Record::Mention(r) => {
                if !links {
                    return;
                }
                given!(0, r.specific_entity);
                given!(1, r.general_entity);
                given!(2, r.bundle);
            }
            Record::Membership(r) => {
                given!(0, r.collection);
                given!(1, r.entity);
            }
        }
        self.push(Row {
            id,
            args,
            record,
            kind,
            implied: false,
        });
        // Inference 11, when no part of the derivation is the constant `-`.
        if kind == Kind::Derivation && args[2] != NONE {
            let [e2, e1, a, g, u] = args;
            for (kind, id, pair) in [(Kind::Usage, u, [a, e1]), (Kind::Generation, g, [e2, a])] {
                let time = self.term(Origin::Left {
                    row: number(self.rows.len()),
                    position: 2,
                });
                self.push(Row {
                    id,
                    args: [pair[0], pair[1], time, NONE, NONE],
                    record,
                    kind,
                    implied: true,
                });
            }
        }
    }

    fn push(&mut self, row: Row) {
        let n = number(self.rows.len());
        if let Some((_, x, y)) = event_key(row.kind) {
            for term in [row.term(x), row.term(y)] {
                if matches!(self.origin[at(term)], Origin::Left { .. }) {
                    self.uses.push((n, self.use_head[at(term)]));
                    self.use_head[at(term)] = number(self.uses.len() - 1);
                }
            }
        }
        self.rows.push(row);
    }

    /// Applies Constraints 22 to 29 until nothing changes. At most `limit`
    /// clashes are kept.
    pub(super) fn run(&mut self, limit: usize) {
        self.id_next.resize(self.rows.len(), NIL);
        for n in 0..number(self.rows.len()) {
            let row = self.rows[at(n)];
            if row.id != NONE {
                self.file_by_id(self.label[at(row.id)], n);
            }
            self.file_by_event(n);
        }
        self.solve(limit);
        // Times determine nothing else, so Constraints 28 and 29 come last.
        for n in 0..number(self.rows.len()) {
            let row = self.rows[at(n)];
            let (rule, position) = match row.kind {
                Kind::Start => (28, 0),
                Kind::End => (29, 1),
                _ => continue,
            };
            if let Some(activity) = self.row_with_id(row.args[0], Kind::Activity) {
                self.queue.push(Equation {
                    a: self.rows[at(activity)].args[usize::from(position)],
                    b: row.args[3],
                    position,
                    reason: Reason {
                        rule,
                        first: activity,
                        second: n,
                    },
                });
            }
        }
        self.solve(limit);
    }

    fn is_constant(&self, term: u32) -> bool {
        !matches!(self.origin[at(term)], Origin::Left { .. })
    }

    /// The rows whose identifier is `term`, one per kind.
    pub(super) fn rows_with_id(&self, term: u32) -> impl Iterator<Item = u32> + '_ {
        let step = |n: u32| (n != NIL).then_some(n);
        std::iter::successors(step(self.id_head[at(self.label[at(term)])]), move |&n| {
            step(self.id_next[at(n)])
        })
    }

    /// The first row of `kind` whose identifier is `term`.
    pub(super) fn row_with_id(&self, term: u32, kind: Kind) -> Option<u32> {
        self.rows_with_id(term)
            .find(|&n| self.rows[at(n)].kind == kind)
    }

    /// Adds row `n` to the rows whose identifier is `class`, or equates it
    /// with the one of its kind already there (Constraints 22 and 23). The
    /// list has at most one row per kind, so this takes constant time.
    fn file_by_id(&mut self, class: u32, n: u32) {
        let row = self.rows[at(n)];
        // The influence each relation implies has the first two arguments of
        // the relation (Inference 15), and its identifier is a key as well.
        // Two of the nine kinds of Constraint 53 cannot share an identifier
        // at all, so their influences need no comparison.
        let mut influence = None;
        let mut other = self.id_head[at(class)];
        while other != NIL {
            let there = self.rows[at(other)];
            if there.kind == row.kind {
                self.equate_rows(other, n);
                return;
            }
            let excluded = rows::in_constraint_53(there.kind) && rows::in_constraint_53(row.kind);
            if rows::is_relation_with_id(there.kind) && !excluded {
                influence = influence.or(Some(other));
            }
            other = self.id_next[at(other)];
        }
        if let Some(first) = influence.filter(|_| rows::is_relation_with_id(row.kind)) {
            self.equate_arguments(INFLUENCE, first, n, 2);
        }
        self.id_next[at(n)] = self.id_head[at(class)];
        self.id_head[at(class)] = n;
    }

    /// Key constraints 22 and 23: two rows of one kind and identifier.
    fn equate_rows(&mut self, first: u32, second: u32) {
        let (a, b) = (self.rows[at(first)], self.rows[at(second)]);
        let count = a.kind.formals().len();
        // A derivation without an activity has `-` as its generation and
        // usage. When only one of the two has an activity, that is the
        // difference, and the other two follow from it.
        let count = if a.kind == Kind::Derivation && (a.args[2] == NONE) != (b.args[2] == NONE) {
            3
        } else {
            count
        };
        let rule = if a.kind.is_element() { 22 } else { 23 };
        self.equate_arguments(rule, first, second, count);
    }

    fn equate_arguments(&mut self, rule: u8, first: u32, second: u32, count: usize) {
        let reason = Reason {
            rule,
            first,
            second,
        };
        for position in 0..count {
            let a = self.rows[at(first)].args[position];
            let b = self.rows[at(second)].args[position];
            if a != b {
                let position = u8::try_from(position).unwrap_or(ID);
                self.queue.push(Equation {
                    a,
                    b,
                    position,
                    reason,
                });
            }
        }
    }

    /// Whether another row can have `label` in the same place. A variable
    /// that has not been merged appears where it was made and nowhere else.
    fn can_repeat(&self, label: u32) -> bool {
        self.is_constant(label) || self.size.get(at(label)).is_some_and(|&n| n > 1)
    }

    /// Constraints 24 to 27, and the unique mention: finds the row with the
    /// same determining arguments, and equates the identifiers.
    fn file_by_event(&mut self, n: u32) {
        let row = self.rows[at(n)];
        let Some((rule, x, y)) = event_key(row.kind) else {
            return;
        };
        let (x, y) = (self.label[at(row.term(x))], self.label[at(row.term(y))]);
        if !self.can_repeat(x) || !self.can_repeat(y) {
            return;
        }
        let first = *self.events.entry((rule, x, y)).or_insert(n);
        if first == n {
            return;
        }
        if rule == MENTION {
            self.equate_arguments(MENTION, first, n, 3);
        } else if self.rows[at(first)].id != row.id {
            self.queue.push(Equation {
                a: self.rows[at(first)].id,
                b: row.id,
                position: ID,
                reason: Reason {
                    rule,
                    first,
                    second: n,
                },
            });
        }
    }

    fn solve(&mut self, limit: usize) {
        // First in, first out, which keeps proofs short.
        let mut next = 0;
        while let Some(&equation) = self.queue.get(next) {
            next += 1;
            self.unite(equation, limit);
            if next == self.queue.len() {
                self.queue.clear();
                next = 0;
            }
        }
    }

    fn unite(&mut self, equation: Equation, limit: usize) {
        let (a, b) = (self.label[at(equation.a)], self.label[at(equation.b)]);
        if a == b {
            return;
        }
        let (constant_a, constant_b) = (self.is_constant(a), self.is_constant(b));
        if constant_a && constant_b {
            self.clash(equation, limit);
            return;
        }
        if self.size.is_empty() {
            self.size.resize(self.origin.len(), 1);
            self.proof_parent.resize(self.origin.len(), NIL);
            self.proof_reason.resize(self.origin.len(), equation.reason);
        }
        let stays_a = constant_a || (!constant_b && self.size[at(a)] >= self.size[at(b)]);
        let (stays, moves, stays_end, moves_end) = if stays_a {
            (a, b, equation.a, equation.b)
        } else {
            (b, a, equation.b, equation.a)
        };
        self.join_proofs(moves_end, stays_end, equation.reason);

        // The rows a lone variable determines were not filed, because no
        // other row could match them. A class it joins can.
        let newly_shared = !constant_a && !constant_b && self.size[at(stays)] == 1;
        self.size[at(stays)] += self.size[at(moves)];

        let mut member = moves;
        loop {
            self.label[at(member)] = stays;
            member = self.ring[at(member)];
            if member == moves {
                break;
            }
        }
        if newly_shared {
            self.refile_uses(stays);
        }
        let mut member = moves;
        loop {
            self.refile_uses(member);
            member = self.ring[at(member)];
            if member == moves {
                break;
            }
        }
        self.ring.swap(at(stays), at(moves));

        let mut n = std::mem::replace(&mut self.id_head[at(moves)], NIL);
        while n != NIL {
            let following = self.id_next[at(n)];
            self.file_by_id(stays, n);
            n = following;
        }
    }

    /// Files again the rows with the variable `term` in their event key.
    fn refile_uses(&mut self, term: u32) {
        let mut entry = self.use_head[at(term)];
        while entry != NIL {
            let (row, following) = self.uses[at(entry)];
            self.file_by_event(row);
            entry = following;
        }
    }

    fn clash(&mut self, equation: Equation, limit: usize) {
        // The equations of one pair of rows stand together in the queue.
        let starts = self
            .clashes
            .last()
            .is_none_or(|last| last.reason != equation.reason);
        // Five arguments at most make up one failure.
        if starts && self.clashes.len() >= limit.saturating_mul(5) {
            self.more_clashes = true;
        }
        if !self.more_clashes {
            self.clashes.push(Clash {
                reason: equation.reason,
                position: equation.position,
                a: equation.a,
                b: equation.b,
            });
        }
    }

    /// Hangs the proof tree of `moves` under `stays`, with `moves` as its
    /// root.
    fn join_proofs(&mut self, moves: u32, stays: u32, reason: Reason) {
        let (mut child, mut parent, mut why) = (moves, stays, reason);
        while child != NIL {
            let next = std::mem::replace(&mut self.proof_parent[at(child)], parent);
            let next_why = std::mem::replace(&mut self.proof_reason[at(child)], why);
            (parent, child, why) = (child, next, next_why);
        }
    }

    /// The equations that make two equal terms equal, each as two terms and
    /// the reason, without those that `told` already holds, which then takes
    /// these in. The steps taken are added to `work`.
    pub(super) fn path(
        &self,
        a: u32,
        b: u32,
        told: &mut Told,
        work: &mut usize,
    ) -> Vec<(u32, u32, Reason)> {
        let (a, b) = (told.top(a), told.top(b));
        if a == b || self.proof_parent.is_empty() {
            return Vec::new();
        }
        // Climbs from both ends in turn, so that the search is as long as the
        // path and not as the tree is high.
        let mut met = [HashMap::from([(a, 0)]), HashMap::from([(b, 0)])];
        let mut climbed = [vec![a], vec![b]];
        let mut at_root = [false, false];
        let mut side = 0;
        while !(at_root[0] && at_root[1]) {
            *work += 1;
            let below = climbed[side][climbed[side].len() - 1];
            let above = self.proof_parent[at(below)];
            if at_root[side] || above == NIL {
                at_root[side] = true;
                side = 1 - side;
                continue;
            }
            let above = told.top(above);
            climbed[side].push(above);
            met[side].insert(above, climbed[side].len() - 1);
            if let Some(&end) = met[1 - side].get(&above) {
                climbed[1 - side].truncate(end + 1);
                break;
            }
            side = 1 - side;
        }
        let mut equations = Vec::new();
        for way in &climbed {
            for &below in &way[..way.len() - 1] {
                let above = self.proof_parent[at(below)];
                told.0.insert(below, above);
                equations.push((below, above, self.proof_reason[at(below)]));
            }
        }
        equations
    }

    /// The name in the class of `term`, if one is known.
    pub(super) fn name_of(&self, term: u32) -> Option<&'a QName> {
        match self.origin[at(self.label[at(term)])] {
            Origin::Name(name) => Some(name),
            _ => None,
        }
    }
}
