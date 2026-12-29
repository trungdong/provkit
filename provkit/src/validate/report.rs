//! What a validation reports: failures as data, with record positions.

use crate::{DateTime, Document, FormalAttr, Kind, QName, Record};

/// The answer to one validation.
///
/// A document is valid when [`is_valid`](Self::is_valid) is true, which is
/// when there is no failure.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
#[non_exhaustive]
pub struct Report {
    /// The failures found, in the order document, top level, bundles.
    pub failures: Vec<Failure>,
    /// Whether the search stopped at a limit, so that `failures` may not
    /// hold every failure. The verdict does not depend on it: a truncated
    /// report has at least one failure.
    pub truncated: bool,
}

impl Report {
    /// Whether the document is valid.
    #[must_use]
    pub fn is_valid(&self) -> bool {
        self.failures.is_empty()
    }
}

/// The part of a document a failure belongs to. PROV-CONSTRAINTS section 7.2
/// validates the top level and each bundle on its own.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
#[non_exhaustive]
pub enum Instance {
    /// The records outside every bundle, [`Document::records`].
    TopLevel,
    /// `document.bundles[i]`, counted from 0. Bundles that share an
    /// identifier are not combined.
    Bundle(usize),
}

impl Instance {
    /// The records of this part of `document`, or an empty slice when the
    /// document has no such bundle.
    #[must_use]
    pub fn records(self, document: &Document) -> &[Record] {
        match self {
            Instance::TopLevel => &document.records,
            Instance::Bundle(i) => document.bundles.get(i).map_or(&[], |b| &b.records),
        }
    }
}

/// A clause of the specification. The number is the one PROV-CONSTRAINTS
/// prints, where definitions, inferences and constraints share one count
/// from 1 to 56.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
#[non_exhaustive]
pub enum Rule {
    /// Definitions 1 to 4.
    Definition(u8),
    /// Inferences 5 to 21.
    Inference(u8),
    /// Constraints 22 to 56.
    Constraint(u8),
    /// Section 7.2: the bundles of a document have different identifiers.
    DistinctBundles,
    /// PROV-LINKS section 5: a mention is a specialization.
    MentionSpecialization,
    /// PROV-LINKS section 5: an entity is the subject of one mention.
    UniqueMention,
}

/// One reason a document is invalid.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub struct Failure {
    /// Where the statements are.
    pub instance: Instance,
    /// The clause that is broken. For an ordering failure this is the clause
    /// behind the first strict step of the cycle.
    pub rule: Rule,
    /// What is wrong.
    pub cause: Cause,
    /// How the statements lead to it, when that takes more than reading
    /// them: equalities forced by other rules, and inferred statements.
    pub steps: Vec<Step>,
    /// Positions in [`Instance::records`] of the statements that together
    /// cause the failure, in ascending order without repeats. Removing them
    /// removes this failure. Empty only for [`Cause::RepeatedBundle`].
    pub statements: Vec<usize>,
}

/// What is wrong.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub enum Cause {
    /// A statement lacks an argument that no definition lets it omit
    /// (Definition 4 and Table 3).
    MissingArgument {
        /// The statement's kind.
        kind: Kind,
        /// The argument it lacks.
        argument: FormalAttr,
    },
    /// Two statements have to describe one thing and give different values
    /// (Constraints 22 to 29, and the unique mention of PROV-LINKS).
    Conflict {
        /// The kind both statements have or imply. Constraints 28 and 29
        /// compare an activity with its start or end and give that kind.
        kind: Kind,
        /// The two statements' positions, which are equal when one statement
        /// implies both sides.
        between: (usize, usize),
        /// Every argument in which they differ.
        differences: Vec<Difference>,
    },
    /// A derivation names a generation or a usage and no activity
    /// (Constraint 51).
    DerivationWithoutActivity,
    /// An entity is a specialization of itself (Constraint 52), directly or
    /// around this cycle, most specific first. The last is a specialization
    /// of the first.
    SpecializationCycle {
        /// The entities in order. `None` stands for a missing argument.
        entities: Vec<Option<QName>>,
    },
    /// One identifier for two kinds that cannot share it (Constraints 53 and
    /// 54).
    SharedIdentifier {
        /// The identifier, or `None` for one that is only implied.
        id: Option<QName>,
        /// The kind of the first statement.
        first: Kind,
        /// The kind of the second statement.
        second: Kind,
    },
    /// One identifier is used as an entity and as an activity (Constraint
    /// 55).
    EntityAndActivity {
        /// The identifier, or `None` for one that is only implied.
        id: Option<QName>,
    },
    /// An empty collection has a member (Constraint 56).
    EmptyCollectionMember {
        /// The collection.
        collection: Option<QName>,
    },
    /// Events that would each have to come before the next, around a cycle
    /// with a step that is strict (Constraints 30 to 49).
    OrderCycle {
        /// The cycle. Each entry ends at the event the next one starts from,
        /// and the last ends where the first starts. The first is strict.
        cycle: Vec<Precedence>,
    },
    /// Bundles share an identifier (section 7.2).
    RepeatedBundle {
        /// The identifier.
        id: QName,
        /// Positions in [`Document::bundles`].
        bundles: Vec<usize>,
    },
}

/// One argument in which two statements differ.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub struct Difference {
    /// The argument, or `None` for the identifier.
    pub argument: Option<FormalAttr>,
    /// The first statement's value.
    pub first: Term,
    /// The second statement's value.
    pub second: Term,
}

/// A value in a statement.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub enum Term {
    /// A name.
    Name(QName),
    /// A time.
    Time(DateTime),
    /// The placeholder `-` where it means that there is none.
    None,
    /// An argument that a statement leaves out, so that its value is
    /// unknown.
    Unknown {
        /// The statement.
        statement: usize,
        /// The kind the argument belongs to: the statement's own, or that of
        /// a statement it implies.
        kind: Kind,
        /// The argument, or `None` for the identifier.
        argument: Option<FormalAttr>,
    },
}

/// The five kinds of instantaneous event.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
#[non_exhaustive]
pub enum EventKind {
    /// The start of an activity.
    Start,
    /// The end of an activity.
    End,
    /// The generation of an entity.
    Generation,
    /// The use of an entity by an activity.
    Usage,
    /// The invalidation of an entity.
    Invalidation,
}

/// An event in the life of an entity or an activity.
///
/// All generations of one entity happen together, and so do its
/// invalidations and the starts and ends of one activity (Constraints 31, 32,
/// 39 and 40), so an event of these four kinds is known by its `object`.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub struct Event {
    /// What happens.
    pub kind: EventKind,
    /// The entity, or for a start or an end the activity. For a usage it is
    /// the entity used. `None` when no statement names it.
    pub object: Option<QName>,
    /// The activity of a usage, when one is named.
    pub activity: Option<QName>,
    /// The statement that states or implies the event, unless it is implied
    /// by an entity or activity statement found through `steps`.
    pub statement: Option<usize>,
}

/// One event comes before another.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub struct Precedence {
    /// The earlier event.
    pub from: Event,
    /// The later event.
    pub to: Event,
    /// Whether they cannot happen at the same time.
    pub strict: bool,
    /// The constraint that orders them.
    pub rule: Rule,
    /// The statement the constraint is applied to, or `None` for
    /// Constraints 30 and 36, which hold for every activity and entity.
    pub statement: Option<usize>,
}

/// One step of an explanation: `statements` give `fact` by `rule`.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub struct Step {
    /// The clause applied.
    pub rule: Rule,
    /// What follows.
    pub fact: Fact,
    /// The statements it follows from.
    pub statements: Vec<usize>,
}

/// What a [`Step`] concludes.
#[derive(Clone, Debug, PartialEq, Eq)]
#[non_exhaustive]
pub enum Fact {
    /// Two values are one.
    Same(Term, Term),
    /// A specialization of a declared entity counts as declared, with that
    /// entity's attributes (Inference 21).
    Declared(Option<QName>),
    /// An event takes place (Inferences 7 to 11 and 13).
    Occurs(Event),
    /// The identifier names an entity (true) or an activity (false).
    Typed {
        /// The identifier.
        id: Option<QName>,
        /// `true` for `entity`, `false` for `activity`.
        entity: bool,
    },
}
