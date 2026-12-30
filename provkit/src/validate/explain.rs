//! From faults to failures: which statements cause each, and how.

use std::cell::Cell;
use std::collections::{BTreeSet, HashMap, HashSet};

use super::check::{Check, Edge, End, Fault};
use super::merge::{INFLUENCE, MENTION, Origin, Reason, Told};
use super::report::{
    Cause, Difference, Event, EventKind, Fact, Failure, Instance, Precedence, Step, Term,
};
use super::rows::{ID, NIL, NONE, Role, Row, at, number};
use super::rule::Rule;
use crate::{Kind, QName, Record};

/// A failure that names more statements than this is not made smaller.
const SHRINK_AT_MOST: usize = 48;

/// The steps that the explanations of one instance may take. A failure is
/// always explained in full, and once the budget is spent the rest are left
/// out. Without it, a hundred failures at the end of one long chain would
/// tell the whole chain a hundred times.
const EXPLANATION_BUDGET: usize = 1_000_000;

/// What gives an event of a class.
#[derive(Clone, Copy, Debug)]
enum Giver {
    /// A row, by the role and term of [`Row::events`] and its inference.
    Row { row: u32, term: u32, inference: u8 },
    /// The `entity` statement that the class inherits.
    Inherited,
}

/// An event node: its role and class.
type Node = (Role, u32);

/// Rows that give the events and types the faults need, found in one pass.
#[derive(Default)]
struct Witnesses {
    events: HashMap<Node, Option<Giver>>,
    /// By class and whether the type is entity: row and position.
    types: HashMap<(u32, bool), Option<(u32, u8)>>,
}

/// One failure being written.
#[derive(Default)]
struct Draft {
    steps: Vec<Step>,
    statements: BTreeSet<usize>,
    told: Told,
    /// Reasons whose own premises are explained.
    reasons: HashSet<Reason>,
    /// Events and inherited statements already told.
    occurring: HashSet<Node>,
    declared: HashSet<u32>,
    implied: HashSet<u32>,
}

/// Validates one instance and explains its faults. `spare` is a second
/// working memory, for making failures smaller. Returns whether there can be
/// more failures.
pub(super) fn failures<'a>(
    check: &mut Check<'a>,
    spare: &mut Check<'a>,
    records: &'a [Record],
    instance: Instance,
    links: bool,
    limit: usize,
    found: &mut Vec<Failure>,
) -> bool {
    let faults = check.run(records.iter(), links, limit);
    let mut truncated = faults.truncated;
    let explainer = Explainer::new(check, instance, &faults.faults);
    let mut seen = HashSet::new();
    for fault in &faults.faults {
        if explainer.work.get() > EXPLANATION_BUDGET {
            truncated = true;
            break;
        }
        let failure = explainer.failure(fault);
        let failure = shrink(failure, spare, records, links);
        // Two faults can come down to one.
        if seen.insert((failure.rule, failure.statements.clone())) {
            found.push(failure);
        }
    }
    truncated
}

/// Tries the failure without each of its statements in turn and keeps what
/// it still needs, so that no statement is named in vain. Validity never
/// comes back when a statement is added, so one pass is enough.
fn shrink<'a>(
    mut failure: Failure,
    spare: &mut Check<'a>,
    records: &'a [Record],
    links: bool,
) -> Failure {
    if failure.statements.len() < 2 || failure.statements.len() > SHRINK_AT_MOST {
        return failure;
    }
    for candidate in failure.statements.clone().into_iter().rev() {
        let Ok(i) = failure.statements.binary_search(&candidate) else {
            continue;
        };
        let mut kept = failure.statements.clone();
        kept.remove(i);
        let faults = spare.run(kept.iter().map(|&n| &records[n]), links, 1_000);
        let explainer = Explainer::new(spare, failure.instance, &faults.faults);
        let smaller = faults
            .faults
            .iter()
            .map(|fault| explainer.failure(fault))
            .find(|smaller| is_same_fault(smaller, &failure));
        if let Some(mut smaller) = smaller {
            smaller.move_statements(|n| kept[n]);
            failure = smaller;
        }
    }
    failure
}

/// Whether two failures are about the same thing.
pub(super) fn is_same_fault(a: &Failure, b: &Failure) -> bool {
    a.rule == b.rule
        && match (&a.cause, &b.cause) {
            (
                Cause::Conflict {
                    kind: a,
                    differences: x,
                    ..
                },
                Cause::Conflict {
                    kind: b,
                    differences: y,
                    ..
                },
            ) => a == b && x == y,
            (Cause::SharedIdentifier { .. }, Cause::SharedIdentifier { .. })
            | (Cause::EntityAndActivity { .. }, Cause::EntityAndActivity { .. })
            | (Cause::EmptyCollectionMember { .. }, Cause::EmptyCollectionMember { .. }) => {
                a.cause == b.cause
            }
            _ => std::mem::discriminant(&a.cause) == std::mem::discriminant(&b.cause),
        }
}

struct Explainer<'c, 'a> {
    check: &'c Check<'a>,
    instance: Instance,
    witnesses: Witnesses,
    /// The steps taken so far, against [`EXPLANATION_BUDGET`].
    work: Cell<usize>,
}

impl<'c, 'a> Explainer<'c, 'a> {
    fn new(check: &'c Check<'a>, instance: Instance, faults: &[Fault]) -> Self {
        let mut explainer = Self {
            check,
            instance,
            witnesses: Witnesses::default(),
            work: Cell::new(0),
        };
        explainer.find_witnesses(faults);
        explainer
    }

    fn label(&self, term: u32) -> u32 {
        self.check.merge.label[at(term)]
    }

    fn row(&self, n: u32) -> &'c Row {
        &self.check.merge.rows[at(n)]
    }

    fn record(&self, n: u32) -> usize {
        at(self.row(n).record)
    }

    fn name(&self, term: u32) -> Option<QName> {
        self.check.merge.name_of(term).cloned()
    }

    /// Finds, in one pass over the rows, one that gives each event or type
    /// that no statement of the fault itself gives.
    fn find_witnesses(&mut self, faults: &[Fault]) {
        for fault in faults {
            match fault {
                Fault::Both { class } => {
                    self.witnesses.types.insert((*class, true), None);
                    self.witnesses.types.insert((*class, false), None);
                }
                Fault::Order { edges } => {
                    for &edge in edges {
                        let order = self.check.order(edge);
                        for end in [order.from, order.to] {
                            if end.given_by.is_none() {
                                self.witnesses
                                    .events
                                    .insert((end.role, self.label(end.term)), None);
                            }
                        }
                    }
                }
                _ => {}
            }
        }
        let (events, types) = (&mut self.witnesses.events, &mut self.witnesses.types);
        if events.is_empty() && types.is_empty() {
            return;
        }
        let label = &self.check.merge.label;
        for (n, row) in self.check.merge.rows.iter().enumerate() {
            row.events(|role, term, inference| {
                if let Some(giver) = events.get_mut(&(role, label[at(term)])) {
                    // A statement of the event itself says it most plainly.
                    let plainer = match giver {
                        None => true,
                        Some(Giver::Row { inference: old, .. }) => *old != 0 && inference == 0,
                        Some(Giver::Inherited) => false,
                    };
                    if plainer {
                        *giver = Some(Giver::Row {
                            row: number(n),
                            term,
                            inference,
                        });
                    }
                }
            });
            if !types.is_empty() {
                row.types(|position, entity| {
                    let class = label[at(row.term(position))];
                    if let Some(place @ None) = types.get_mut(&(class, entity)) {
                        *place = Some((number(n), position));
                    }
                });
            }
        }
    }

    fn failure(&self, fault: &Fault) -> Failure {
        let mut draft = Draft::default();
        let (rule, cause) = match fault {
            Fault::Missing { row, position } => {
                let kind = self.row(*row).kind;
                draft.statements.insert(self.record(*row));
                let argument = Row::argument(kind, *position).expect("an argument position");
                let rule = match kind {
                    Kind::Mention => Rule::MentionArguments,
                    _ => Rule::Definition(4),
                };
                (rule, Cause::MissingArgument { kind, argument })
            }
            Fault::NoActivity { row } => {
                draft.statements.insert(self.record(*row));
                (Rule::Constraint(51), Cause::DerivationWithoutActivity)
            }
            Fault::Clash { from, to } => self.conflict(*from, *to, &mut draft),
            Fault::Shared {
                class,
                first,
                second,
            } => self.shared(*class, *first, *second, &mut draft),
            Fault::Both { class } => self.both(*class, &mut draft),
            Fault::Specialization { rows } => self.specialization(rows, &mut draft),
            Fault::Member { row } => self.member(*row, &mut draft),
            Fault::Order { edges } => self.order(edges, &mut draft),
        };
        Failure {
            instance: self.instance,
            rule,
            cause,
            steps: draft.steps,
            statements: draft.statements.into_iter().collect(),
        }
    }

    /// A row's term as a value, or the argument it stands for.
    fn term(&self, term: u32) -> Term {
        match self.check.merge.origin[at(term)] {
            Origin::Placeholder => Term::None,
            Origin::Name(name) => Term::Name(name.clone()),
            Origin::Time(time) => Term::Time(time.clone()),
            Origin::Left { row, position } => Term::Unknown {
                statement: self.record(row),
                kind: self.row(row).kind,
                argument: Row::argument(self.row(row).kind, position),
            },
        }
    }

    fn step(&self, draft: &mut Draft, rule: Rule, fact: Fact, rows: &[u32]) {
        self.work.set(self.work.get() + 1);
        let mut statements: Vec<usize> = rows.iter().map(|&n| self.record(n)).collect();
        statements.sort_unstable();
        statements.dedup();
        draft.statements.extend(statements.iter().copied());
        draft.steps.push(Step {
            rule,
            fact,
            statements,
        });
    }

    /// Names the statement behind `row`, and says so when it only implies it.
    fn use_row(&self, draft: &mut Draft, n: u32) {
        let row = self.row(n);
        draft.statements.insert(self.record(n));
        if row.implied && draft.implied.insert(n) {
            self.step(draft, Rule::Inference(11), Fact::Implied(row.kind), &[n]);
        }
    }

    /// Explains why two terms are equal, premises first.
    fn same(&self, draft: &mut Draft, a: u32, b: u32) {
        let mut wanted = vec![(a, b)];
        let mut steps = Vec::new();
        while let Some((a, b)) = wanted.pop() {
            let mut work = self.work.get();
            let path = self.check.merge.path(a, b, &mut draft.told, &mut work);
            self.work.set(work);
            for (x, y, reason) in path {
                steps.push((x, y, reason));
                if draft.reasons.insert(reason) {
                    wanted.extend(self.premises(reason));
                }
            }
        }
        for (x, y, reason) in steps.into_iter().rev() {
            self.use_reason(draft, reason);
            let fact = Fact::Same(self.term(x), self.term(y));
            self.step(draft, rule_of(reason), fact, &[reason.first, reason.second]);
        }
    }

    /// The equal terms that make a constraint apply to its two rows.
    fn premises(&self, reason: Reason) -> Vec<(u32, u32)> {
        let (a, b) = (self.row(reason.first), self.row(reason.second));
        match reason.rule {
            24 | 25 => vec![(a.args[0], b.args[0]), (a.args[1], b.args[1])],
            26 | 27 => vec![(a.args[0], b.args[0]), (a.args[2], b.args[2])],
            28 | 29 => vec![(a.id, b.args[0])],
            MENTION => vec![(a.args[0], b.args[0])],
            _ => vec![(a.id, b.id)],
        }
    }

    fn use_reason(&self, draft: &mut Draft, reason: Reason) {
        for n in [reason.first, reason.second] {
            self.use_row(draft, n);
            let kind = self.row(n).kind;
            // Marked apart from the row itself, which Inference 11 may imply.
            if reason.rule == INFLUENCE && kind != Kind::Influence && draft.implied.insert(!n) {
                let fact = Fact::Implied(Kind::Influence);
                self.step(draft, Rule::Inference(15), fact, &[n]);
            }
        }
    }

    fn conflict(&self, from: usize, to: usize, draft: &mut Draft) -> (Rule, Cause) {
        let clashes = &self.check.merge.clashes[from..to];
        let reason = clashes[0].reason;
        for (a, b) in self.premises(reason) {
            self.same(draft, a, b);
        }
        self.use_reason(draft, reason);
        let kind = match reason.rule {
            INFLUENCE => Kind::Influence,
            28 | 29 => self.row(reason.second).kind,
            _ => self.row(reason.first).kind,
        };
        let mut differences = Vec::new();
        for clash in clashes {
            let (a, b) = (self.label(clash.a), self.label(clash.b));
            self.same(draft, clash.a, a);
            self.same(draft, clash.b, b);
            let argument = if matches!(reason.rule, 28 | 29) {
                Row::argument(kind, 3)
            } else {
                Row::argument(kind, clash.position)
            };
            differences.push(Difference {
                argument,
                first: self.term(a),
                second: self.term(b),
            });
        }
        let between = (self.record(reason.first), self.record(reason.second));
        let cause = Cause::Conflict {
            kind,
            between,
            differences,
        };
        (rule_of(reason), cause)
    }

    fn shared(
        &self,
        class: u32,
        first: Option<u32>,
        second: u32,
        draft: &mut Draft,
    ) -> (Rule, Cause) {
        let id = match first {
            Some(n) => {
                self.use_row(draft, n);
                self.row(n).id
            }
            None => self.inherited(draft, class),
        };
        self.use_row(draft, second);
        self.same(draft, id, self.row(second).id);
        let first = first.map_or(Kind::Entity, |n| self.row(n).kind);
        let rule = if first.is_element() { 54 } else { 53 };
        let cause = Cause::SharedIdentifier {
            id: self.name(class),
            first,
            second: self.row(second).kind,
        };
        (Rule::Constraint(rule), cause)
    }

    fn both(&self, class: u32, draft: &mut Draft) -> (Rule, Cause) {
        let mut terms = [NONE; 2];
        for (term, entity) in terms.iter_mut().zip([true, false]) {
            let witness = self.witnesses.types.get(&(class, entity));
            let &(n, position) = witness
                .and_then(Option::as_ref)
                .expect("a row gave the class this type");
            self.use_row(draft, n);
            *term = self.row(n).term(position);
            let fact = Fact::Typed {
                id: self.name(class),
                entity,
            };
            self.step(draft, Rule::Constraint(50), fact, &[n]);
        }
        self.same(draft, terms[0], terms[1]);
        let id = self.name(class);
        (Rule::Constraint(55), Cause::EntityAndActivity { id })
    }

    fn specialization(&self, rows: &[u32], draft: &mut Draft) -> (Rule, Cause) {
        let mut entities = Vec::new();
        for (i, &n) in rows.iter().enumerate() {
            self.use_specialization(draft, n);
            let next = self.row(rows[(i + 1) % rows.len()]);
            entities.push(self.name(self.row(n).args[0]));
            self.same(draft, self.row(n).args[1], next.args[0]);
        }
        let cause = Cause::SpecializationCycle { entities };
        (Rule::Constraint(52), cause)
    }

    fn use_specialization(&self, draft: &mut Draft, n: u32) {
        self.use_row(draft, n);
        if self.row(n).kind == Kind::Mention && draft.implied.insert(n) {
            let fact = Fact::Implied(Kind::Specialization);
            self.step(draft, Rule::MentionSpecialization, fact, &[n]);
        }
    }

    fn member(&self, n: u32, draft: &mut Draft) -> (Rule, Cause) {
        let collection = self.row(n).args[0];
        let mut chain = Vec::new();
        let mut term = collection;
        loop {
            let by = self.check.empty_by[at(self.label(term))];
            let row = self.row(by);
            if row.kind == Kind::Entity {
                self.use_row(draft, by);
                self.same(draft, row.id, term);
                break;
            }
            self.same(draft, row.args[0], term);
            chain.push(by);
            term = row.args[1];
        }
        self.tell_inheritance(draft, &chain);
        self.use_row(draft, n);
        let collection = self.name(collection);
        let cause = Cause::EmptyCollectionMember { collection };
        (Rule::Constraint(56), cause)
    }

    /// Says how a class comes to have an `entity` statement by Inference 21.
    /// Returns a term of the class in the last specialization.
    fn inherited(&self, draft: &mut Draft, class: u32) -> u32 {
        let mut chain = Vec::new();
        let mut at_class = class;
        let mut term = class;
        loop {
            let by = self.check.declared_by[at(at_class)];
            if by == NIL {
                let entity = self
                    .check
                    .merge
                    .row_with_id(at_class, Kind::Entity)
                    .expect("a declared entity has a statement");
                self.use_row(draft, entity);
                self.same(draft, self.row(entity).id, term);
                break;
            }
            if !draft.declared.insert(at_class) {
                break;
            }
            self.same(draft, self.row(by).args[0], term);
            chain.push(by);
            term = self.row(by).args[1];
            at_class = self.label(term);
        }
        self.tell_inheritance(draft, &chain);
        class
    }

    /// One step for each specialization, from the most general down.
    fn tell_inheritance(&self, draft: &mut Draft, chain: &[u32]) {
        for &by in chain.iter().rev() {
            self.use_specialization(draft, by);
            let fact = Fact::Declared(self.name(self.row(by).args[0]));
            self.step(draft, Rule::Inference(21), fact, &[by]);
        }
    }

    fn order(&self, edges: &[Edge], draft: &mut Draft) -> (Rule, Cause) {
        self.work.set(self.work.get() + edges.len());
        // Specializations that follow each other are one step, by Inference
        // 19, and need no event in between. The first edge is a derivation.
        let mut spans: Vec<&[Edge]> = Vec::new();
        let mut rest = edges;
        while !rest.is_empty() {
            let rule = self.check.order(rest[0]).rule;
            let chained = self.check.order(rest[0]).is_specialization();
            let same_rule = |edge: &&Edge| chained && self.check.order(**edge).rule == rule;
            let n = 1 + rest[1..].iter().take_while(same_rule).count();
            spans.push(&rest[..n]);
            rest = &rest[n..];
        }

        // Prefer the events that the statements of the cycle give anyway.
        let mut near: HashMap<Node, Giver> = HashMap::new();
        for n in edges.iter().filter_map(|&edge| Check::row_of(edge)) {
            let implied = self.row(n).kind == Kind::Derivation && self.row(n).args[2] != NONE;
            for n in n..=n + if implied { 2 } else { 0 } {
                self.row(n).events(|role, term, inference| {
                    let giver = Giver::Row {
                        row: n,
                        term,
                        inference,
                    };
                    near.entry((role, self.label(term))).or_insert(giver);
                });
            }
        }

        // The events where one span ends and the next begins.
        let ends = |span: &[Edge]| {
            let first = self.check.order(span[0]);
            let last = self.check.order(span[span.len() - 1]);
            (first, last)
        };
        let mut events = Vec::with_capacity(spans.len());
        for (i, span) in spans.iter().enumerate() {
            let before = spans[(i + spans.len() - 1) % spans.len()];
            let (into, out) = (ends(before).1.to, ends(span).0.from);
            events.push((into, out));
        }
        let mut cycle: Vec<Precedence> = Vec::with_capacity(spans.len());
        let mut described = Vec::with_capacity(spans.len());
        for (into, out) in events {
            described.push(self.event_between(draft, &near, into, out));
        }
        for (i, span) in spans.iter().enumerate() {
            let order = self.check.order(span[0]);
            let mut rows = Vec::new();
            for (j, &edge) in span.iter().enumerate() {
                let Some(n) = Check::row_of(edge) else {
                    continue;
                };
                if order.is_specialization() {
                    self.use_specialization(draft, n);
                } else {
                    self.use_row(draft, n);
                }
                if order.rule == 47
                    && self.row(n).kind == Kind::Delegation
                    && draft.implied.insert(n)
                {
                    let fact = Fact::Implied(Kind::Association);
                    self.step(draft, Rule::Inference(14), fact, &[n]);
                }
                rows.push(n);
                if let Some(&next) = span.get(j + 1) {
                    let (to, from) = (self.check.order(edge).to, self.check.order(next).from);
                    self.same(draft, to.term, from.term);
                }
            }
            let mut statements: Vec<usize> = rows.iter().map(|&n| self.record(n)).collect();
            statements.dedup();
            cycle.push(Precedence {
                from: described[i].1.clone(),
                to: described[(i + 1) % spans.len()].0.clone(),
                strict: order.is_strict(),
                rule: Rule::Constraint(order.rule),
                statements,
            });
        }
        (Rule::Constraint(42), Cause::OrderCycle { cycle })
    }

    /// The event at which one step of a cycle ends and the next begins. When
    /// the two steps name different events of one entity or activity, these
    /// are one moment.
    fn event_between(
        &self,
        draft: &mut Draft,
        near: &HashMap<Node, Giver>,
        into: End,
        out: End,
    ) -> (Event, Event) {
        let node = (into.role, self.label(into.term));
        let given = |end: End| end.given_by.map(|n| self.giver_in(n, node));
        let (first, second) = match (given(into), given(out)) {
            (Some(first), Some(second)) => (first, second),
            (Some(one), None) | (None, Some(one)) => (one, one),
            (None, None) => {
                let found = near.get(&node).copied().or_else(|| {
                    let witness = self.witnesses.events.get(&node);
                    witness.copied().flatten()
                });
                let one = found.unwrap_or(Giver::Inherited);
                (one, one)
            }
        };
        let a = self.event(draft, node, first, into.term);
        let b = self.event(draft, node, second, out.term);
        let different = match (first, second) {
            (Giver::Row { row: x, .. }, Giver::Row { row: y, .. }) => {
                node.0 != Role::Usage && x != y && !self.is_one_event(x, y)
            }
            _ => false,
        };
        if different {
            let rule = match node.0 {
                Role::Start => 31,
                Role::End => 32,
                Role::Generation => 39,
                _ => 40,
            };
            let rows: Vec<u32> = [first, second]
                .iter()
                .filter_map(|giver| match giver {
                    Giver::Row { row, .. } => Some(*row),
                    Giver::Inherited => None,
                })
                .collect();
            let fact = Fact::Simultaneous(a.clone(), b.clone());
            self.step(draft, Rule::Constraint(rule), fact, &rows);
        }
        (a, b)
    }

    /// Whether two rows state one event, because they share its identifier.
    fn is_one_event(&self, a: u32, b: u32) -> bool {
        let (a, b) = (self.row(a), self.row(b));
        a.kind == b.kind && a.id != NONE && self.label(a.id) == self.label(b.id)
    }

    fn giver_in(&self, n: u32, node: Node) -> Giver {
        let mut giver = Giver::Inherited;
        self.row(n).events(|role, term, inference| {
            if (role, self.label(term)) == node {
                giver = Giver::Row {
                    row: n,
                    term,
                    inference,
                };
            }
        });
        giver
    }

    /// Describes the event of `node` that `giver` gives, and why its entity
    /// or activity is the one that `term` stands for.
    fn event(&self, draft: &mut Draft, node: Node, giver: Giver, term: u32) -> Event {
        let (role, class) = node;
        let (row, own) = match giver {
            Giver::Row { row, term, .. } => (row, term),
            Giver::Inherited => {
                let own = self.inherited(draft, class);
                (self.check.declared_by[at(class)], own)
            }
        };
        self.same(draft, own, term);
        let stated = *self.row(row);
        let (object, activity) = if role == Role::Usage {
            (self.name(stated.args[1]), self.name(stated.args[0]))
        } else {
            (self.name(class), None)
        };
        let event = Event {
            kind: match role {
                Role::Start => EventKind::Start,
                Role::End => EventKind::End,
                Role::Generation => EventKind::Generation,
                Role::Usage => EventKind::Usage,
                Role::Invalidation => EventKind::Invalidation,
            },
            object,
            activity,
            statement: self.record(row),
        };
        draft.statements.insert(event.statement);
        let inference = match giver {
            Giver::Row { inference, .. } => inference,
            Giver::Inherited => 7,
        };
        if inference != 0 && draft.occurring.insert(node) {
            let fact = Fact::Occurs(event.clone());
            self.step(draft, Rule::Inference(inference), fact, &[row]);
        }
        event
    }
}

fn rule_of(reason: Reason) -> Rule {
    match reason.rule {
        MENTION => Rule::UniqueMention,
        INFLUENCE => Rule::Constraint(23),
        rule => Rule::Constraint(rule),
    }
}

impl Failure {
    /// Renumbers every statement position.
    fn move_statements(&mut self, to: impl Fn(usize) -> usize) {
        let event = |event: &mut Event| event.statement = to(event.statement);
        let term = |term: &mut Term| {
            if let Term::Unknown { statement, .. } = term {
                *statement = to(*statement);
            }
        };
        let all = |all: &mut Vec<usize>| all.iter_mut().for_each(|n| *n = to(*n));
        all(&mut self.statements);
        for step in &mut self.steps {
            all(&mut step.statements);
            match &mut step.fact {
                Fact::Same(a, b) => {
                    term(a);
                    term(b);
                }
                Fact::Occurs(a) => event(a),
                Fact::Simultaneous(a, b) => {
                    event(a);
                    event(b);
                }
                Fact::Declared(_) | Fact::Implied(_) | Fact::Typed { .. } => {}
            }
        }
        match &mut self.cause {
            Cause::Conflict {
                between,
                differences,
                ..
            } => {
                between.0 = to(between.0);
                between.1 = to(between.1);
                for difference in differences {
                    term(&mut difference.first);
                    term(&mut difference.second);
                }
            }
            Cause::OrderCycle { cycle } => {
                for precedence in cycle {
                    all(&mut precedence.statements);
                    event(&mut precedence.from);
                    event(&mut precedence.to);
                }
            }
            _ => {}
        }
    }
}

const _: () = assert!(ID as usize > 5, "no argument has the identifier's position");
