//! Validity by
//! [PROV-CONSTRAINTS](https://www.w3.org/TR/2013/REC-prov-constraints-20130430/).

mod report;

pub use report::{
    Cause, Difference, Event, EventKind, Fact, Failure, Instance, Precedence, Report, Rule, Step,
    Term,
};

use crate::Document;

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
    /// section 5, which is the default. PROV-CONSTRAINTS itself has no rule
    /// for it, so with `false` a mention never makes a document invalid.
    #[must_use]
    pub fn links(mut self, apply: bool) -> Self {
        self.links = apply;
        self
    }

    /// Validates the top level and each bundle of `document`.
    #[must_use]
    pub fn validate(&self, document: &Document) -> Report {
        let _ = (document, self.max_failures, self.links);
        unimplemented!("the validator's engine is not written yet")
    }
}

/// Validates `document` with the default settings.
#[must_use]
pub fn validate(document: &Document) -> Report {
    Validator::new().validate(document)
}
