//! The clauses of the specification by number and name.

use std::fmt;

/// The names of PROV-CONSTRAINTS 1 to 56, which are also their anchors.
const NAMES: [&str; 56] = [
    "optional-identifiers",
    "optional-attributes",
    "definition-short-forms",
    "optional-placeholders",
    "communication-generation-use-inference",
    "generation-use-communication-inference",
    "entity-generation-invalidation-inference",
    "activity-start-end-inference",
    "wasStartedBy-inference",
    "wasEndedBy-inference",
    "derivation-generation-use-inference",
    "revision-is-alternate-inference",
    "attribution-inference",
    "delegation-inference",
    "influence-inference",
    "alternate-reflexive",
    "alternate-transitive",
    "alternate-symmetric",
    "specialization-transitive",
    "specialization-alternate-inference",
    "specialization-attributes-inference",
    "key-object",
    "key-properties",
    "unique-generation",
    "unique-invalidation",
    "unique-wasStartedBy",
    "unique-wasEndedBy",
    "unique-startTime",
    "unique-endTime",
    "start-precedes-end",
    "start-start-ordering",
    "end-end-ordering",
    "usage-within-activity",
    "generation-within-activity",
    "wasInformedBy-ordering",
    "generation-precedes-invalidation",
    "generation-precedes-usage",
    "usage-precedes-invalidation",
    "generation-generation-ordering",
    "invalidation-invalidation-ordering",
    "derivation-usage-generation-ordering",
    "derivation-generation-generation-ordering",
    "wasStartedBy-ordering",
    "wasEndedBy-ordering",
    "specialization-generation-ordering",
    "specialization-invalidation-ordering",
    "wasAssociatedWith-ordering",
    "wasAttributedTo-ordering",
    "actedOnBehalfOf-ordering",
    "typing",
    "impossible-unspecified-derivation-generation-use",
    "impossible-specialization-reflexive",
    "impossible-property-overlap",
    "impossible-object-property-overlap",
    "entity-activity-disjoint",
    "membership-empty-collection",
];

const CONSTRAINTS: &str = "https://www.w3.org/TR/2013/REC-prov-constraints-20130430/";
const LINKS: &str = "https://www.w3.org/TR/2013/NOTE-prov-links-20130430/";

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
    /// PROV-LINKS section 2: a mention names two entities and a bundle.
    MentionArguments,
    /// PROV-LINKS section 5: a mention is a specialization.
    MentionSpecialization,
    /// PROV-LINKS section 5: an entity is the subject of one mention.
    UniqueMention,
}

impl Rule {
    /// The clause's number in PROV-CONSTRAINTS, for the numbered ones.
    #[must_use]
    pub fn number(self) -> Option<u8> {
        match self {
            Rule::Definition(n) | Rule::Inference(n) | Rule::Constraint(n) => Some(n),
            _ => None,
        }
    }

    /// Whether the rule is of PROV-LINKS, a Note, and not of
    /// PROV-CONSTRAINTS.
    #[must_use]
    pub fn is_link(self) -> bool {
        matches!(
            self,
            Rule::MentionArguments | Rule::MentionSpecialization | Rule::UniqueMention
        )
    }

    /// The clause's name in its specification, such as `unique-generation`.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Rule::Definition(n) | Rule::Inference(n) | Rule::Constraint(n) => NAMES
                .get(usize::from(n).wrapping_sub(1))
                .copied()
                .unwrap_or_default(),
            Rule::DistinctBundles => "bundle-constraints",
            Rule::MentionArguments => "term-mention",
            Rule::MentionSpecialization => "mention-specialization-inference",
            Rule::UniqueMention => "unique-mention",
        }
    }

    /// The address of the clause.
    #[must_use]
    pub fn url(self) -> String {
        let document = match self {
            _ if self.is_link() => LINKS,
            _ => CONSTRAINTS,
        };
        format!("{document}#{}", self.name())
    }
}

/// Writes the clause as the specification cites it, `Constraint 24` or
/// `PROV-LINKS unique-mention`.
impl fmt::Display for Rule {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Rule::Definition(n) => write!(f, "Definition {n}"),
            Rule::Inference(n) => write!(f, "Inference {n}"),
            Rule::Constraint(n) => write!(f, "Constraint {n}"),
            Rule::DistinctBundles => f.write_str("section 7.2"),
            Rule::MentionArguments | Rule::MentionSpecialization | Rule::UniqueMention => {
                write!(f, "PROV-LINKS {}", self.name())
            }
        }
    }
}
