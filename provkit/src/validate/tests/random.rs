//! Small random documents that share identifiers often.

use crate::test_util::{ex, prov};
use crate::well_known::PROV_TYPE;
use crate::{Attributes, Bundle, DateTime, Document, Formal, FormalAttr, Kind, Namespaces, Record};

/// Knuth's MMIX generator. The high bits are the good ones.
pub(super) struct Random(u64);

impl Random {
    pub(super) fn new(seed: u64) -> Self {
        let mut random = Random(seed.wrapping_mul(0x9e37_79b9_7f4a_7c15));
        random.below(2);
        random
    }

    /// A number below `n`.
    pub(super) fn below(&mut self, n: usize) -> usize {
        self.0 = self
            .0
            .wrapping_mul(6_364_136_223_846_793_005)
            .wrapping_add(1_442_695_040_888_963_407);
        usize::try_from(self.0 >> 33).unwrap() % n
    }

    /// True in `percent` of a hundred cases.
    pub(super) fn chance(&mut self, percent: usize) -> bool {
        self.below(100) < percent
    }

    fn pick<'a>(&mut self, from: &[&'a str]) -> &'a str {
        from[self.below(from.len())]
    }
}

/// How the documents of one seed look. Each seed draws its own, so that some
/// documents are mostly valid and some mix every name with every place.
struct Style {
    entities: usize,
    activities: usize,
    ids: usize,
    /// Percent of names taken from any pool.
    mixed: usize,
    absent: usize,
    identified: usize,
    /// Percent of mandatory arguments left out.
    missing: usize,
    kinds: Vec<Kind>,
}

const ENTITIES: [&str; 5] = ["e1", "e2", "e3", "e4", "e5"];
const ACTIVITIES: [&str; 4] = ["a1", "a2", "a3", "a4"];
const AGENTS: [&str; 4] = ["ag", "e1", "a1", "e2"];
const IDS: [&str; 6] = ["i1", "i2", "i3", "i4", "i5", "i6"];
const TIMES: [&str; 3] = [
    "2011-11-16T16:00:00Z",
    "2012-11-16T16:00:00Z",
    "2012-11-16T17:00:00+01:00",
];

impl Style {
    fn new(random: &mut Random) -> Self {
        let mut kinds = Kind::ALL.to_vec();
        // Half the documents leave some kinds out, and so repeat the others.
        if random.chance(50) {
            let keep = 3 + random.below(6);
            while kinds.len() > keep {
                let at = random.below(kinds.len());
                kinds.swap_remove(at);
            }
        }
        // The kinds behind ordering faults are wanted more often.
        if random.chance(40) {
            kinds.extend([Kind::Derivation, Kind::Derivation, Kind::Specialization]);
            kinds.extend([
                Kind::Entity,
                Kind::Attribution,
                Kind::Start,
                Kind::Generation,
            ]);
        }
        Style {
            entities: 2 + random.below(4),
            activities: 1 + random.below(4),
            ids: 1 + random.below(6),
            mixed: [0, 0, 0, 2, 20][random.below(5)],
            absent: [10, 40, 70][random.below(3)],
            identified: [0, 20, 60][random.below(3)],
            missing: [0, 0, 0, 0, 10][random.below(5)],
            kinds,
        }
    }

    fn name(&self, random: &mut Random, attr: FormalAttr) -> &'static str {
        if random.chance(self.mixed) {
            let all = [&ENTITIES[..], &ACTIVITIES[..], &IDS[..]];
            let pool = all[random.below(3)];
            return random.pick(pool);
        }
        let influence = [&ENTITIES[..self.entities], &ACTIVITIES[..self.activities]];
        match attr {
            FormalAttr::Activity
            | FormalAttr::Starter
            | FormalAttr::Ender
            | FormalAttr::Informed
            | FormalAttr::Informant => random.pick(&ACTIVITIES[..self.activities]),
            FormalAttr::Agent | FormalAttr::Delegate | FormalAttr::Responsible => {
                random.pick(&AGENTS)
            }
            FormalAttr::Generation | FormalAttr::Usage => random.pick(&IDS[..self.ids]),
            FormalAttr::Influencee | FormalAttr::Influencer => {
                let pool = influence[random.below(2)];
                random.pick(pool)
            }
            FormalAttr::Bundle => "b1",
            _ => random.pick(&ENTITIES[..self.entities]),
        }
    }

    fn record(&self, random: &mut Random) -> Record {
        let kind = self.kinds[random.below(self.kinds.len())];
        let id = match kind {
            Kind::Entity => Some(FormalAttr::Entity),
            Kind::Activity => Some(FormalAttr::Activity),
            Kind::Agent => Some(FormalAttr::Agent),
            _ => None,
        };
        let id = match id {
            Some(attr) => Some(ex(self.name(random, attr))),
            None if !kind.is_bare() && random.chance(self.identified) => {
                Some(ex(self.name(random, FormalAttr::Usage)))
            }
            None => None,
        };
        let mut formals = Vec::new();
        for (i, &attr) in kind.formals().iter().enumerate() {
            let party = kind.mandatory_parties().contains(&attr);
            let mandatory = is_mandatory(kind, i);
            let left_out = if mandatory { self.missing } else { self.absent };
            if !party && random.chance(left_out) {
                continue;
            }
            let value = if attr.is_time() {
                Formal::Time(DateTime::parse(random.pick(&TIMES)).unwrap())
            } else {
                Formal::Name(ex(self.name(random, attr)))
            };
            formals.push((attr, value));
        }
        // A derivation with a generation and no activity is invalid at once,
        // which would hide everything else.
        let has_activity = formals.iter().any(|(a, _)| *a == FormalAttr::Activity);
        if kind == Kind::Derivation && !has_activity && !random.chance(3) {
            formals.retain(|(a, _)| !matches!(a, FormalAttr::Generation | FormalAttr::Usage));
        }
        let mut attributes = Attributes::new();
        if kind == Kind::Entity && random.chance(10) {
            attributes.insert(PROV_TYPE.clone(), prov("EmptyCollection"));
        }
        if !kind.is_bare() && random.chance(10) {
            attributes.insert(ex("k"), random.below(3).to_string());
        }
        Record::from_parts(kind, id, formals, attributes).unwrap()
    }

    fn records(&self, random: &mut Random, most: usize) -> Vec<Record> {
        let n = 1 + random.below(most);
        (0..n).map(|_| self.record(random)).collect()
    }
}

/// Whether the argument at `position` cannot be left out: PROV-N's grammar
/// and Table 3.
pub(super) fn is_mandatory(kind: Kind, position: usize) -> bool {
    match kind {
        Kind::Entity | Kind::Activity | Kind::Agent => false,
        Kind::Generation
        | Kind::Usage
        | Kind::Start
        | Kind::End
        | Kind::Invalidation
        | Kind::Association => position == 0,
        _ => position < 2,
    }
}

/// The document of `seed`, with `most` statements at most in each instance.
pub(super) fn document(seed: u64, most: usize) -> Document {
    let mut random = Random::new(seed);
    let style = Style::new(&mut random);
    let mut document = Document::new();
    document
        .namespaces
        .declare("ex", "http://example.org/")
        .unwrap();
    document.records = style.records(&mut random, most);
    if random.chance(10) {
        for _ in 0..1 + random.below(3) {
            document.bundles.push(Bundle {
                id: ex(random.pick(&["b1", "b2", "b3", "b4"])),
                namespaces: Namespaces::new(),
                records: style.records(&mut random, most / 2),
            });
        }
    }
    document
}
