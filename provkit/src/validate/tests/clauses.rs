//! Small documents for each clause, with the answer read from its text.
//! Every document that is invalid stands beside one that differs from it as
//! little as possible and is valid.

use std::collections::BTreeSet;

use super::{numbers, unlimited};
use crate::validate::check::{Check, End};
use crate::validate::rows::Role;
use crate::validate::{Cause, EventKind, Fact, Failure, Instance, Report, Rule, Validator};
use crate::{Document, Kind, provn};

fn read(body: &str) -> Document {
    let text = format!("document\nprefix ex <http://example.org/>\n{body}\nendDocument");
    provn::read_with(&text, provn::Profile::Default).unwrap_or_else(|e| panic!("{body}: {e}"))
}

fn repeated(times: usize, one: impl Fn(usize) -> String) -> String {
    (0..times).map(one).collect()
}

fn validated(body: &str) -> Report {
    unlimited().validate(&read(body))
}

#[track_caller]
fn valid(body: &str) {
    let document = read(body);
    let report = unlimited().validate(&document);
    assert!(report.is_valid(), "{body}\n{}", report.display(&document));
}

/// Asserts that exactly the constraints `expected` fail. 0 is a missing
/// argument.
#[track_caller]
fn invalid(expected: &[u8], body: &str) -> Vec<Failure> {
    let document = read(body);
    let report = unlimited().validate(&document);
    let expected: BTreeSet<u8> = expected.iter().copied().collect();
    assert_eq!(
        numbers(&report),
        expected,
        "{body}\n{}",
        report.display(&document)
    );
    report.failures
}

/// Every clause that the steps and the cycle of a failure use.
fn rules(failure: &Failure) -> BTreeSet<Rule> {
    let mut rules: BTreeSet<Rule> = failure.steps.iter().map(|s| s.rule).collect();
    rules.insert(failure.rule);
    if let Cause::OrderCycle { cycle } = &failure.cause {
        rules.extend(cycle.iter().map(|p| p.rule));
    }
    rules
}

#[track_caller]
fn uses(failures: &[Failure], rule: Rule) {
    assert!(
        failures.iter().any(|f| rules(f).contains(&rule)),
        "{rule} is not named in {failures:#?}"
    );
}

/// The orders that constraint `rule` puts on the events of a document, each
/// as the two roles with the names of their entity, activity or usage.
fn orders(rule: u8, body: &str) -> Vec<(Role, String, Role, String)> {
    let document = read(&format!(
        "{body}\nwasDerivedFrom(ex:unrelated1, ex:unrelated2)"
    ));
    let mut check = Check::default();
    check.complete = true;
    check.run(document.records.iter(), true, 10);
    let name = |end: End| {
        let name = check.merge.name_of(end.term);
        name.map_or("-".to_owned(), |q| q.local().to_owned())
    };
    check
        .orders()
        .into_iter()
        .filter(|order| order.rule == rule)
        .map(|order| {
            (
                order.from.role,
                name(order.from),
                order.to.role,
                name(order.to),
            )
        })
        .collect()
}

#[track_caller]
fn ordered(rule: u8, body: &str, expected: &[(Role, &str, Role, &str)]) {
    let mut found = orders(rule, body);
    let mut expected: Vec<_> = expected
        .iter()
        .map(|&(a, x, b, y)| (a, x.to_owned(), b, y.to_owned()))
        .collect();
    let key = |o: &(Role, String, Role, String)| (o.0 as u8, o.1.clone(), o.2 as u8, o.3.clone());
    found.sort_by_key(key);
    found.dedup();
    expected.sort_by_key(key);
    assert_eq!(found, expected, "{body}");
}

use Role::{End as Ends, Generation, Invalidation, Start, Usage};

#[test]
fn definition_1_an_identifier_left_out_is_unknown() {
    // Two usages without an identifier are two usages.
    valid("used(ex:a1, ex:e1, -) used(ex:a1, ex:e2, -)");
    valid("used(-; ex:a1, ex:e1, -) used(-; ex:a1, ex:e2, -)");
    invalid(
        &[23],
        "used(ex:u; ex:a1, ex:e1, -) used(ex:u; ex:a1, ex:e2, -)",
    );
}

#[test]
fn definitions_2_and_3_attributes_and_short_forms_mean_the_long_form() {
    valid(
        "activity(ex:a) activity(ex:a, [ex:k=1]) activity(ex:a, -, -)
         activity(ex:a, 2011-11-16T16:05:00, -, [ex:k=2])
         wasGeneratedBy(ex:g; ex:e) wasGeneratedBy(ex:g; ex:e, -, -, [ex:k=1])",
    );
    // The short derivation has `-` for its activity, and so differs.
    invalid(
        &[23],
        "wasDerivedFrom(ex:d; ex:e2, ex:e1) wasDerivedFrom(ex:d; ex:e2, ex:e1, ex:a, -, -)",
    );
}

#[test]
fn definition_4_an_expandable_argument_unifies_and_a_constant_one_does_not() {
    // Table 3, the expandable arguments.
    for (one, other) in [
        (
            "activity(ex:x, -, -)",
            "activity(ex:x, 2011-11-16T16:05:00, 2011-11-16T18:00:00)",
        ),
        (
            "used(ex:x; ex:a, -, -)",
            "used(ex:x; ex:a, ex:e, 2011-11-16T16:05:00)",
        ),
        (
            "wasGeneratedBy(ex:x; ex:e, -, -)",
            "wasGeneratedBy(ex:x; ex:e, ex:a, 2011-11-16T16:05:00)",
        ),
        (
            "wasStartedBy(ex:x; ex:a2, -, -, -)",
            "wasStartedBy(ex:x; ex:a2, ex:e, ex:a1, 2011-11-16T16:05:00)",
        ),
        (
            "wasEndedBy(ex:x; ex:a2, -, -, -)",
            "wasEndedBy(ex:x; ex:a2, ex:e, ex:a1, 2011-11-16T16:05:00)",
        ),
        (
            "wasInvalidatedBy(ex:x; ex:e, -, -)",
            "wasInvalidatedBy(ex:x; ex:e, ex:a, 2011-11-16T16:05:00)",
        ),
        (
            "wasAssociatedWith(ex:x; ex:a, -, -)",
            "wasAssociatedWith(ex:x; ex:a, ex:ag, -)",
        ),
        (
            "actedOnBehalfOf(ex:x; ex:ag2, ex:ag1, -)",
            "actedOnBehalfOf(ex:x; ex:ag2, ex:ag1, ex:a)",
        ),
        (
            "wasDerivedFrom(ex:x; ex:e2, ex:e1, ex:a, -, -)",
            "wasDerivedFrom(ex:x; ex:e2, ex:e1, ex:a, ex:g, ex:u)",
        ),
    ] {
        valid(&format!("{one} {other}"));
        valid(&format!("{other} {one}"));
    }
    // Table 3, the four that are not.
    for (one, other) in [
        (
            "wasAssociatedWith(ex:x; ex:a, ex:ag, -)",
            "wasAssociatedWith(ex:x; ex:a, ex:ag, ex:pl)",
        ),
        (
            "wasDerivedFrom(ex:x; ex:e2, ex:e1, -, -, -)",
            "wasDerivedFrom(ex:x; ex:e2, ex:e1, ex:a, -, -)",
        ),
    ] {
        invalid(&[23], &format!("{one} {other}"));
        invalid(&[23], &format!("{other} {one}"));
    }
    let failures = invalid(
        &[23, 51],
        "wasDerivedFrom(ex:x; ex:e2, ex:e1, -, ex:g, -) wasDerivedFrom(ex:x; ex:e2, ex:e1, -, -, ex:u)",
    );
    let conflict = failures
        .iter()
        .find(|f| f.rule == Rule::Constraint(23))
        .unwrap();
    let Cause::Conflict { differences, .. } = &conflict.cause else {
        panic!("{conflict:?}");
    };
    assert_eq!(differences.len(), 2, "the generation and the usage");
}

#[test]
fn definition_4_a_mandatory_argument_cannot_be_left_out() {
    for statement in [
        "used(-, ex:e, -)",
        "wasGeneratedBy(-, ex:a, -)",
        "wasInvalidatedBy(-, ex:a, -)",
        "wasStartedBy(-, ex:e, ex:a, -)",
        "wasEndedBy(-, ex:e, ex:a, -)",
        "wasInformedBy(ex:a, -)",
        "wasInformedBy(-, ex:a)",
        "wasDerivedFrom(-, ex:e)",
        "wasDerivedFrom(ex:e, -)",
        "wasAttributedTo(ex:e, -)",
        "wasAttributedTo(-, ex:ag)",
        "wasAssociatedWith(-, ex:ag, -)",
        "actedOnBehalfOf(ex:ag, -, ex:a)",
        "actedOnBehalfOf(-, ex:ag, ex:a)",
        "wasInfluencedBy(ex:x, -)",
        "wasInfluencedBy(-, ex:x)",
    ] {
        let failures = invalid(&[0], statement);
        assert!(matches!(failures[0].cause, Cause::MissingArgument { .. }));
        assert_eq!(failures[0].rule, Rule::Definition(4));
        assert_eq!(failures[0].statements, [0]);
    }
}

#[test]
fn inferences_5_and_6_order_nothing_beyond_constraint_35() {
    // A communication stands for a generation and a usage of some entity.
    let both = "activity(ex:a1) activity(ex:a2)";
    let communicated = format!("{both} wasInformedBy(ex:a2, ex:a1)");
    let exchanged = format!("{both} wasGeneratedBy(ex:e, ex:a1, -) used(ex:a2, ex:e, -)");
    ordered(35, &communicated, &[(Start, "a1", Ends, "a2")]);
    ordered(35, &exchanged, &[]);
    ordered(
        34,
        &exchanged,
        &[
            (Start, "a1", Generation, "e"),
            (Generation, "e", Ends, "a1"),
        ],
    );
    valid(&communicated);
    valid(&exchanged);
}

#[test]
fn inference_7_a_declared_entity_is_generated() {
    // Without `entity(ex:e)` nothing says that it was ever generated.
    valid("wasDerivedFrom(ex:e, ex:e)");
    uses(
        &invalid(&[42], "entity(ex:e) wasDerivedFrom(ex:e, ex:e)"),
        Rule::Inference(7),
    );
    ordered(36, "entity(ex:e)", &[(Generation, "e", Invalidation, "e")]);
    ordered(36, "wasInvalidatedBy(ex:e, -, -)", &[]);
}

#[test]
fn inference_8_a_declared_activity_starts_and_ends_at_its_times() {
    ordered(30, "activity(ex:a)", &[(Start, "a", Ends, "a")]);
    ordered(30, "wasStartedBy(ex:a, -, -, -)", &[]);
    // The agent has to start before it generates e2, which e1 follows.
    let rest = "wasGeneratedBy(ex:e1, ex:a, -) wasStartedBy(ex:a, ex:e2, -, -) \
                wasDerivedFrom(ex:e2, ex:e1)";
    invalid(&[42], rest);
    let failures = invalid(
        &[42],
        "activity(ex:ag) wasAttributedTo(ex:e1, ex:ag) wasStartedBy(ex:ag, ex:e2, -, -)
         wasDerivedFrom(ex:e2, ex:e1)",
    );
    uses(&failures, Rule::Constraint(48));
}

#[test]
fn inferences_9_and_10_a_trigger_is_generated_by_the_starter() {
    for (statement, inference) in [("wasStartedBy", 9), ("wasEndedBy", 10)] {
        // e1 is generated by a1, so after a1 starts, which e2 triggers.
        let body = |by: &str| {
            format!(
                "{statement}(ex:a, ex:e1, {by}, -) wasStartedBy(ex:a1, ex:e2, -, -)
                 wasDerivedFrom(ex:e2, ex:e1)"
            )
        };
        uses(&invalid(&[42], &body("ex:a1")), Rule::Inference(inference));
        valid(&body("-"));
        valid(&body("ex:a3"));
    }
    // With the trigger unknown as well, a1 still starts before a2, because a1
    // generates the trigger.
    invalid(
        &[42],
        "wasStartedBy(ex:a2, -, ex:a1, -) wasGeneratedBy(ex:e2, ex:a2, -)
         wasStartedBy(ex:a1, ex:e3, -, -) wasDerivedFrom(ex:e3, ex:e2)",
    );
}

#[test]
fn inference_11_a_derivation_with_an_activity_has_a_usage_and_a_generation() {
    let failures = invalid(&[42], "wasDerivedFrom(ex:e, ex:e, ex:a, -, -)");
    uses(&failures, Rule::Inference(11));
    valid("wasDerivedFrom(ex:e, ex:e, -, -, -)");
    // The two events carry the names given, which are identifiers like any
    // other.
    let derivation = "wasDerivedFrom(ex:e2, ex:e1, ex:a, ex:g, ex:u)";
    valid(&format!(
        "{derivation} used(ex:u; ex:a, ex:e1, -) wasGeneratedBy(ex:g; ex:e2, ex:a, -)"
    ));
    invalid(&[23], &format!("{derivation} used(ex:u; ex:a, ex:e3, -)"));
    invalid(&[23], &format!("{derivation} used(ex:u; ex:a3, ex:e1, -)"));
    invalid(
        &[23],
        &format!("{derivation} wasGeneratedBy(ex:g; ex:e3, ex:a, -)"),
    );
    invalid(
        &[24],
        &format!("{derivation} wasGeneratedBy(ex:g2; ex:e2, ex:a, -)"),
    );
    invalid(&[53], "wasDerivedFrom(ex:e2, ex:e1, ex:a, ex:x, ex:x)");
    invalid(
        &[53],
        "wasDerivedFrom(ex:e2, ex:e1, ex:a, ex:g, ex:u) used(ex:g; ex:a, ex:e1, -)",
    );
    invalid(&[54], &format!("{derivation} entity(ex:g)"));
    invalid(&[54], &format!("{derivation} agent(ex:u)"));
}

#[test]
fn inferences_12_and_16_to_20_alternates_only_type_their_entities() {
    valid(
        "entity(ex:e1) entity(ex:e2) wasDerivedFrom(ex:e2, ex:e1, [prov:type='prov:Revision'])
         alternateOf(ex:e1, ex:e2) alternateOf(ex:e2, ex:e1) alternateOf(ex:e1, ex:e1)",
    );
    invalid(&[55], "activity(ex:x) alternateOf(ex:x, ex:e)");
    invalid(&[55], "activity(ex:x) alternateOf(ex:e, ex:x)");
}

#[test]
fn inference_13_an_attributed_entity_is_generated() {
    // ag is an entity that has to exist before e, from which it is derived.
    let failures = invalid(
        &[42],
        "entity(ex:ag) wasAttributedTo(ex:e, ex:ag) wasDerivedFrom(ex:ag, ex:e)",
    );
    uses(&failures, Rule::Inference(13));
    uses(&failures, Rule::Constraint(48));
    valid("wasAttributedTo(ex:e, ex:ag) wasDerivedFrom(ex:ag, ex:e)");
}

#[test]
fn inference_14_both_agents_of_a_delegation_are_associated() {
    ordered(
        47,
        "activity(ex:a) entity(ex:ag1) entity(ex:ag2) actedOnBehalfOf(ex:ag2, ex:ag1, ex:a)",
        &[
            (Start, "a", Invalidation, "ag1"),
            (Start, "a", Invalidation, "ag2"),
            (Generation, "ag1", Ends, "a"),
            (Generation, "ag2", Ends, "a"),
        ],
    );
    // The inferred association has a plan of its own, so it takes no part in
    // another.
    valid(
        "wasAssociatedWith(ex:x; ex:a, ex:ag2, -) actedOnBehalfOf(ex:ag2, ex:ag1, ex:a)
         wasAssociatedWith(ex:y; ex:a, ex:ag1, ex:plan)",
    );
}

#[test]
fn inference_15_a_relation_is_an_influence_under_its_identifier() {
    let failures = invalid(
        &[23],
        "used(ex:x; ex:a, ex:e, -) wasInfluencedBy(ex:x; ex:a, ex:other)",
    );
    uses(&failures, Rule::Inference(15));
    let relations = [
        ("wasGeneratedBy(ex:x; ex:p, ex:q, -)", "ex:p", "ex:q"),
        ("used(ex:x; ex:p, ex:q, -)", "ex:p", "ex:q"),
        ("wasInformedBy(ex:x; ex:p, ex:q)", "ex:p", "ex:q"),
        ("wasStartedBy(ex:x; ex:p, ex:q, ex:r, -)", "ex:p", "ex:q"),
        ("wasEndedBy(ex:x; ex:p, ex:q, ex:r, -)", "ex:p", "ex:q"),
        ("wasInvalidatedBy(ex:x; ex:p, ex:q, -)", "ex:p", "ex:q"),
        (
            "wasDerivedFrom(ex:x; ex:p, ex:q, ex:r, -, -)",
            "ex:p",
            "ex:q",
        ),
        ("wasAttributedTo(ex:x; ex:p, ex:q)", "ex:p", "ex:q"),
        ("wasAssociatedWith(ex:x; ex:p, ex:q, ex:r)", "ex:p", "ex:q"),
        ("actedOnBehalfOf(ex:x; ex:p, ex:q, ex:r)", "ex:p", "ex:q"),
    ];
    for (relation, to, from) in relations {
        valid(&format!("{relation} wasInfluencedBy(ex:x; {to}, {from})"));
        invalid(
            &[23],
            &format!("{relation} wasInfluencedBy(ex:x; {to}, ex:z)"),
        );
        invalid(
            &[23],
            &format!("wasInfluencedBy(ex:x; ex:z, {from}) {relation}"),
        );
    }
    // An argument that is left out takes the influence's value: the entity
    // used is then the activity a2.
    invalid(
        &[55],
        "used(ex:x; ex:a, -, -) wasInfluencedBy(ex:x; ex:a, ex:a2) activity(ex:a2)",
    );
    // A derivation may share an identifier with an attribution, which it then
    // has to agree with.
    valid("wasDerivedFrom(ex:x; ex:e, ex:ag) wasAttributedTo(ex:x; ex:e, ex:ag)");
    invalid(
        &[23],
        "wasDerivedFrom(ex:x; ex:e, ex:ag) wasAttributedTo(ex:x; ex:e, ex:ag2)",
    );
}

#[test]
fn inference_19_specializations_order_past_an_entity_without_events() {
    let rest = "wasGeneratedBy(ex:e1, ex:a, -) wasGeneratedBy(ex:e3, ex:b, -)
                wasDerivedFrom(ex:e1, ex:e3)";
    let failures = invalid(
        &[42],
        &format!("{rest} specializationOf(ex:e3, ex:e2) specializationOf(ex:e2, ex:e1)"),
    );
    let Cause::OrderCycle { cycle } = &failures[0].cause else {
        panic!("{failures:?}");
    };
    assert_eq!(cycle.len(), 2);
    assert_eq!(cycle[1].rule, Rule::Constraint(45));
    assert_eq!(
        cycle[1].statements,
        [4, 3],
        "from the general to the specific"
    );
    valid(&format!(
        "{rest} specializationOf(ex:e3, ex:e2) alternateOf(ex:e2, ex:e1)"
    ));
}

#[test]
fn inference_21_a_specialization_inherits_the_entity_statement() {
    let rest = "specializationOf(ex:b, ex:a) specializationOf(ex:c, ex:a)
                wasDerivedFrom(ex:b, ex:c) wasDerivedFrom(ex:c, ex:b)";
    valid(rest);
    let failures = invalid(&[42], &format!("entity(ex:a) {rest}"));
    uses(&failures, Rule::Inference(21));
    assert_eq!(failures[0].statements, [0, 1, 2, 3, 4]);
    // An inherited statement is a statement for Constraint 54.
    let failures = invalid(
        &[54],
        "entity(ex:a) specializationOf(ex:u, ex:a) used(ex:u; ex:act, ex:e, -)",
    );
    uses(&failures, Rule::Inference(21));
    assert_eq!(failures[0].statements, [0, 1, 2]);
    // It goes down and not up.
    valid("entity(ex:u2) specializationOf(ex:u2, ex:u) used(ex:u; ex:act, ex:e, -)");
}

#[test]
fn constraint_22_objects_have_one_description() {
    valid(
        "activity(ex:a, 2011-11-16T16:00:00, -, [ex:a=1])
         activity(ex:a, -, 2011-11-16T18:00:00, [ex:b=2])
         entity(ex:e, [ex:a=1]) entity(ex:e, [ex:a=2]) agent(ex:e) agent(ex:e, [ex:b=2])",
    );
    invalid(
        &[22],
        "activity(ex:a, 2011-11-16T16:00:00, -) activity(ex:a, 2011-11-16T17:00:00, -)",
    );
    invalid(
        &[22],
        "activity(ex:a, -, 2011-11-16T16:00:00) activity(ex:a, -, 2011-11-16T17:00:00)",
    );
}

#[test]
#[allow(clippy::too_many_lines)]
fn constraint_23_relations_have_one_description() {
    for (one, others) in [
        (
            "wasGeneratedBy(ex:x; ex:p, ex:q, 2011-11-16T16:00:00)",
            vec![
                "wasGeneratedBy(ex:x; ex:z, ex:q, -)",
                "wasGeneratedBy(ex:x; ex:p, ex:z, -)",
                "wasGeneratedBy(ex:x; ex:p, ex:q, 2012-11-16T16:00:00)",
            ],
        ),
        (
            "used(ex:x; ex:p, ex:q, 2011-11-16T16:00:00)",
            vec![
                "used(ex:x; ex:z, ex:q, -)",
                "used(ex:x; ex:p, ex:z, -)",
                "used(ex:x; ex:p, ex:q, 2012-11-16T16:00:00)",
            ],
        ),
        (
            "wasInformedBy(ex:x; ex:p, ex:q)",
            vec![
                "wasInformedBy(ex:x; ex:z, ex:q)",
                "wasInformedBy(ex:x; ex:p, ex:z)",
            ],
        ),
        (
            "wasStartedBy(ex:x; ex:p, ex:q, ex:r, 2011-11-16T16:00:00)",
            vec![
                "wasStartedBy(ex:x; ex:z, -, -, -)",
                "wasStartedBy(ex:x; ex:p, ex:z, -, -)",
                "wasStartedBy(ex:x; ex:p, -, ex:z, -)",
                "wasStartedBy(ex:x; ex:p, -, -, 2012-11-16T16:00:00)",
            ],
        ),
        (
            "wasEndedBy(ex:x; ex:p, ex:q, ex:r, 2011-11-16T16:00:00)",
            vec![
                "wasEndedBy(ex:x; ex:z, -, -, -)",
                "wasEndedBy(ex:x; ex:p, ex:z, -, -)",
                "wasEndedBy(ex:x; ex:p, -, ex:z, -)",
                "wasEndedBy(ex:x; ex:p, -, -, 2012-11-16T16:00:00)",
            ],
        ),
        (
            "wasInvalidatedBy(ex:x; ex:p, ex:q, 2011-11-16T16:00:00)",
            vec![
                "wasInvalidatedBy(ex:x; ex:z, -, -)",
                "wasInvalidatedBy(ex:x; ex:p, ex:z, -)",
                "wasInvalidatedBy(ex:x; ex:p, -, 2012-11-16T16:00:00)",
            ],
        ),
        (
            "wasDerivedFrom(ex:x; ex:p, ex:q)",
            vec![
                "wasDerivedFrom(ex:x; ex:z, ex:q)",
                "wasDerivedFrom(ex:x; ex:p, ex:z)",
            ],
        ),
        (
            "wasAttributedTo(ex:x; ex:p, ex:q)",
            vec![
                "wasAttributedTo(ex:x; ex:z, ex:q)",
                "wasAttributedTo(ex:x; ex:p, ex:z)",
            ],
        ),
        (
            "wasAssociatedWith(ex:x; ex:p, ex:q, ex:r)",
            vec![
                "wasAssociatedWith(ex:x; ex:z, ex:q, ex:r)",
                "wasAssociatedWith(ex:x; ex:p, ex:z, ex:r)",
                "wasAssociatedWith(ex:x; ex:p, ex:q, ex:z)",
            ],
        ),
        (
            "actedOnBehalfOf(ex:x; ex:p, ex:q, ex:r)",
            vec![
                "actedOnBehalfOf(ex:x; ex:z, ex:q, -)",
                "actedOnBehalfOf(ex:x; ex:p, ex:z, -)",
                "actedOnBehalfOf(ex:x; ex:p, ex:q, ex:z)",
            ],
        ),
        (
            "wasInfluencedBy(ex:x; ex:p, ex:q)",
            vec![
                "wasInfluencedBy(ex:x; ex:z, ex:q)",
                "wasInfluencedBy(ex:x; ex:p, ex:z)",
            ],
        ),
    ] {
        valid(&format!("{one} {one}"));
        for other in others {
            for body in [format!("{one} {other}"), format!("{other} {one}")] {
                let failures = invalid(&[23], &body);
                assert_eq!(failures.len(), 1, "{body}");
                assert_eq!(failures[0].statements, [0, 1], "{body}");
            }
        }
    }
    // The derivation's own generation and usage.
    let derivation = "wasDerivedFrom(ex:x; ex:e2, ex:e1, ex:a, ex:g, ex:u)";
    invalid(
        &[23, 24],
        &format!("{derivation} wasDerivedFrom(ex:x; ex:e2, ex:e1, ex:a, ex:g2, -)"),
    );
    invalid(
        &[23],
        &format!("{derivation} wasDerivedFrom(ex:x; ex:e2, ex:e1, ex:a, -, ex:u2)"),
    );
}

#[test]
fn constraints_24_to_27_name_an_event_once() {
    for (rule, statement, pair, other) in [
        (24, "wasGeneratedBy", "ex:e, ex:a", "ex:e, ex:b"),
        (25, "wasInvalidatedBy", "ex:e, ex:a", "ex:e, ex:b"),
        (26, "wasStartedBy", "ex:a, ex:t, ex:b", "ex:a, ex:t, ex:c"),
        (27, "wasEndedBy", "ex:a, ex:t, ex:b", "ex:a, ex:t, ex:c"),
    ] {
        let named = |id: &str, pair: &str| format!("{statement}(ex:{id}; {pair}, -) ");
        invalid(&[rule], &(named("x", pair) + &named("y", pair)));
        valid(&(named("x", pair) + &named("y", other)));
        // One without a name is the one with a name, so their times agree.
        let timed = |id: &str, time: &str| format!("{statement}({id}{pair}, {time}) ");
        let (early, late) = ("2011-11-16T16:00:00", "2012-11-16T16:00:00");
        valid(&(timed("ex:x; ", early) + &timed("", early)));
        let failures = invalid(&[23], &(timed("ex:x; ", early) + &timed("", late)));
        uses(&failures, Rule::Constraint(rule));
        // The two are the same event only when both arguments are known.
        valid(&(named("x", &pair.replace("ex:a", "ex:q")) + &named("y", pair)));
    }
    // The example of the section.
    valid(
        "wasGeneratedBy(ex:id1; ex:e, ex:a, -, [prov:location=\"Paris\"])
         wasGeneratedBy(-; ex:e, ex:a, -, [ex:color=\"Red\"])",
    );
    // Two unknown activities can differ.
    valid("wasGeneratedBy(ex:x; ex:e, -, -) wasGeneratedBy(ex:y; ex:e, -, -)");
    // The trigger is not part of the key of a start, so it has to agree.
    invalid(
        &[23],
        "wasStartedBy(ex:a, ex:t, ex:b, -) wasStartedBy(ex:a, ex:t2, ex:b, -)",
    );
    // No constraint says this of usages.
    valid("used(ex:x; ex:a, ex:e, -) used(ex:y; ex:a, ex:e, -)");
}

#[test]
fn constraints_28_and_29_an_activity_starts_and_ends_at_its_times() {
    let (early, late) = ("2011-11-16T16:00:00", "2012-11-16T16:00:00");
    for (rule, times, statement) in [
        (28, format!("{early}, -"), "wasStartedBy"),
        (29, format!("-, {early}"), "wasEndedBy"),
    ] {
        let activity = format!("activity(ex:a, {times})");
        valid(&format!("{activity} {statement}(ex:a, -, -, {early})"));
        invalid(
            &[rule],
            &format!("{activity} {statement}(ex:a, -, -, {late})"),
        );
        invalid(
            &[rule],
            &format!("{statement}(ex:a, -, -, {late}) {activity}"),
        );
        // Two starts are simultaneous, but only the times of an activity
        // statement tie theirs together.
        let two = format!("{statement}(ex:a, -, -, {early}) {statement}(ex:a, -, -, {late})");
        valid(&two);
        let failures = invalid(&[rule], &format!("activity(ex:a) {two}"));
        assert_eq!(failures[0].statements, [0, 1, 2]);
    }
}

#[test]
fn times_are_values() {
    let two = |a: &str, b: &str| {
        format!("wasGeneratedBy(ex:g; ex:e, -, {a}) wasGeneratedBy(ex:g; ex:e, -, {b})")
    };
    valid(&two("2011-11-16T16:00:00Z", "2011-11-16T17:00:00+01:00"));
    valid(&two("2011-11-16T16:00:00Z", "2011-11-16T16:00:00.000Z"));
    invalid(&[23], &two("2011-11-16T16:00:00Z", "2011-11-16T16:00:00"));
}

#[test]
fn constraints_30_to_35_order_the_events_of_an_activity() {
    let bounds = "wasStartedBy(ex:a, -, -, -) wasEndedBy(ex:a, -, -, -)";
    ordered(30, bounds, &[(Start, "a", Ends, "a")]);
    ordered(
        33,
        &format!("{bounds} used(ex:u; ex:a, ex:e, -)"),
        &[(Start, "a", Usage, "u"), (Usage, "u", Ends, "a")],
    );
    ordered(
        34,
        &format!("{bounds} wasGeneratedBy(ex:e, ex:a, -)"),
        &[(Start, "a", Generation, "e"), (Generation, "e", Ends, "a")],
    );
    // An invalidation by an activity is not ordered within it. Constraints 43
    // and 44 order the triggers that are left out, which Inferences 9 and 10
    // have the starter and the ender generate.
    let invalidated = format!("{bounds} wasInvalidatedBy(ex:e, ex:a, -)");
    for rule in 30..=49 {
        match rule {
            30 => ordered(rule, &invalidated, &[(Start, "a", Ends, "a")]),
            43 => ordered(rule, &invalidated, &[(Generation, "-", Start, "a")]),
            44 => ordered(rule, &invalidated, &[(Generation, "-", Ends, "a")]),
            _ => ordered(rule, &invalidated, &[]),
        }
    }
    ordered(
        35,
        "wasStartedBy(ex:a1, -, -, -) wasEndedBy(ex:a2, -, -, -) wasInformedBy(ex:a2, ex:a1)",
        &[(Start, "a1", Ends, "a2")],
    );
    ordered(35, "wasInformedBy(ex:a2, ex:a1)", &[]);
}

#[test]
fn constraint_31_starts_of_an_activity_are_one_moment() {
    // Triggered by e2 in one start, a generates e1 after the other.
    let failures = invalid(
        &[42],
        "wasStartedBy(ex:s1; ex:a, ex:e2, ex:x, -) wasStartedBy(ex:s2; ex:a, -, ex:y, -)
         wasGeneratedBy(ex:e1, ex:a, -) wasDerivedFrom(ex:e2, ex:e1)",
    );
    assert_eq!(failures[0].statements, [0, 2, 3]);
}

#[test]
fn constraints_36_to_40_order_the_events_of_an_entity() {
    let life = "wasGeneratedBy(ex:e, -, -) wasInvalidatedBy(ex:e, -, -)";
    ordered(36, life, &[(Generation, "e", Invalidation, "e")]);
    let used = format!("{life} used(ex:u; ex:a, ex:e, -)");
    ordered(37, &used, &[(Generation, "e", Usage, "u")]);
    ordered(38, &used, &[(Usage, "u", Invalidation, "e")]);
    ordered(37, "used(ex:u; ex:a, ex:e, -)", &[]);
}

#[test]
fn constraint_39_generations_of_an_entity_are_one_moment() {
    let failures = invalid(
        &[42],
        "entity(ex:ag) wasGeneratedBy(ex:g1; ex:ag, ex:x, -)
         wasStartedBy(ex:x, ex:e, -, -) wasGeneratedBy(ex:g2; ex:ag, ex:y, -)
         wasStartedBy(ex:y, -, -, -) wasDerivedFrom(ex:e, ex:ag)",
    );
    assert_eq!(failures[0].statements, [1, 2, 5]);
    // The derivation gives one generation and the attribution another.
    let failures = invalid(
        &[42],
        "wasDerivedFrom(ex:ag, ex:e, ex:a, -, -) wasStartedBy(ex:b, ex:ag, -, -)
         wasGeneratedBy(ex:g; ex:e, ex:b, -)",
    );
    uses(&failures, Rule::Constraint(43));
}

#[test]
fn constraints_41_and_42_a_derived_entity_comes_later() {
    ordered(
        41,
        "wasDerivedFrom(ex:e2, ex:e1, ex:a, ex:g, ex:u)",
        &[(Usage, "u", Generation, "e2")],
    );
    ordered(41, "entity(ex:e2) wasDerivedFrom(ex:e2, ex:e1)", &[]);
    let declared = "entity(ex:e1) entity(ex:e2) entity(ex:e3)";
    valid(&format!(
        "{declared} wasDerivedFrom(ex:e2, ex:e1) wasDerivedFrom(ex:e3, ex:e2)"
    ));
    let failures = invalid(
        &[42],
        &format!(
            "{declared} wasDerivedFrom(ex:e2, ex:e1) wasDerivedFrom(ex:e3, ex:e2)
             wasDerivedFrom(ex:e1, ex:e3)"
        ),
    );
    let Cause::OrderCycle { cycle } = &failures[0].cause else {
        panic!("{failures:?}");
    };
    assert_eq!(cycle.len(), 3);
    assert!(
        cycle
            .iter()
            .all(|p| p.strict && p.rule == Rule::Constraint(42))
    );
    for (i, step) in cycle.iter().enumerate() {
        assert_eq!(step.to, cycle[(i + 1) % 3].from);
        assert_eq!(step.from.kind, EventKind::Generation);
    }
    // It holds with an activity as well (42 says that _a MAY be `-`).
    invalid(
        &[42],
        "wasDerivedFrom(ex:e2, ex:e1, ex:a, -, -) wasDerivedFrom(ex:e1, ex:e2, ex:b, -, -)",
    );
}

#[test]
fn constraints_43_and_44_a_trigger_exists() {
    let life = "wasGeneratedBy(ex:e, -, -) wasInvalidatedBy(ex:e, -, -)";
    for (rule, statement, role) in [(43, "wasStartedBy", Start), (44, "wasEndedBy", Ends)] {
        ordered(
            rule,
            &format!("{life} {statement}(ex:a, ex:e, -, -)"),
            &[(Generation, "e", role, "a"), (role, "a", Invalidation, "e")],
        );
    }
    let body = |trigger: &str| {
        format!(
            "wasStartedBy(ex:a, {trigger}, -, -) wasGeneratedBy(ex:e1, ex:a, -)
             wasDerivedFrom(ex:e2, ex:e1)"
        )
    };
    uses(&invalid(&[42], &body("ex:e2")), Rule::Constraint(43));
    valid(&body("ex:e0"));
}

#[test]
fn constraints_45_and_46_a_specialization_lives_within_the_general_entity() {
    let both = "entity(ex:s) entity(ex:g) specializationOf(ex:s, ex:g)";
    ordered(45, both, &[(Generation, "g", Generation, "s")]);
    ordered(46, both, &[(Invalidation, "s", Invalidation, "g")]);
    uses(
        &invalid(&[42], &format!("{both} wasDerivedFrom(ex:g, ex:s)")),
        Rule::Constraint(45),
    );
    // Not strictly: both can be generated at once.
    valid(&format!("{both} wasDerivedFrom(ex:s, ex:g)"));
}

#[test]
fn constraint_47_an_associated_agent_overlaps_the_activity() {
    let association = "wasAssociatedWith(ex:a, ex:ag, -)";
    ordered(
        47,
        &format!("activity(ex:a) entity(ex:ag) {association}"),
        &[
            (Start, "a", Invalidation, "ag"),
            (Generation, "ag", Ends, "a"),
        ],
    );
    ordered(
        47,
        &format!("activity(ex:a) activity(ex:ag) {association}"),
        &[(Start, "a", Ends, "ag"), (Start, "ag", Ends, "a")],
    );
    ordered(47, association, &[]);
}

#[test]
fn constraint_48_an_agent_exists_before_what_is_attributed_to_it() {
    let attribution = "wasAttributedTo(ex:e, ex:ag)";
    ordered(
        48,
        &format!("entity(ex:ag) {attribution}"),
        &[(Generation, "ag", Generation, "e")],
    );
    ordered(
        48,
        &format!("activity(ex:ag) {attribution}"),
        &[(Start, "ag", Generation, "e")],
    );
    // An end of the agent orders nothing.
    ordered(
        48,
        &format!("wasEndedBy(ex:ag, -, -, -) {attribution}"),
        &[],
    );
}

#[test]
fn constraint_49_a_responsible_agent_precedes_the_end_of_its_delegate() {
    let delegation = "actedOnBehalfOf(ex:ag2, ex:ag1)";
    ordered(
        49,
        &format!("entity(ex:ag1) entity(ex:ag2) {delegation}"),
        &[(Generation, "ag1", Invalidation, "ag2")],
    );
    ordered(
        49,
        &format!("activity(ex:ag1) activity(ex:ag2) {delegation}"),
        &[(Start, "ag1", Ends, "ag2")],
    );
    ordered(
        49,
        &format!("entity(ex:ag1) activity(ex:ag2) {delegation}"),
        &[],
    );
}

#[test]
fn constraints_50_and_55_an_entity_is_not_an_activity() {
    // Each place that a relation types, as Constraint 50 lists them.
    let entities = [
        "entity(ex:x)",
        "used(ex:p, ex:x, -)",
        "wasGeneratedBy(ex:x, ex:p, -)",
        "wasInvalidatedBy(ex:x, ex:p, -)",
        "wasStartedBy(ex:p, ex:x, ex:q, -)",
        "wasEndedBy(ex:p, ex:x, ex:q, -)",
        "wasDerivedFrom(ex:x, ex:p)",
        "wasDerivedFrom(ex:p, ex:x)",
        "wasDerivedFrom(ex:x, ex:p, ex:q, -, -)",
        "wasAttributedTo(ex:x, ex:p)",
        "wasAssociatedWith(ex:p, ex:q, ex:x)",
        "alternateOf(ex:x, ex:p)",
        "specializationOf(ex:x, ex:p)",
        "specializationOf(ex:p, ex:x)",
        "hadMember(ex:x, ex:p)",
        "hadMember(ex:p, ex:x)",
    ];
    let activities = [
        "activity(ex:x)",
        "used(ex:x, ex:r, -)",
        "wasGeneratedBy(ex:r, ex:x, -)",
        "wasInvalidatedBy(ex:r, ex:x, -)",
        "wasInformedBy(ex:x, ex:s)",
        "wasInformedBy(ex:s, ex:x)",
        "wasStartedBy(ex:x, ex:r, ex:s, -)",
        "wasStartedBy(ex:s, ex:r, ex:x, -)",
        "wasEndedBy(ex:x, ex:r, ex:s, -)",
        "wasEndedBy(ex:s, ex:r, ex:x, -)",
        "wasDerivedFrom(ex:r, ex:t, ex:x, -, -)",
        "wasAssociatedWith(ex:x, ex:s, ex:r)",
        "actedOnBehalfOf(ex:s, ex:t, ex:x)",
    ];
    for entity in entities {
        for activity in activities {
            let failures = invalid(&[55], &format!("{entity} {activity}"));
            assert_eq!(failures[0].statements, [0, 1], "{entity} {activity}");
            uses(&failures, Rule::Constraint(50));
        }
    }
    // Agents can be either, and an influence types nothing.
    for free in [
        "agent(ex:x)",
        "wasInfluencedBy(ex:x, ex:p)",
        "wasAttributedTo(ex:e, ex:x)",
    ] {
        valid(&format!("{free} entity(ex:x)"));
        valid(&format!("{free} activity(ex:x)"));
    }
}

#[test]
fn constraint_51_a_derivation_names_no_event_without_its_activity() {
    for events in ["ex:g, -", "-, ex:u", "ex:g, ex:u"] {
        let failures = invalid(&[51], &format!("wasDerivedFrom(ex:e2, ex:e1, -, {events})"));
        assert_eq!(failures[0].cause, Cause::DerivationWithoutActivity);
        valid(&format!("wasDerivedFrom(ex:e2, ex:e1, ex:a, {events})"));
    }
    valid("wasDerivedFrom(ex:e2, ex:e1, -, -, -)");
}

#[test]
fn constraint_52_nothing_specializes_itself() {
    invalid(&[52], "specializationOf(ex:e, ex:e)");
    let failures = invalid(
        &[52],
        "specializationOf(ex:e1, ex:e2) specializationOf(ex:e2, ex:e3)
         specializationOf(ex:e3, ex:e1) specializationOf(ex:e4, ex:e1)",
    );
    assert_eq!(failures[0].statements, [0, 1, 2]);
    valid(
        "specializationOf(ex:e1, ex:e2) specializationOf(ex:e2, ex:e3) specializationOf(ex:e1, ex:e3)",
    );
    valid("alternateOf(ex:e, ex:e)");
}

#[test]
fn constraint_53_nine_relations_do_not_share_an_identifier() {
    let nine = [
        "used(ex:x; ex:a1, ex:e1, -)",
        "wasGeneratedBy(ex:x; ex:e1, ex:a1, -)",
        "wasInvalidatedBy(ex:x; ex:e1, ex:a1, -)",
        "wasStartedBy(ex:x; ex:a1, ex:e1, ex:a2, -)",
        "wasEndedBy(ex:x; ex:a1, ex:e1, ex:a2, -)",
        "wasInformedBy(ex:x; ex:a1, ex:a2)",
        "wasAttributedTo(ex:x; ex:e1, ex:ag1)",
        "wasAssociatedWith(ex:x; ex:a1, ex:ag1, -)",
        "actedOnBehalfOf(ex:x; ex:ag1, ex:ag2, ex:a1)",
    ];
    for (i, one) in nine.iter().enumerate() {
        for other in &nine[i + 1..] {
            let failures = invalid(&[53], &format!("{one} {other}"));
            assert_eq!(failures[0].statements, [0, 1]);
            valid(&format!("{one} {}", other.replace("ex:x;", "ex:y;")));
        }
    }
    // The example after the constraint.
    valid("wasInfluencedBy(ex:id; ex:e2, ex:e1) wasDerivedFrom(ex:id; ex:e2, ex:e1)");
}

#[test]
fn constraint_54_an_object_is_not_a_relation() {
    let relations = [
        "used(ex:x; ex:a1, ex:e1, -)",
        "wasGeneratedBy(ex:x; ex:e1, ex:a1, -)",
        "wasInvalidatedBy(ex:x; ex:e1, ex:a1, -)",
        "wasInfluencedBy(ex:x; ex:e1, ex:a1)",
        "wasStartedBy(ex:x; ex:a1, ex:e1, ex:a2, -)",
        "wasEndedBy(ex:x; ex:a1, ex:e1, ex:a2, -)",
        "wasInformedBy(ex:x; ex:a1, ex:a2)",
        "wasDerivedFrom(ex:x; ex:e2, ex:e1)",
        "wasAttributedTo(ex:x; ex:e1, ex:ag1)",
        "wasAssociatedWith(ex:x; ex:a1, ex:ag1, -)",
        "actedOnBehalfOf(ex:x; ex:ag1, ex:ag2, ex:a1)",
    ];
    for relation in relations {
        for object in ["entity(ex:x)", "activity(ex:x)", "agent(ex:x)"] {
            let failures = invalid(&[54], &format!("{relation} {object}"));
            assert_eq!(failures[0].statements, [0, 1]);
        }
        // Being used as an entity is not an `entity` statement.
        valid(&format!("{relation} alternateOf(ex:x, ex:e3)"));
    }
}

#[test]
fn constraint_56_an_empty_collection_has_no_member() {
    let empty = "entity(ex:c, [prov:type='prov:EmptyCollection'])";
    invalid(&[56], &format!("{empty} hadMember(ex:c, ex:e)"));
    invalid(
        &[56],
        "hadMember(ex:c, ex:e) entity(ex:c) entity(ex:c, [ex:k=1, prov:type='prov:EmptyCollection'])",
    );
    valid(&format!("{empty} hadMember(ex:d, ex:c)"));
    valid("entity(ex:c, [prov:type='prov:Collection']) hadMember(ex:c, ex:e)");
    // The string is another literal than the name, and only entity statements
    // give the type.
    valid("entity(ex:c, [prov:type=\"prov:EmptyCollection\"]) hadMember(ex:c, ex:e)");
    valid("agent(ex:c, [prov:type='prov:EmptyCollection']) hadMember(ex:c, ex:e)");
    valid("entity(ex:c, [ex:type='prov:EmptyCollection']) hadMember(ex:c, ex:e)");
    // The type is an attribute, so specializations have it (Inference 21).
    let failures = invalid(
        &[56],
        &format!("{empty} specializationOf(ex:d, ex:c) entity(ex:d) hadMember(ex:d, ex:e)"),
    );
    uses(&failures, Rule::Inference(21));
    assert_eq!(failures[0].statements, [0, 1, 3]);
    valid(&format!(
        "{empty} specializationOf(ex:c, ex:d) hadMember(ex:d, ex:e)"
    ));
}

#[test]
fn section_7_2_instances_are_apart_and_bundles_have_their_own_names() {
    let use_of = |id: &str, entity: &str| {
        format!("bundle ex:{id} used(ex:u; ex:a, ex:{entity}, -) endBundle ")
    };
    // One identifier in three instances is three things.
    valid(&(String::from("entity(ex:a) ") + &use_of("b1", "e1") + &use_of("b2", "e2")));
    let document = read(
        "entity(ex:e) bundle ex:b1 entity(ex:e) endBundle
         bundle ex:b2 entity(ex:x) entity(ex:e) wasDerivedFrom(ex:e, ex:e) endBundle",
    );
    let failures = unlimited().validate(&document).failures;
    assert_eq!(failures.len(), 1);
    assert_eq!(failures[0].instance, Instance::Bundle(1));
    assert_eq!(failures[0].statements, [1, 2]);

    // The readers refuse a repeated bundle, so it is built by hand.
    let mut document = read(&(use_of("b1", "e1") + &use_of("b2", "e2") + &use_of("b3", "e3")));
    document.bundles[2].id = document.bundles[0].id.clone();
    let report = unlimited().validate(&document);
    let [failure] = report.failures.as_slice() else {
        panic!("{report:?}");
    };
    assert_eq!(failure.rule, Rule::DistinctBundles);
    let Cause::RepeatedBundle { bundles, .. } = &failure.cause else {
        panic!("{failure:?}");
    };
    assert_eq!(bundles, &[0, 2]);
}

#[test]
fn prov_links_a_mention_is_a_specialization_and_the_only_one() {
    let twice = "mentionOf(ex:e, ex:e1, ex:b1) mentionOf(ex:e, ex:e2, ex:b1)";
    let failures = unlimited().validate(&read(twice)).failures;
    assert_eq!(failures.len(), 1);
    assert_eq!(failures[0].rule, Rule::UniqueMention);
    valid("mentionOf(ex:e, ex:e1, ex:b1) mentionOf(ex:e, ex:e1, ex:b1)");
    let itself = "mentionOf(ex:e, ex:e, ex:b1)";
    uses(&invalid(&[52], itself), Rule::MentionSpecialization);
    // PROV-CONSTRAINTS has no rule about mentions.
    for body in [twice, itself, "activity(ex:b) mentionOf(ex:b, ex:e, ex:c)"] {
        let report = Validator::new().links(false).validate(&read(body));
        assert!(report.is_valid(), "{body}");
    }
}

#[test]
fn a_mention_without_a_bundle_breaks_a_rule_of_prov_links() {
    let mut document = read("mentionOf(ex:e, ex:e1, ex:b1)");
    let crate::Record::Mention(mention) = &mut document.records[0] else {
        panic!("{document:?}");
    };
    mention.bundle = None;
    let failures = unlimited().validate(&document).failures;
    assert_eq!(failures.len(), 1);
    assert_eq!(failures[0].rule, Rule::MentionArguments);
    assert!(failures[0].rule.is_link());
    assert!(matches!(failures[0].cause, Cause::MissingArgument { .. }));
    assert!(Validator::new().links(false).validate(&document).is_valid());
}

#[test]
fn names_are_one_when_their_iris_are() {
    let long = "x".repeat(200);
    for tail in ["ab", long.as_str()] {
        let mut document =
            read("wasGeneratedBy(ex:g; ex:e1, -, -) wasGeneratedBy(ex:g; ex:e2, -, -)");
        let split = |at: usize| {
            let namespace = format!("http://example.org/{}", &tail[..at]);
            crate::QName::new(&namespace, &tail[at..]).unwrap()
        };
        let mut names = [split(0), split(1)].into_iter();
        for record in &mut document.records {
            let crate::Record::Generation(generation) = record else {
                panic!("{record:?}");
            };
            generation.id = names.next();
        }
        let failures = unlimited().validate(&document).failures;
        assert_eq!(failures.len(), 1, "{tail}");
        assert_eq!(failures[0].rule, Rule::Constraint(23));
        // And another name of the same length is another name.
        if let crate::Record::Generation(generation) = &mut document.records[1] {
            generation.id = Some(
                crate::QName::new(
                    "http://example.org/",
                    &tail.replace('b', "c").replacen('x', "y", 1),
                )
                .unwrap(),
            );
        }
        assert!(unlimited().validate(&document).is_valid(), "{tail}");
    }
}

#[test]
fn all_independent_failures_are_reported_up_to_the_limit() {
    let one = "entity(ex:eN) wasDerivedFrom(ex:eN, ex:eN) activity(ex:xN) entity(ex:xN) ";
    let body = repeated(30, |i| one.replace('N', &i.to_string()));
    let document = read(&body);
    let report = unlimited().validate(&document);
    assert_eq!(report.failures.len(), 60);
    assert!(!report.truncated);
    for limit in [1, 7, 30, 59] {
        let report = Validator::new().max_failures(limit).validate(&document);
        assert_eq!(report.failures.len(), limit);
        assert!(report.truncated);
    }
    let report = Validator::new().max_failures(60).validate(&document);
    assert_eq!((report.failures.len(), report.truncated), (60, false));
    // Two cycles through one entity that share no derivation are both found.
    let failures = invalid(
        &[42],
        "entity(ex:a) entity(ex:b) entity(ex:c)
         wasDerivedFrom(ex:a, ex:b) wasDerivedFrom(ex:b, ex:a)
         wasDerivedFrom(ex:a, ex:c) wasDerivedFrom(ex:c, ex:a)",
    );
    let named: Vec<_> = failures.iter().map(|f| f.statements.clone()).collect();
    assert_eq!(named, [[0, 1, 3, 4], [0, 2, 5, 6]]);
}

#[test]
fn a_cycle_that_closes_only_by_a_merge_names_the_merged_statements() {
    // The unnamed starter in the second start of s is a1.
    let failures = invalid(
        &[42],
        "wasStartedBy(ex:s; ex:a2, ex:e0, ex:a1, -) wasStartedBy(ex:s; ex:a2, -, -, -)
         used(ex:u; ex:a9, -, -) used(ex:u; ex:a9, ex:e2, -)
         wasGeneratedBy(ex:g; ex:e1, -, -) wasGeneratedBy(ex:g; ex:e1, ex:a2, -)
         wasStartedBy(ex:a1, ex:e2, -, -) wasDerivedFrom(ex:e2, ex:e1)",
    );
    assert_eq!(failures[0].statements, [0, 5, 6, 7]);
    // Here the trigger of the only start by a1 is known from the other.
    let failures = invalid(
        &[42],
        "wasStartedBy(ex:s; ex:a, -, -, -) wasStartedBy(ex:s; ex:a, ex:e2, -, -)
         wasInfluencedBy(ex:g; ex:e1, ex:a) wasGeneratedBy(ex:g; ex:e1, -, -)
         wasDerivedFrom(ex:e2, ex:e1)",
    );
    assert_eq!(failures[0].statements, [1, 2, 3, 4]);
    let same = |f: &Fact| matches!(f, Fact::Same(..));
    assert!(failures[0].steps.iter().any(|s| same(&s.fact)));
    uses(&failures, Rule::Inference(15));
}

#[test]
fn the_text_names_rules_statements_and_prefixes() {
    let document = read(
        "entity(ex:e2) entity(ex:e1) wasDerivedFrom(ex:e2, ex:e1)
         wasDerivedFrom(ex:e1, ex:e2, [prov:type='prov:Revision'])
         used(ex:e1; ex:a, <http://other.org/x>x, -)"
            .replace("<http://other.org/x>x", "ex:x")
            .as_str(),
    );
    let report = unlimited().validate(&document);
    let text = report.display(&document).to_string();
    assert_eq!(
        text,
        "invalid: 2 problems

1. ex:e1 is the identifier of both an entity and a used statement. These need different identifiers.
   Rule: Constraint 54, impossible-object-property-overlap <https://www.w3.org/TR/2013/REC-prov-constraints-20130430/#impossible-object-property-overlap>
   Statements:
       2  entity(ex:e1)
       5  used(ex:e1; ex:a, ex:x, -)

2. These events cannot be put in order. Each has to come before the next, and the last before the first.
   Rule: Constraint 42, derivation-generation-generation-ordering <https://www.w3.org/TR/2013/REC-prov-constraints-20130430/#derivation-generation-generation-ordering>
   Why:
   - the generation of ex:e1 is strictly before the generation of ex:e2 (Constraint 42, statement 3)
   - the generation of ex:e2 is strictly before the generation of ex:e1 (Constraint 42, statement 4)
   - this implies the generation of ex:e1 (Inference 7, statement 2)
   - this implies the generation of ex:e2 (Inference 7, statement 1)
   Statements:
       1  entity(ex:e2)
       2  entity(ex:e1)
       3  wasDerivedFrom(ex:e2, ex:e1, -, -, -)
       4  wasDerivedFrom(ex:e1, ex:e2, -, -, -, [...])"
    );
    assert_eq!(
        validated("entity(ex:e)").display(&document).to_string(),
        "valid"
    );
}

#[test]
fn long_explanations_are_shortened() {
    let ring = repeated(60, |i| {
        let next = (i + 1) % 60;
        format!("entity(ex:e{i}) wasDerivedFrom(ex:e{next}, ex:e{i}) ")
    });
    let document = read(&ring);
    let report = unlimited().validate(&document);
    assert_eq!(report.failures[0].statements.len(), 120);
    let text = report.display(&document).to_string();
    assert!(text.contains("... 108 more ..."), "{text}");
    assert!(text.lines().count() < 40);
}

#[test]
fn a_kind_without_an_identifier_never_shares_one() {
    // PROV-JSON can give these an identifier, which means nothing.
    let mut document = read("entity(ex:x) alternateOf(ex:e1, ex:e2) hadMember(ex:c, ex:e1)");
    for record in &mut document.records[1..] {
        match record {
            crate::Record::Alternate(r) => r.id = Some(crate::test_util::ex("x")),
            crate::Record::Membership(r) => r.id = Some(crate::test_util::ex("x")),
            other => panic!("{:?}", other.kind()),
        }
    }
    assert!(unlimited().validate(&document).is_valid());
    assert!(Kind::Alternate.is_bare());
}

#[cfg(feature = "json")]
#[test]
fn the_json_holds_every_failure() {
    let document = read(
        "entity(ex:e) wasDerivedFrom(ex:e, ex:e)
         bundle ex:b activity(ex:\\\"q) entity(ex:\\\"q) endBundle"
            .replace("\\\"q", "q")
            .as_str(),
    );
    let report = unlimited().validate(&document);
    let json: serde_json::Value = serde_json::from_str(&report.to_json(&document)).unwrap();
    assert_eq!(json["valid"], false);
    assert_eq!(json["truncated"], false);
    let first = &json["failures"][0];
    assert_eq!(first["instance"], serde_json::Value::Null);
    assert_eq!(first["cause"], "order-cycle");
    assert_eq!(first["rule"]["number"], 42);
    assert_eq!(
        first["rule"]["name"],
        "derivation-generation-generation-ordering"
    );
    assert_eq!(first["chain"][0]["strict"], true);
    assert_eq!(first["chain"][0]["statements"], serde_json::json!([1]));
    assert_eq!(first["chain"][1]["strict"], serde_json::Value::Null);
    let statement = serde_json::json!({"index": 0, "text": "entity(ex:e)"});
    assert_eq!(first["statements"][0], statement);
    let second = &json["failures"][1];
    assert_eq!(second["cause"], "entity-and-activity");
    let bundle = serde_json::json!({"bundle": 0, "id": "http://example.org/b"});
    assert_eq!(second["instance"], bundle);
    let valid: serde_json::Value =
        serde_json::from_str(&validated("entity(ex:e)").to_json(&document)).unwrap();
    assert_eq!(
        valid,
        serde_json::json!({"valid": true, "truncated": false, "failures": []})
    );
}
