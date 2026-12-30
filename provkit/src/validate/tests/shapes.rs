//! Large documents of different shapes, for time and for the stack.

use super::random::Random;
use crate::test_util::{ex, prov};
use crate::well_known::PROV_TYPE;
use crate::{
    Attributes, Bundle, Document, Formal, FormalAttr as F, Kind, Namespaces, QName, Record,
};

/// The name with number `i`, as an argument of [`record`].
#[allow(clippy::unnecessary_wraps)]
fn n(prefix: &str, i: usize) -> Option<QName> {
    Some(ex(&format!("{prefix}{i}")))
}

/// A record from its names in the order of the kind's arguments. `None`
/// leaves one out.
fn record(kind: Kind, id: Option<QName>, names: Vec<Option<QName>>) -> Record {
    let given = kind.formals().iter().zip(names);
    let formals = given
        .filter_map(|(&attr, name)| Some((attr, Formal::Name(name?))))
        .collect();
    Record::from_parts(kind, id, formals, Attributes::new()).unwrap()
}

fn top(records: Vec<Record>) -> Document {
    Document {
        records,
        ..Document::default()
    }
}

/// A name, whether the document is valid, and what builds it.
pub(super) type Shape = (&'static str, bool, Box<dyn Fn() -> Document>);

/// Every shape, each with about `size` statements.
#[allow(clippy::too_many_lines)]
pub(super) fn all(size: usize) -> Vec<Shape> {
    fn shape(name: &'static str, valid: bool, build: impl Fn() -> Vec<Record> + 'static) -> Shape {
        (name, valid, Box::new(move || top(build())))
    }
    let mut shapes =
        vec![
            shape("chain of derivations by activities", true, move || {
                chain(size / 5)
            }),
            shape("the same chain, closed into a ring", false, move || {
                let mut records = chain(size / 5);
                let last = n("e", size / 5 - 1);
                records.push(record(Kind::Derivation, None, vec![n("e", 0), last]));
                records
            }),
            shape("one entity used by every activity", true, move || {
                (0..size)
                    .map(|i| match i % 2 {
                        0 => record(Kind::Usage, n("u", i), vec![n("a", i), n("e", 0)]),
                        _ => record(Kind::Derivation, None, vec![n("e", i), n("e", 0)]),
                    })
                    .collect()
            }),
            shape(
                "one activity generates and uses everything",
                true,
                move || {
                    (0..size)
                        .map(|i| match i % 3 {
                            0 => record(Kind::Generation, None, vec![n("e", i), n("a", 0)]),
                            1 => record(Kind::Usage, None, vec![n("a", 0), n("e", i)]),
                            _ => record(Kind::Derivation, None, vec![n("e", i - 2), n("e", i - 1)]),
                        })
                        .collect()
                },
            ),
            shape(
                "one generation stated by every statement",
                true,
                move || {
                    (0..size)
                        .map(|_| record(Kind::Generation, n("g", 0), vec![n("e", 0), n("a", 0)]))
                        .collect()
                },
            ),
            shape(
                "one start with unknown trigger and starter",
                true,
                move || {
                    (0..size)
                        .map(|_| record(Kind::Start, n("s", 0), vec![n("a", 0)]))
                        .collect()
                },
            ),
            shape(
                "unnamed generations of one pair, one named",
                true,
                move || {
                    let named = std::iter::once(n("g", 0));
                    named
                        .chain((1..size).map(|_| None))
                        .map(|id| record(Kind::Generation, id, vec![n("e", 0), n("a", 0)]))
                        .collect()
                },
            ),
            shape("a hundred statements for each start", true, move || {
                let starts = (size / 100).max(1);
                (0..size)
                    .map(|i| {
                        let starter = (i / starts == 99).then(|| ex("a"));
                        let id = n("s", i % starts);
                        record(Kind::Start, id, vec![n("a", i % starts), None, starter])
                    })
                    .collect()
            }),
            shape(
                "every statement disagrees with the first",
                false,
                move || {
                    (0..size)
                        .map(|i| record(Kind::Generation, n("g", 0), vec![n("e", i), n("a", 0)]))
                        .collect()
                },
            ),
            shape("one name for every kind", false, move || {
                let kinds: Vec<Kind> = Kind::ALL.to_vec();
                (0..size)
                    .map(|i| {
                        let kind = kinds[i % kinds.len()];
                        let names = kind
                            .formals()
                            .iter()
                            .map(|a: &F| (!a.is_time()).then(|| ex("x")))
                            .collect();
                        record(kind, n("x", 0).filter(|_| !kind.is_bare()), names)
                    })
                    .collect()
            }),
            shape("dense agents", true, move || {
                let mut random = Random::new(1);
                (0..size)
                    .map(|i| {
                        let mut agent = || n("ag", random.below(1_000));
                        let (one, two) = (agent(), agent());
                        match i % 6 {
                            0 => record(Kind::Association, None, vec![n("a", i), one]),
                            1 => record(Kind::Delegation, None, vec![one, two, n("a", i - 1)]),
                            2 => record(Kind::Attribution, None, vec![n("e", i), one]),
                            3 => record(Kind::Agent, one, vec![]),
                            4 => record(Kind::Activity, n("a", i - 4), vec![]),
                            _ => record(Kind::Derivation, None, vec![n("e", i - 3), n("e", i + 3)]),
                        }
                    })
                    .collect()
            }),
            shape("chain of specializations", true, move || {
                let entity = std::iter::once(record(Kind::Entity, n("e", 0), vec![]));
                entity
                    .chain((1..size).map(|i| {
                        record(Kind::Specialization, None, vec![n("e", i), n("e", i - 1)])
                    }))
                    .collect()
            }),
            shape(
                "ring of specializations and a derivation",
                false,
                move || {
                    let mut records = vec![
                        record(Kind::Entity, n("e", 0), vec![]),
                        record(Kind::Derivation, None, vec![n("e", 0), n("e", size / 2)]),
                    ];
                    records.extend((0..size - 2).map(|i| {
                        let next = n("e", (i + 1) % (size - 2));
                        record(Kind::Specialization, None, vec![next, n("e", i)])
                    }));
                    records
                },
            ),
            shape("ring of derivations", false, move || {
                (0..size)
                    .map(|i| {
                        if i % 2 == 0 {
                            return record(Kind::Entity, n("e", i), vec![]);
                        }
                        let next = n("e", (i + 1) % size);
                        record(Kind::Derivation, None, vec![next, n("e", i - 1)])
                    })
                    .collect()
            }),
            shape("random derivations, one large tangle", false, move || {
                let mut random = Random::new(2);
                let entities = size / 10;
                (0..size)
                    .map(|i| match i {
                        i if i < entities => record(Kind::Entity, n("e", i), vec![]),
                        _ => {
                            let mut some = || n("e", random.below(entities));
                            let (to, from) = (some(), some());
                            record(Kind::Derivation, None, vec![to, from])
                        }
                    })
                    .collect()
            }),
            shape("nested rings of derivations", false, move || {
                let entities = size / 3;
                (0..size)
                    .map(|i| match i % 3 {
                        0 => record(Kind::Entity, n("e", i / 3), vec![]),
                        1 => record(
                            Kind::Derivation,
                            None,
                            vec![n("e", i / 3 + 1), n("e", i / 3)],
                        ),
                        _ => {
                            let mirror = entities.saturating_sub(i / 3);
                            record(
                                Kind::Derivation,
                                None,
                                vec![n("e", i / 3 / 2), n("e", mirror)],
                            )
                        }
                    })
                    .collect()
            }),
            shape("starts that trigger starts", true, move || {
                (0..size)
                    .map(|i| match i % 4 {
                        0 => record(Kind::Start, None, vec![n("a", i + 4), None, n("a", i)]),
                        1 => record(Kind::End, None, vec![n("a", i), n("e", i), n("a", i - 1)]),
                        2 => record(
                            Kind::Communication,
                            None,
                            vec![n("a", i + 2), n("a", i - 2)],
                        ),
                        _ => record(Kind::Derivation, None, vec![n("e", i + 2), n("e", i - 2)]),
                    })
                    .collect()
            }),
            shape("empty collection down a wide tree", false, move || {
                let mut attributes = Attributes::new();
                attributes.insert(PROV_TYPE.clone(), prov("EmptyCollection"));
                let mut records =
                    vec![Record::from_parts(Kind::Entity, n("e", 0), vec![], attributes).unwrap()];
                records.extend((1..size / 2).map(|i| {
                    record(
                        Kind::Specialization,
                        None,
                        vec![n("e", i), n("e", (i - 1) / 3)],
                    )
                }));
                let member = |i| record(Kind::Membership, None, vec![n("e", i), n("m", i)]);
                records.extend((size / 2..size).map(|i| member(i - size / 2)));
                records
            }),
        ];
    shapes.push(shape(
        "members at the end of a long chain",
        false,
        move || {
            let mut attributes = Attributes::new();
            attributes.insert(PROV_TYPE.clone(), prov("EmptyCollection"));
            let mut records =
                vec![Record::from_parts(Kind::Entity, n("e", 0), vec![], attributes).unwrap()];
            let half = size / 2;
            let below = |i| record(Kind::Specialization, None, vec![n("e", i), n("e", i - 1)]);
            records.extend((1..half).map(below));
            let member = |i| record(Kind::Membership, None, vec![n("e", half - i), n("m", i)]);
            records.extend((1..half).map(member));
            records
        },
    ));
    shapes.push(shape(
        "derivations at the end of a long chain",
        false,
        move || {
            let half = size / 2;
            let mut records = vec![record(Kind::Entity, n("e", 0), vec![])];
            let below = |i| record(Kind::Specialization, None, vec![n("e", i), n("e", i - 1)]);
            records.extend((1..half).map(below));
            let itself = |i| {
                record(
                    Kind::Derivation,
                    None,
                    vec![n("e", half - i), n("e", half - i)],
                )
            };
            records.extend((1..half).map(itself));
            records
        },
    ));
    shapes.push((
        "bundles of four statements",
        true,
        Box::new(move || Document {
            bundles: bundles(size / 4),
            ..Document::default()
        }),
    ));
    shapes.push((
        "a large top level and small bundles",
        true,
        Box::new(move || Document {
            records: chain(size / 10),
            bundles: bundles(size / 8),
            ..Document::default()
        }),
    ));
    shapes
}

/// Five statements for each of `n` steps.
fn chain(steps: usize) -> Vec<Record> {
    let mut records = Vec::with_capacity(5 * steps);
    for i in 0..steps {
        let before = if i > 50 {
            i - 1 - i * 7919 % 50
        } else {
            i.max(1) - 1
        };
        records.push(record(Kind::Entity, n("e", i), vec![]));
        records.push(record(Kind::Activity, n("a", i), vec![]));
        records.push(record(
            Kind::Generation,
            n("g", i),
            vec![n("e", i), n("a", i)],
        ));
        if i == 0 {
            continue;
        }
        records.push(record(
            Kind::Usage,
            n("u", i),
            vec![n("a", i), n("e", before)],
        ));
        let names = vec![n("e", i), n("e", before), n("a", i), n("g", i), n("u", i)];
        records.push(record(Kind::Derivation, None, names));
    }
    records
}

fn bundles(count: usize) -> Vec<Bundle> {
    (0..count)
        .map(|i| Bundle {
            id: ex(&format!("b{i}")),
            namespaces: Namespaces::new(),
            records: vec![
                record(Kind::Entity, n("e", 0), vec![]),
                record(Kind::Entity, n("e", 1), vec![]),
                record(Kind::Derivation, None, vec![n("e", 1), n("e", 0)]),
                record(Kind::Attribution, None, vec![n("e", 1), n("ag", 0)]),
            ],
        })
        .collect()
}
