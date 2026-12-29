//! Tests of the validator.

#[cfg(feature = "provn")]
mod clauses;
mod random;
mod shapes;

use std::collections::BTreeSet;

use super::*;
use crate::Document;

/// The numbers of the clauses a report names as broken, with 0 for a missing
/// argument or a repeated bundle, which have no number of their own.
fn numbers(report: &Report) -> BTreeSet<u8> {
    let number = |failure: &Failure| match failure.rule {
        Rule::Constraint(n) => n,
        _ => 0,
    };
    report.failures.iter().map(number).collect()
}

/// `document` with only the statements of `instance` that `keep` takes, and
/// no other instance.
fn part(document: &Document, instance: Instance, keep: impl Fn(usize) -> bool) -> Document {
    let records = instance.records(document).iter().enumerate();
    let mut part = Document::new();
    part.namespaces = document.namespaces.clone();
    part.records = records
        .filter(|(n, _)| keep(*n))
        .map(|(_, record)| record.clone())
        .collect();
    part
}

/// Random documents of every style.
fn documents(seeds: std::ops::Range<u64>) -> impl Iterator<Item = (u64, Document)> {
    seeds.map(|seed| {
        (
            seed,
            random::document(seed, 3 + usize::try_from(seed % 14).unwrap()),
        )
    })
}

fn unlimited() -> Validator {
    Validator::new().max_failures(1_000_000)
}

#[test]
fn the_named_statements_cause_the_failure_and_each_is_needed() {
    let mut seen = BTreeSet::new();
    for (seed, document) in documents(0..6_000) {
        for failure in unlimited().validate(&document).failures {
            if failure.rule == Rule::DistinctBundles {
                continue;
            }
            seen.insert(failure.rule);
            assert_ne!(failure.statements.len(), 0);
            let named = |n: usize| failure.statements.contains(&n);
            let broken = |part: &Document| {
                let failures = unlimited().validate(part).failures;
                failures.iter().any(|f| explain::is_same_fault(f, &failure))
            };
            let alone = part(&document, failure.instance, named);
            // A failure of the same rule by all of these statements, though
            // of two that differ in one more thing the other can be told.
            let failures = unlimited().validate(&alone).failures;
            let all = failure.statements.len();
            assert!(
                failures
                    .iter()
                    .any(|f| f.rule == failure.rule && f.statements.len() == all),
                "seed {seed}: {}",
                failure.display(&document)
            );
            for &without in &failure.statements {
                let less = part(&document, failure.instance, |n| named(n) && n != without);
                assert!(
                    !broken(&less),
                    "seed {seed}, without {without}: {}",
                    failure.display(&document)
                );
            }
        }
    }
    let rest = (22..=29).chain(51..=56).chain([42]).map(Rule::Constraint);
    for rule in rest.chain([Rule::Definition(4), Rule::UniqueMention]) {
        assert!(seen.contains(&rule), "{rule} never failed");
    }
}

#[test]
fn deleting_the_named_statements_ends_in_a_valid_document() {
    let (mut most, mut total, mut broken) = (0, 0, 0);
    for (seed, document) in documents(6_000..8_000) {
        let mut left = part(&document, Instance::TopLevel, |_| true);
        let mut rounds = 0;
        loop {
            let report = unlimited().validate(&left);
            if report.is_valid() {
                break;
            }
            let named: BTreeSet<usize> = report
                .failures
                .iter()
                .flat_map(|f| f.statements.iter().copied())
                .collect();
            assert!(!named.is_empty(), "seed {seed}");
            rounds += 1;
            left = part(&left, Instance::TopLevel, |n| !named.contains(&n));
        }
        most = most.max(rounds);
        total += rounds;
        broken += usize::from(rounds > 0);
    }
    // One round is enough for nearly all of them, because a report names
    // every independent fault. A second is for a fault that a failed merge
    // or a shorter cycle hid.
    assert!(most <= 3, "{most} rounds");
    assert!(
        broken > 800 && total <= broken + broken / 50,
        "{total} of {broken}"
    );
}

#[test]
fn a_part_of_a_valid_document_is_valid() {
    let mut valid = 0;
    for (seed, document) in documents(8_000..14_000) {
        let whole = unlimited().validate(&document).is_valid();
        valid += usize::from(whole);
        let mut random = random::Random::new(seed ^ 0xff);
        let kept: Vec<bool> = document.records.iter().map(|_| random.chance(70)).collect();
        let less = part(&document, Instance::TopLevel, |n| kept[n]);
        assert!(
            !whole || unlimited().validate(&less).is_valid(),
            "seed {seed}"
        );
    }
    assert!(valid > 1_000, "{valid}");
}

#[test]
fn the_order_of_statements_does_not_change_the_answer() {
    for (seed, document) in documents(14_000..18_000) {
        let mut mixed = document.clone();
        let mut random = random::Random::new(seed);
        for i in (1..mixed.records.len()).rev() {
            mixed.records.swap(i, random.below(i + 1));
        }
        let (a, b) = (
            unlimited().validate(&document),
            unlimited().validate(&mixed),
        );
        assert_eq!(a.is_valid(), b.is_valid(), "seed {seed}");
        // After a failed merge, what else is found depends on which of the
        // conflicting statements came first.
        if numbers(&a)
            .iter()
            .chain(&numbers(&b))
            .all(|n| !(22..30).contains(n))
        {
            assert_eq!(numbers(&a), numbers(&b), "seed {seed}");
        }
    }
}

#[test]
fn the_limit_does_not_change_the_answer() {
    for (seed, document) in documents(18_000..20_000) {
        let whole = unlimited().validate(&document);
        let one = Validator::new().max_failures(1).validate(&document);
        assert_eq!(
            one.failures.len(),
            whole.failures.len().min(1),
            "seed {seed}"
        );
        assert_eq!(one.truncated, whole.failures.len() > 1, "seed {seed}");
    }
}

/// The edges that `check::decides` leaves out of the event graph close no
/// cycle that is not closed without them, and no shorter one.
#[test]
fn ends_usages_and_invalidations_decide_nothing() {
    let shortest = |faults: &[check::Fault]| {
        let length = |fault: &check::Fault| match fault {
            check::Fault::Order { edges } => Some(edges.len()),
            _ => None,
        };
        faults.iter().filter_map(length).min()
    };
    let (mut small, mut whole) = (Check::default(), Check::default());
    whole.complete = true;
    let mut cycles = 0;
    let documents: Vec<_> = documents(20_000..40_000).collect();
    for (seed, document) in &documents {
        let limit = 1_000_000;
        let a = small.run(document.records.iter(), true, limit).faults;
        let b = whole.run(document.records.iter(), true, limit).faults;
        assert_eq!(a.is_empty(), b.is_empty(), "seed {seed}");
        // A usage that shares its identifier or failed to merge need not be
        // the usage of its derivation.
        let broken = |f: &check::Fault| {
            matches!(f, check::Fault::Shared { .. } | check::Fault::Clash { .. })
        };
        if !a.iter().any(broken) {
            assert_eq!(shortest(&a), shortest(&b), "seed {seed}");
            cycles += usize::from(shortest(&a).is_some());
        }
    }
    assert!(cycles > 500, "{cycles}");
}

#[test]
fn large_documents_of_many_shapes_get_their_verdict() {
    // This guards the verdicts and, on the small stack of a test thread, that
    // nothing recurses over the data. `timings` measures the time.
    for (name, valid, build) in shapes::all(40_000) {
        let report = validate(&build());
        assert_eq!(report.is_valid(), valid, "{name}");
    }
}

/// Prints the time each shape takes. `PROVKIT_SIZE` sets the number of
/// statements, which is a million without it.
#[test]
#[ignore = "prints timings"]
fn timings() {
    let size = std::env::var("PROVKIT_SIZE").map_or(1_000_000, |n| n.parse().unwrap());
    for (name, _, build) in shapes::all(size) {
        let document = build();
        let statements = document.all_records().count();
        let mut times: Vec<_> = (0..3)
            .map(|_| {
                let start = std::time::Instant::now();
                let report = std::hint::black_box(validate(&document));
                (start.elapsed(), report.failures.len(), report.truncated)
            })
            .collect();
        times.sort();
        let (time, failures, truncated) = times[1];
        println!("{name:45} {statements:>9} {time:>12.3?} {failures:>4} {truncated}");
    }
}

/// Compares the verdict on random documents with another validator that reads
/// one PROV-JSON document on each line of its standard input and answers with
/// one JSON object, with `valid`, `violations` and, when merging failed,
/// `normal_form`. Set `PROVKIT_ORACLE` to its command, and `PROVKIT_SEEDS` to
/// a range such as `0..10000`.
#[cfg(feature = "json")]
#[test]
#[ignore = "needs another validator"]
fn agrees_with_another_validator() {
    use std::io::{BufRead as _, BufReader, Write as _};
    use std::process::{Command, Stdio};

    let command = std::env::var("PROVKIT_ORACLE").expect("PROVKIT_ORACLE is set");
    let range = std::env::var("PROVKIT_SEEDS").unwrap_or_else(|_| "0..1000".to_owned());
    let (from, to) = range.split_once("..").expect("a range");
    let seeds = from.parse::<u64>().unwrap()..to.parse::<u64>().unwrap();
    let mut child = Command::new("sh")
        .args(["-c", &command])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut input = child.stdin.take().unwrap();
    let mut answers = BufReader::new(child.stdout.take().unwrap()).lines();
    let validator = Validator::new().links(false).max_failures(10_000);
    let (mut invalid, mut differ, mut buckets) = (0, Vec::new(), [0; 3]);
    let mut seen: std::collections::BTreeMap<u8, usize> = std::collections::BTreeMap::new();
    for seed in seeds.clone() {
        let document = random::document(seed, 3 + usize::try_from(seed % 12).unwrap());
        // Records that share an identifier in one section are an array, and
        // a repeated bundle cannot be written.
        let mut names = std::collections::HashSet::new();
        if !document.bundles.iter().all(|b| names.insert(&b.id)) {
            continue;
        }
        let text = crate::json::to_string(&document).unwrap();
        let line: serde_json::Value = serde_json::from_str(&text).unwrap();
        writeln!(input, "{line}").unwrap();
        input.flush().unwrap();
        let answer = answers.next().expect("an answer").unwrap();
        let answer: serde_json::Value = serde_json::from_str(&answer).unwrap();
        let theirs = answer["valid"].as_bool();
        // The text is read back, so that both see one order of statements.
        let document = crate::json::read(&text).unwrap();
        let report = validator.validate(&document);
        let ours = numbers(&report);
        for &n in &ours {
            *seen.entry(n).or_default() += 1;
        }
        invalid += usize::from(!report.is_valid());
        let mut same = theirs == Some(report.is_valid());
        for (bucket, member) in [(0, "unnumbered"), (1, "ignored"), (2, "normal_form")] {
            buckets[bucket] += usize::from(answer.get(member).is_some());
        }
        // What a statement without a mandatory argument still says is a
        // choice, and its document is invalid either way. Two relations that
        // Constraint 53 keeps apart are not compared as influences here, so
        // what would follow from their being one influence is not reported
        // beside the shared identifier.
        if answer.get("normal_form").is_none() && !ours.contains(&0) {
            let decisive = |n: &u8| *n == 42 || *n > 49;
            let theirs: BTreeSet<u8> = answer["violations"]
                .as_array()
                .into_iter()
                .flatten()
                .map(|n| u8::try_from(n.as_u64().unwrap()).unwrap())
                .filter(decisive)
                .collect();
            same &= if ours.contains(&53) {
                ours.is_subset(&theirs)
            } else {
                ours == theirs
            };
        }
        if !same {
            differ.push((seed, answer, report.display(&document).to_string(), line));
        }
    }
    drop(input);
    let _ = child.wait();
    eprintln!(
        "{range}: {invalid} invalid, by clause {seen:?}, {} differ",
        differ.len()
    );
    eprintln!("unnumbered, ignored, no normal form: {buckets:?}");
    for (seed, answer, report, line) in differ.iter().take(3) {
        eprintln!("seed {seed}\n{line}\ntheirs {answer}\nours {report}\n");
    }
    assert_eq!(differ.len(), 0);
}
