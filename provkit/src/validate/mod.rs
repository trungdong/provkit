//! Validity by
//! [PROV-CONSTRAINTS](https://www.w3.org/TR/2013/REC-prov-constraints-20130430/).
//!
//! [`validate`] checks the top level and each bundle of a document on its
//! own, as section 7.2 has it, and returns a [`Report`]. Each [`Failure`] in
//! it names the [`Rule`] that is broken and statements that are enough to
//! break it. When there are at most 48 of them, each is also needed: without
//! any one, the others do not fail in this way.
//!
//! ```
//! # #[cfg(feature = "provn")]
//! # fn main() -> Result<(), provkit::Error> {
//! use provkit::{provn, validate::{validate, Rule}};
//!
//! let document = provn::read(
//!     "document
//!        prefix ex <http://example.org/>
//!        entity(ex:draft)
//!        entity(ex:report)
//!        wasDerivedFrom(ex:report, ex:draft)
//!        wasDerivedFrom(ex:draft, ex:report)
//!      endDocument",
//! )?;
//! let report = validate(&document);
//! assert!(!report.is_valid());
//! assert_eq!(report.failures[0].rule, Rule::Constraint(42));
//! assert_eq!(report.failures[0].statements, [0, 1, 2, 3]);
//! println!("{}", report.display(&document));
//! # Ok(())
//! # }
//! # #[cfg(not(feature = "provn"))]
//! # fn main() {}
//! ```
//!
//! The section on validation in
//! [CONFORMANCE.md](https://github.com/trungdong/provkit/blob/main/CONFORMANCE.md)
//! goes through the 56 rules: where each is implemented and tested, or why it
//! cannot change the verdict.
//!
//! # Which failures are reported
//!
//! Every statement without a mandatory argument, every pair of values that
//! would have to be one, every identifier, collection and derivation that
//! breaks an impossibility constraint, and for the order of events, cycles
//! that share no derivation. A document can hold more cycles than that, even
//! exponentially many, but correcting the ones reported and validating again
//! finds what is left. [`Validator::max_failures`] bounds the number, and
//! [`Report::truncated`] tells whether there can be more.
//!
//! # Time
//!
//! Nearly linear in the size of the document. Names are merged with
//! union-find, moving the smaller class into the larger, and cycles are found
//! by strongly connected components. The parts that could take longer, which
//! are the search for a shortest cycle and the explanations, stop at a budget
//! that is linear in the document. A cycle found after that is a cycle, but
//! may not be a shortest one. Nothing recurses over the data.

mod check;
mod explain;
mod graph;
mod merge;
mod report;
mod rows;
mod rule;
mod text;

pub use report::{
    Cause, Difference, Event, EventKind, Fact, Failure, Instance, Precedence, Report, Step, Term,
};
pub use rule::Rule;

use std::collections::HashMap;

use check::Check;

use crate::{Document, QName};

/// Settings of a validation. Start from [`Validator::new`].
#[derive(Clone, Debug)]
pub struct Validator {
    max_failures: usize,
    links: bool,
}

impl Default for Validator {
    fn default() -> Self {
        Self {
            max_failures: 100,
            links: true,
        }
    }
}

impl Validator {
    /// The default settings: up to 100 failures, with the rules for
    /// `mentionOf`.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// Stop after `limit` failures. A limit of 0 counts as 1.
    #[must_use]
    pub fn max_failures(mut self, limit: usize) -> Self {
        self.max_failures = limit.max(1);
        self
    }

    /// Whether `mentionOf` follows the rules of
    /// [PROV-LINKS](https://www.w3.org/TR/2013/NOTE-prov-links-20130430/)
    /// sections 2 and 5, which is the default. PROV-CONSTRAINTS itself has no rule
    /// for it, so with `false` a mention never makes a document invalid.
    #[must_use]
    pub fn links(mut self, apply: bool) -> Self {
        self.links = apply;
        self
    }

    /// Validates the top level and each bundle of `document`.
    #[must_use]
    pub fn validate(&self, document: &Document) -> Report {
        let mut report = Report::default();
        self.repeated_bundles(document, &mut report);
        let mut check = Check::default();
        let mut spare = Check::default();
        let bundles = (0..document.bundles.len()).map(Instance::Bundle);
        for instance in std::iter::once(Instance::TopLevel).chain(bundles) {
            // One more than fits tells a full report from a cut one.
            let limit = (self.max_failures + 1).saturating_sub(report.failures.len());
            if limit == 0 {
                break;
            }
            report.truncated |= explain::failures(
                &mut check,
                &mut spare,
                instance.records(document),
                instance,
                self.links,
                limit,
                &mut report.failures,
            );
        }
        if report.failures.len() > self.max_failures {
            report.failures.truncate(self.max_failures);
            report.truncated = true;
        }
        report
    }

    /// Section 7.2: no two bundles have one identifier.
    fn repeated_bundles(&self, document: &Document, report: &mut Report) {
        let mut positions: HashMap<&QName, Vec<usize>> = HashMap::new();
        for (i, bundle) in document.bundles.iter().enumerate() {
            positions.entry(&bundle.id).or_default().push(i);
        }
        let mut repeated: Vec<_> = positions
            .into_iter()
            .filter(|(_, at)| at.len() > 1)
            .collect();
        repeated.sort_unstable_by_key(|(_, at)| at[0]);
        let failures = repeated.into_iter().take(self.max_failures + 1);
        report
            .failures
            .extend(failures.map(|(id, bundles)| Failure {
                instance: Instance::Document,
                rule: Rule::DistinctBundles,
                cause: Cause::RepeatedBundle {
                    id: id.clone(),
                    bundles,
                },
                steps: Vec::new(),
                statements: Vec::new(),
            }));
    }
}

/// Validates `document` with the default settings.
#[must_use]
pub fn validate(document: &Document) -> Report {
    Validator::new().validate(document)
}

#[cfg(test)]
mod tests;
