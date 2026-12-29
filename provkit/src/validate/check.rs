//! What the merged statements violate: ordering (section 6.2), typing (6.3)
//! and the impossibility constraints (6.4).

use super::graph::Graph;
use super::merge::Merge;
use super::rows::{self, NIL, NONE, Role, Row, at, number};
use crate::{Kind, Record};

/// Beside the five bits of [`Role`]: an entity that is specialized or
/// specializes has nodes that only specializations pass through, whether or
/// not its generation or invalidation is known (Inference 19).
const PASSES: u8 = 32;
/// An `entity` statement holds, given or inherited (Inference 21).
const DECLARED: u8 = 64;

pub(super) const ENTITY: u8 = 1;
pub(super) const ACTIVITY: u8 = 2;

/// The marks of edges that no row gives, Constraints 30 and 36.
const LIFE_OF_ACTIVITY: u8 = 254;
const LIFE_OF_ENTITY: u8 = 255;

/// A violation, by row, term and edge numbers.
#[derive(Clone, Debug)]
pub(super) enum Fault {
    /// A mandatory argument of a row is missing.
    Missing { row: u32, position: u8 },
    /// Constraint 51.
    NoActivity { row: u32 },
    /// Constraints 22 to 29: a range of [`Merge::clashes`] with one reason.
    Clash { from: usize, to: usize },
    /// Constraints 53 and 54. `first` is `None` for an inherited `entity`
    /// statement about the class.
    Shared {
        class: u32,
        first: Option<u32>,
        second: u32,
    },
    /// Constraint 55.
    Both { class: u32 },
    /// Constraint 52, as specialization rows.
    Specialization { rows: Vec<u32> },
    /// Constraint 56, as a membership row.
    Member { row: u32 },
    /// Constraints 30 to 49, as edges.
    Order { edges: Vec<Edge> },
}

/// An edge of the event graph: what gives it, and which of the edges that
/// this gives it is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(super) struct Edge {
    /// A row, or the class for the two edges of a whole life.
    source: u32,
    which: u8,
}

/// One end of an ordering constraint.
#[derive(Clone, Copy, Debug)]
pub(super) struct End {
    pub(super) role: Role,
    /// A term of the entity or activity, or the identifier of the usage.
    pub(super) term: u32,
    /// The row that gives this very event, when the constraint names it.
    pub(super) given_by: Option<u32>,
}

/// An ordering constraint applied to a row.
#[derive(Clone, Copy, Debug)]
pub(super) struct Order {
    pub(super) rule: u8,
    pub(super) from: End,
    pub(super) to: End,
}

impl Order {
    pub(super) fn is_strict(&self) -> bool {
        self.rule == 42
    }

    /// Constraints 45 and 46, which Inference 19 chains.
    pub(super) fn is_specialization(&self) -> bool {
        matches!(self.rule, 45 | 46)
    }
}

/// The working memory of a validation, reused from instance to instance.
#[derive(Default)]
pub(super) struct Check<'a> {
    pub(super) merge: Merge<'a>,
    /// Whether the event graph gets the edges that [`decides`] leaves out,
    /// which changes no answer. For tests.
    pub(super) complete: bool,
    /// Per class: the events that take place, as bits of [`Role`], with
    /// [`PASSES`] and [`DECLARED`].
    bits: Vec<u8>,
    /// Per class: [`ENTITY`] and [`ACTIVITY`].
    types: Vec<u8>,
    /// Per class: its first node in the event graph.
    first_node: Vec<u32>,
    /// Per class: the specialization that makes it a declared entity, or
    /// `NIL`. Empty without specializations.
    pub(super) declared_by: Vec<u32>,
    /// Per class: the `entity` row or the specialization that makes it an
    /// empty collection, or `NIL`. Empty when nothing is one.
    pub(super) empty_by: Vec<u32>,
    /// The specializations by general entity: first per class, next per row
    /// in `specializations`.
    first_special: Vec<u32>,
    next_special: Vec<u32>,
    specializations: Vec<u32>,
    graph: Graph,
    edges: Vec<Edge>,
}

/// The faults of one instance, and whether there can be more.
pub(super) struct Faults {
    pub(super) faults: Vec<Fault>,
    pub(super) truncated: bool,
}

impl<'a> Check<'a> {
    /// The faults of `records`, at most `limit` of them.
    pub(super) fn run(
        &mut self,
        records: impl ExactSizeIterator<Item = &'a Record>,
        links: bool,
        limit: usize,
    ) -> Faults {
        self.merge.read(records, links);
        self.merge.run(limit);
        self.derive();

        let mut faults = Vec::new();
        for &(row, position) in self.merge.missing.iter().take(limit + 1) {
            faults.push(Fault::Missing { row, position });
        }
        self.derivations_without_activity(limit, &mut faults);
        self.clashes(&mut faults);
        self.shared_identifiers(limit, &mut faults);
        self.entity_and_activity(limit, &mut faults);
        self.empty_collections(limit, &mut faults);
        let mut truncated = self.merge.more_clashes;
        if faults.len() <= limit {
            truncated |= self.specialization_cycles(limit - faults.len(), &mut faults);
        }
        if faults.len() <= limit {
            truncated |= self.order_cycles(limit - faults.len(), &mut faults);
        }
        if faults.len() > limit {
            faults.truncate(limit);
            truncated = true;
        }
        Faults { faults, truncated }
    }

    fn label(&self, term: u32) -> u32 {
        self.merge.label[at(term)]
    }

    /// Collects the events and types that the rows give each class.
    fn derive(&mut self) {
        let terms = self.merge.label.len();
        self.bits.clear();
        self.bits.resize(terms, 0);
        self.types.clear();
        self.types.resize(terms, 0);
        self.specializations.clear();
        self.declared_by.clear();
        self.empty_by.clear();
        let label = &self.merge.label;
        for (n, row) in self.merge.rows.iter().enumerate() {
            row.events(|role, term, _| self.bits[at(label[at(term)])] |= role as u8);
            row.types(|position, entity| {
                let class = label[at(row.term(position))];
                self.types[at(class)] |= if entity { ENTITY } else { ACTIVITY };
            });
            match row.kind {
                Kind::Entity => self.bits[at(label[at(row.id)])] |= DECLARED,
                Kind::Specialization | Kind::Mention => self.specializations.push(number(n)),
                _ => {}
            }
        }
        // `-` as a constant is not an identifier.
        self.types[at(NONE)] = 0;
        self.bits[at(NONE)] = 0;
        if !self.specializations.is_empty() {
            self.inherit();
        }
    }

    /// Inference 21, down from each declared entity to its specializations,
    /// and Inference 7 for those. A breadth-first search, so the chain of
    /// specializations behind each inherited statement is a shortest one.
    fn inherit(&mut self) {
        let terms = self.merge.label.len();
        self.first_special.clear();
        self.first_special.resize(terms, NIL);
        self.next_special.clear();
        for (i, &n) in self.specializations.iter().enumerate() {
            let row = self.merge.rows[at(n)];
            let general = self.label(row.args[1]);
            self.next_special.push(self.first_special[at(general)]);
            self.first_special[at(general)] = number(i);
            self.bits[at(general)] |= PASSES;
            let specific = self.label(row.args[0]);
            self.bits[at(specific)] |= PASSES;
        }
        let sources = |class: &u32| self.bits[at(*class)] & DECLARED != 0;
        let mut queue: Vec<u32> = (0..number(terms)).filter(sources).collect();
        self.declared_by.resize(terms, NIL);
        let mut next = 0;
        while let Some(&general) = queue.get(next) {
            next += 1;
            let mut i = self.first_special[at(general)];
            while i != NIL {
                let n = self.specializations[at(i)];
                let specific = self.label(self.merge.rows[at(n)].args[0]);
                if self.bits[at(specific)] & DECLARED == 0 {
                    self.bits[at(specific)] |=
                        DECLARED | Role::Generation as u8 | Role::Invalidation as u8;
                    self.declared_by[at(specific)] = n;
                    queue.push(specific);
                }
                i = self.next_special[at(i)];
            }
        }
    }

    /// Constraint 51.
    fn derivations_without_activity(&self, limit: usize, faults: &mut Vec<Fault>) {
        let lacking = |row: &Row| {
            row.kind == Kind::Derivation
                && row.args[2] == NONE
                && (row.args[3] != NONE || row.args[4] != NONE)
        };
        let rows = self.merge.rows.iter().enumerate();
        faults.extend(
            rows.filter(|(_, row)| lacking(row))
                .take(limit + 1)
                .map(|(n, _)| Fault::NoActivity { row: number(n) }),
        );
    }

    /// Constraints 22 to 29: the clashes of the merging, one fault for each
    /// pair of rows.
    fn clashes(&self, faults: &mut Vec<Fault>) {
        let clashes = &self.merge.clashes;
        let mut from = 0;
        for to in 1..=clashes.len() {
            if to == clashes.len() || clashes[to].reason != clashes[from].reason {
                faults.push(Fault::Clash { from, to });
                from = to;
            }
        }
    }

    /// Constraints 53 and 54.
    fn shared_identifiers(&self, limit: usize, faults: &mut Vec<Fault>) {
        let mut sharing: Vec<u32> = Vec::new();
        for class in 1..number(self.merge.label.len()) {
            if self.label(class) != class {
                continue;
            }
            let inherited = self.declared_by.get(at(class)).is_some_and(|&by| by != NIL);
            sharing.clear();
            sharing.extend(self.merge.rows_with_id(class));
            if sharing.is_empty() || (sharing.len() == 1 && !inherited) {
                continue;
            }
            sharing.sort_unstable();
            let kind = |n: u32| self.merge.rows[at(n)].kind;
            let object = sharing.iter().copied().find(|&n| kind(n).is_element());
            let first = sharing
                .iter()
                .copied()
                .find(|&n| rows::in_constraint_53(kind(n)));
            for &second in &sharing {
                if !rows::is_relation_with_id(kind(second)) {
                    continue;
                }
                if object.is_some() || inherited {
                    faults.push(Fault::Shared {
                        class,
                        first: object,
                        second,
                    });
                }
                if first.is_some_and(|n| n != second) && rows::in_constraint_53(kind(second)) {
                    faults.push(Fault::Shared {
                        class,
                        first,
                        second,
                    });
                }
            }
            if faults.len() > limit {
                return;
            }
        }
    }

    /// Constraint 55 on the types of Constraint 50.
    fn entity_and_activity(&self, limit: usize, faults: &mut Vec<Fault>) {
        let both = |&(_, &types): &(usize, &u8)| types == ENTITY | ACTIVITY;
        faults.extend(
            self.types
                .iter()
                .enumerate()
                .filter(both)
                .take(limit + 1)
                .map(|(class, _)| Fault::Both {
                    class: number(class),
                }),
        );
    }

    /// Constraint 56, with the type inherited by Inference 21. One fault for
    /// each collection.
    fn empty_collections(&mut self, limit: usize, faults: &mut Vec<Fault>) {
        if self.merge.empty_collections.is_empty() {
            return;
        }
        self.empty_by.resize(self.merge.label.len(), NIL);
        let mut queue = Vec::new();
        for &n in &self.merge.empty_collections {
            let class = self.merge.label[at(self.merge.rows[at(n)].id)];
            if self.empty_by[at(class)] == NIL {
                self.empty_by[at(class)] = n;
                queue.push(class);
            }
        }
        let mut next = 0;
        while let Some(&general) = queue.get(next).filter(|_| !self.specializations.is_empty()) {
            next += 1;
            let mut i = self.first_special[at(general)];
            while i != NIL {
                let n = self.specializations[at(i)];
                let specific = self.label(self.merge.rows[at(n)].args[0]);
                if self.empty_by[at(specific)] == NIL {
                    self.empty_by[at(specific)] = n;
                    queue.push(specific);
                }
                i = self.next_special[at(i)];
            }
        }
        let mut seen = std::collections::HashSet::new();
        for (n, row) in self.merge.rows.iter().enumerate() {
            if row.kind == Kind::Membership {
                let class = self.label(row.args[0]);
                if self.empty_by[at(class)] != NIL && seen.insert(class) {
                    faults.push(Fault::Member { row: number(n) });
                    if faults.len() > limit {
                        return;
                    }
                }
            }
        }
    }

    /// Constraint 52: with Inference 19, an entity specializes itself exactly
    /// when the specializations have a cycle. Returns whether some may be
    /// missing.
    fn specialization_cycles(&mut self, limit: usize, faults: &mut Vec<Fault>) -> bool {
        if self.specializations.is_empty() {
            return false;
        }
        self.graph.clear(self.merge.label.len());
        for &n in &self.specializations {
            let row = self.merge.rows[at(n)];
            let (specific, general) = (self.label(row.args[0]), self.label(row.args[1]));
            self.graph.edge(specific, general, true);
        }
        let found = self.graph.strict_cycles(limit);
        for cycle in found.cycles {
            let row = |edge: u32| self.specializations[at(edge)];
            faults.push(Fault::Specialization {
                rows: cycle.into_iter().map(row).collect(),
            });
        }
        found.truncated
    }

    /// Constraints 30 to 49. Returns whether some faults may be missing.
    fn order_cycles(&mut self, limit: usize, faults: &mut Vec<Fault>) -> bool {
        // Constraint 42 gives the only strict edges, so without a derivation
        // there is nothing to look for.
        if !self.merge.rows.iter().any(|r| r.kind == Kind::Derivation) {
            return false;
        }
        let mut nodes = 0u32;
        self.first_node.clear();
        for &bits in &self.bits {
            self.first_node.push(nodes);
            nodes += node_bits(bits).count_ones();
        }
        self.graph.clear(at(nodes));
        self.edges.clear();
        let whole_lives = if self.complete { self.bits.len() } else { 0 };
        for class in 1..number(whole_lives) {
            for which in [LIFE_OF_ACTIVITY, LIFE_OF_ENTITY] {
                let edge = Edge {
                    source: class,
                    which,
                };
                self.add_edge(edge, &life(edge));
            }
        }
        let rows = std::mem::take(&mut self.merge.rows);
        for n in 0..number(rows.len()) {
            let mut which = 0;
            for_orders(&rows, n, |order| {
                self.add_edge(Edge { source: n, which }, &order);
                which += 1;
            });
        }
        self.merge.rows = rows;
        let found = self.graph.strict_cycles(limit);
        for cycle in found.cycles {
            let edge = |n: u32| self.edges[at(n)];
            faults.push(Fault::Order {
                edges: cycle.into_iter().map(edge).collect(),
            });
        }
        found.truncated
    }

    fn add_edge(&mut self, edge: Edge, order: &Order) {
        let node = |end: &End| {
            let class = self.merge.label[at(end.term)];
            let bits = self.bits[at(class)];
            let role = end.role as u8;
            let there = bits & role != 0 || (order.is_specialization() && bits & PASSES != 0);
            there.then(|| self.first_node[at(class)] + (node_bits(bits) & (role - 1)).count_ones())
        };
        let decisive = decides(order.from.role) && decides(order.to.role);
        if !decisive && !self.complete {
            return;
        }
        if let (Some(from), Some(to)) = (node(&order.from), node(&order.to)) {
            self.graph.edge(from, to, order.is_strict());
            self.edges.push(edge);
        }
    }

    /// The constraints behind all edges of the event graph.
    #[cfg(test)]
    pub(super) fn orders(&self) -> Vec<Order> {
        self.edges.iter().map(|&edge| self.order(edge)).collect()
    }

    /// The constraint behind an edge.
    pub(super) fn order(&self, edge: Edge) -> Order {
        if edge.which >= LIFE_OF_ACTIVITY {
            return life(edge);
        }
        let mut which = 0;
        let mut found = None;
        for_orders(&self.merge.rows, edge.source, |order| {
            if which == edge.which {
                found = Some(order);
            }
            which += 1;
        });
        found.expect("the edge was numbered by the same function")
    }

    /// The row an edge comes from, if any.
    pub(super) fn row_of(edge: Edge) -> Option<u32> {
        (edge.which < LIFE_OF_ACTIVITY).then_some(edge.source)
    }
}

/// Whether an event of this role can be on a shortest cycle with a strict
/// edge. Only starts and generations can:
///
/// - What an end precedes is another end of the activity (32) or an
///   invalidation (44), and what an invalidation precedes is another
///   invalidation (40, 46). So a cycle through one of them holds nothing but
///   ends and invalidations, and no strict edge.
/// - What a usage precedes, besides ends and invalidations, is the generation
///   `gen2` of a derivation that names it (41). By Inference 11 and
///   Constraint 23 it is then the usage of `e1` by `a`, so it follows the
///   starts of `a` (33) and the generations of `e1` (37). Both precede `gen2`
///   without it, by 34 and by 42.
///
/// Constraints 30, 32, 33, 35 to 38, 40, 41, 46, 47 and 49, and one half each
/// of 34, 43 and 44, therefore decide nothing.
fn decides(role: Role) -> bool {
    matches!(role, Role::Generation | Role::Start)
}

/// The event nodes of a class with these bits.
fn node_bits(bits: u8) -> u8 {
    let events = bits & 31;
    if bits & PASSES == 0 {
        events
    } else {
        events | Role::Generation as u8 | Role::Invalidation as u8
    }
}

/// Constraints 30 and 36 for a whole class.
fn life(edge: Edge) -> Order {
    let (rule, from, to) = if edge.which == LIFE_OF_ACTIVITY {
        (30, Role::Start, Role::End)
    } else {
        (36, Role::Generation, Role::Invalidation)
    };
    let end = |role| End {
        role,
        term: edge.source,
        given_by: None,
    };
    Order {
        rule,
        from: end(from),
        to: end(to),
    }
}

/// The ordering constraints that apply to row `n`, always in one order. Each
/// holds if both its events take place.
#[allow(clippy::similar_names)]
fn for_orders(rows: &[Row], n: u32, mut order: impl FnMut(Order)) {
    let row = &rows[at(n)];
    let a = &row.args;
    let any = |role: Role, term: u32| End {
        role,
        term,
        given_by: None,
    };
    let this = |role: Role, term: u32| End {
        role,
        term,
        given_by: Some(n),
    };
    let mut put = |rule: u8, from: End, to: End| order(Order { rule, from, to });
    let start = |term| any(Role::Start, term);
    let end = |term| any(Role::End, term);
    let generation = |term| any(Role::Generation, term);
    let invalidation = |term| any(Role::Invalidation, term);
    // Constraint 47.
    let associated = |put: &mut dyn FnMut(u8, End, End), activity: u32, agent: u32| {
        put(47, start(activity), invalidation(agent));
        put(47, generation(agent), end(activity));
        put(47, start(activity), end(agent));
        put(47, start(agent), end(activity));
    };
    match row.kind {
        Kind::Generation => {
            put(34, start(a[1]), this(Role::Generation, a[0]));
            put(34, this(Role::Generation, a[0]), end(a[1]));
        }
        Kind::Usage => {
            put(33, start(a[0]), this(Role::Usage, row.id));
            put(33, this(Role::Usage, row.id), end(a[0]));
            put(37, generation(a[1]), this(Role::Usage, row.id));
            put(38, this(Role::Usage, row.id), invalidation(a[1]));
        }
        Kind::Communication => put(35, start(a[1]), end(a[0])),
        Kind::Start | Kind::End => {
            let (rule, role) = if row.kind == Kind::Start {
                (43, Role::Start)
            } else {
                (44, Role::End)
            };
            put(rule, generation(a[1]), this(role, a[0]));
            put(rule, this(role, a[0]), invalidation(a[1]));
            // The generation of the trigger by the starter or ender
            // (Inferences 9 and 10).
            put(34, start(a[2]), this(Role::Generation, a[1]));
            put(34, this(Role::Generation, a[1]), end(a[2]));
        }
        Kind::Derivation => {
            put(42, generation(a[1]), generation(a[0]));
            if a[2] != NONE {
                // The usage and the generation of Inference 11 are the next
                // two rows.
                let implied = |after: u32, role: Role, term: u32| End {
                    role,
                    term,
                    given_by: Some(n + after),
                };
                let usage = implied(1, Role::Usage, a[4]);
                put(41, usage, implied(2, Role::Generation, a[0]));
            }
        }
        Kind::Specialization | Kind::Mention => {
            put(45, generation(a[1]), generation(a[0]));
            put(46, invalidation(a[0]), invalidation(a[1]));
        }
        Kind::Association => associated(&mut put, a[0], a[1]),
        Kind::Attribution => {
            put(48, generation(a[1]), generation(a[0]));
            put(48, start(a[1]), generation(a[0]));
        }
        Kind::Delegation => {
            put(49, generation(a[1]), invalidation(a[0]));
            put(49, start(a[1]), end(a[0]));
            // Both agents are associated with the activity (Inference 14).
            associated(&mut put, a[2], a[0]);
            associated(&mut put, a[2], a[1]);
        }
        _ => {}
    }
}
