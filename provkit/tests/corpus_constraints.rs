//! Validates the constraints files of the corpus.

mod common;

use std::collections::BTreeSet;

use common::{Report, corpus_dir, files, only, pairs};
use provkit::validate::{Rule, Validator};

const SIZE: usize = 173;

/// The files whose name says one thing and the text of PROV-CONSTRAINTS
/// another. The validator follows the text, and nothing in it knows these
/// names.
///
/// - No constraint says that an activity uses an entity once: Constraints 24
///   to 27 are about generations, invalidations, starts and ends. The first
///   four have two usages of one entity by one activity.
/// - The activity of a delegation is an expandable parameter in Table 3, so a
///   delegation without one unifies with a delegation with one
///   (`delegation-fail4`).
/// - The responsible agent is not in Table 3, so no delegation can leave it
///   out (`delegation-success3` and `delegation-success4`).
const DISPUTED: [&str; 7] = [
    "delegation-fail4.json",
    "delegation-success3.json",
    "delegation-success4.json",
    "usage-fail1.json",
    "usage-fail5.json",
    "usage-fail6.json",
    "usage-fail7.json",
];

/// The files that only PROV-LINKS, a Note, makes invalid. PROV-CONSTRAINTS
/// has no rule about `mentionOf`.
const BY_LINKS: [&str; 2] = ["mention-fail3.json", "mention-fail4.json"];

/// The rule that a file's name gives after the kind of its statements, where
/// it gives one.
fn named(name: &str) -> Option<u8> {
    let (_, rules) = name.strip_suffix(".json")?.split_once("-FAIL-")?;
    rules.rsplit_once('c')?.1.parse().ok()
}

#[test]
fn the_constraints_corpus_gets_the_verdicts_of_its_names() {
    let mut report = Report::default();
    // The reader refuses these, and their names say that they are invalid.
    let refused = pairs("excluded_constraints.tsv");
    let mut disputed = Vec::new();
    let mut by_links = Vec::new();
    for (name, text) in files(&corpus_dir("constraints"), "json") {
        report.checked += 1;
        let invalid = name.to_lowercase().contains("fail");
        if refused.iter().any(|(n, _)| *n == name) {
            if !invalid || provkit::json::read(&text).is_ok() {
                report.fail(&name, "expected an invalid file that does not read");
            }
            continue;
        }
        let Some(document) = report.read_json(&name, &text) else {
            continue;
        };
        let found = Validator::new().validate(&document);
        if found.is_valid() == invalid {
            disputed.push(name.clone());
        }
        if found.is_valid() != Validator::new().links(false).validate(&document).is_valid() {
            by_links.push(name.clone());
        }
        let rules: BTreeSet<Rule> = found.failures.iter().map(|f| f.rule).collect();
        if let Some(number) = named(&name) {
            if rules != BTreeSet::from([Rule::Constraint(number)]) {
                report.fail(
                    &name,
                    format!("expected Constraint {number}, got {rules:?}"),
                );
            }
        }
    }
    if only().is_none() {
        if disputed != DISPUTED {
            report.fail("disputed", format!("{disputed:?}, expected {DISPUTED:?}"));
        }
        if by_links != BY_LINKS {
            report.fail("by links", format!("{by_links:?}, expected {BY_LINKS:?}"));
        }
    }
    report.finish(SIZE);
}
