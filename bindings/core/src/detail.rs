//! What a page shows beside a report, as JSON.

use std::collections::{BTreeSet, HashMap};
use std::ops::Range;

use indexmap::IndexMap;
use provkit::validate::{Cause, Event, EventKind, Instance, Report};
use provkit::{DateTime, Document, FormalAttr, FormalRef, Namespaces, QName, Record};
use serde::Serialize;

use crate::{Format, locate};

#[derive(Serialize)]
struct Detail {
    /// One entry for each failure, in the report's order.
    details: Vec<FailureDetail>,
    /// Activities whose times say that they end before they start.
    clock: Vec<Clock>,
}

#[derive(Serialize)]
struct FailureDetail {
    /// The failure's statements, in its order.
    statements: Vec<Statement>,
    /// The events of an ordering cycle in order, else empty.
    events: Vec<EventDetail>,
}

#[derive(Serialize)]
struct Statement {
    index: usize,
    kind: &'static str,
    id: Option<String>,
    arguments: IndexMap<&'static str, String>,
    /// The first and the end position in the text, in UTF-16 units.
    span: Option<[usize; 2]>,
}

#[derive(Serialize)]
struct EventDetail {
    event: &'static str,
    object: Option<String>,
    activity: Option<String>,
    /// Whether it is strictly before the next one.
    strict: bool,
}

/// PROV-CONSTRAINTS section 5 orders events and not times, and lets an
/// application flag times that look inconsistent. This is such a flag, and
/// no failure.
#[derive(Serialize)]
struct Clock {
    /// The bundle's position, or `None` for the top level.
    bundle: Option<usize>,
    activity: String,
    start: String,
    end: String,
    statements: Vec<Statement>,
}

/// The kind, names, times and position in `text` of the statements of each
/// failure in `report`, the events of its cycles, and the activities whose
/// times run backwards, as a JSON object with the members `details` and
/// `clock`.
///
/// `document` has to be what [`read`](crate::read) gives for `text`, and
/// `report` its validation.
pub fn detail(text: &str, format: Format, document: &Document, report: &Report) -> String {
    let mut clocks = Vec::new();
    let bundles = (0..document.bundles.len()).map(Some);
    for bundle in std::iter::once(None).chain(bundles) {
        backwards(document, bundle, &mut clocks);
    }
    let spans = if report.is_valid() && clocks.is_empty() {
        None
    } else {
        locate(text, format, document)
    };
    let mut detail = Detail {
        details: Vec::new(),
        clock: Vec::new(),
    };
    for failure in &report.failures {
        let bundle = match failure.instance {
            Instance::Bundle(i) => Some(i),
            _ => None,
        };
        let writer = Writer::new(document, bundle, spans.as_deref());
        let events = match &failure.cause {
            Cause::OrderCycle { cycle } => cycle
                .iter()
                .map(|step| writer.event(&step.from, step.strict))
                .collect(),
            _ => Vec::new(),
        };
        detail.details.push(FailureDetail {
            statements: writer.statements(&failure.statements),
            events,
        });
    }
    for (bundle, activity, start, end) in clocks {
        let writer = Writer::new(document, bundle, spans.as_deref());
        detail.clock.push(Clock {
            bundle,
            activity: writer.name(activity),
            start: start.0.to_string(),
            end: end.0.to_string(),
            statements: writer.statements(&BTreeSet::from([start.1, end.1])),
        });
    }
    let marks = detail
        .details
        .iter_mut()
        .flat_map(|failure| &mut failure.statements)
        .chain(detail.clock.iter_mut().flat_map(|c| &mut c.statements))
        .filter_map(|statement| statement.span.as_mut())
        .flatten();
    to_utf16(text, marks);
    serde_json::to_string(&detail).unwrap_or_default()
}

/// A time and the position of the statement that gives it.
type Given<'a> = (&'a DateTime, usize);

/// The activities of one instance that end before they start.
fn backwards<'a>(
    document: &'a Document,
    bundle: Option<usize>,
    out: &mut Vec<(Option<usize>, &'a QName, Given<'a>, Given<'a>)>,
) {
    let mut times: IndexMap<&QName, [Option<Given>; 2]> = IndexMap::new();
    for (i, record) in records(document, bundle).iter().enumerate() {
        let (activity, start, end) = match record {
            Record::Activity(a) => (Some(&a.id), &a.start_time, &a.end_time),
            Record::Start(s) => (s.activity.as_ref(), &s.time, &None),
            Record::End(e) => (e.activity.as_ref(), &None, &e.time),
            _ => continue,
        };
        let Some(activity) = activity else { continue };
        if start.is_none() && end.is_none() {
            continue;
        }
        let known = times.entry(activity).or_default();
        for (known, time) in known.iter_mut().zip([start, end]) {
            *known = known.or(time.as_ref().map(|time| (time, i)));
        }
    }
    for (activity, given) in times {
        if let [Some(start), Some(end)] = given {
            if end.0 < start.0 {
                out.push((bundle, activity, start, end));
            }
        }
    }
}

fn records(document: &Document, bundle: Option<usize>) -> &[Record] {
    match bundle {
        Some(i) => &document.bundles[i].records,
        None => &document.records,
    }
}

/// Writes names and statements of one instance.
struct Writer<'a> {
    records: &'a [Record],
    namespaces: Namespaces,
    spans: Option<&'a [Range<usize>]>,
}

impl<'a> Writer<'a> {
    fn new(
        document: &'a Document,
        bundle: Option<usize>,
        spans: Option<&'a [Vec<Range<usize>>]>,
    ) -> Self {
        let namespaces = match bundle {
            Some(i) => document.bundles[i]
                .namespaces
                .with_fallback(&document.namespaces),
            None => document.namespaces.clone(),
        };
        Writer {
            records: records(document, bundle),
            namespaces,
            spans: spans.map(|spans| &*spans[bundle.map_or(0, |i| i + 1)]),
        }
    }

    /// The name as a report writes it: with a prefix, bare in the default
    /// namespace, or in angle brackets.
    fn name(&self, name: &QName) -> String {
        let (namespace, local) = (name.namespace(), name.local());
        if let Some(prefix) = self.namespaces.prefix_for(namespace) {
            format!("{prefix}:{local}")
        } else if self.namespaces.default_namespace() == Some(namespace) && !local.is_empty() {
            local.to_owned()
        } else {
            format!("<{name}>")
        }
    }

    fn statements<'i>(&self, positions: impl IntoIterator<Item = &'i usize>) -> Vec<Statement> {
        let statement = |&index: &usize| {
            let record = &self.records[index];
            let argument = |&(name, value): &(FormalAttr, FormalRef)| {
                let value = match value {
                    FormalRef::Name(name) => self.name(name),
                    FormalRef::Time(time) => time.to_string(),
                    _ => String::new(),
                };
                (name.local_name(), value)
            };
            Statement {
                index,
                kind: record.kind().name(),
                id: record.id().map(|id| self.name(id)),
                arguments: record.formals().iter().map(argument).collect(),
                span: self.spans.map(|s| [s[index].start, s[index].end]),
            }
        };
        positions.into_iter().map(statement).collect()
    }

    fn event(&self, event: &Event, strict: bool) -> EventDetail {
        EventDetail {
            event: match event.kind {
                EventKind::Start => "start",
                EventKind::End => "end",
                EventKind::Generation => "generation",
                EventKind::Usage => "usage",
                EventKind::Invalidation => "invalidation",
                _ => "event",
            },
            object: event.object.as_ref().map(|name| self.name(name)),
            activity: event.activity.as_ref().map(|name| self.name(name)),
            strict,
        }
    }
}

/// Turns byte positions in `text` into UTF-16 ones, as JavaScript counts.
fn to_utf16<'m>(text: &str, marks: impl Iterator<Item = &'m mut usize>) {
    let mut marks: Vec<&mut usize> = marks.collect();
    let mut wanted: Vec<usize> = marks.iter().map(|mark| **mark).collect();
    wanted.sort_unstable();
    wanted.dedup();
    let mut units = HashMap::new();
    let (mut at, mut count) = (0, 0);
    for byte in wanted {
        count += text[at..byte].encode_utf16().count();
        at = byte;
        units.insert(byte, count);
    }
    for mark in &mut marks {
        **mark = units[&**mark];
    }
}

#[cfg(test)]
mod tests {
    use provkit::validate::validate;

    use super::*;
    use crate::read;

    fn of(text: &str) -> serde_json::Value {
        let format = Format::of(text);
        let document = read(text, format).unwrap();
        let report = validate(&document);
        serde_json::from_str(&detail(text, format, &document, &report)).unwrap()
    }

    #[test]
    fn a_position_counts_utf16_units_after_a_byte_order_mark() {
        let text = "\u{FEFF}document // \u{1F382} caf\u{E9}\nprefix ex <http://e/>\n\
                    entity(ex:a)\nwasDerivedFrom(ex:a, ex:a)\nendDocument";
        let units: Vec<u16> = text.encode_utf16().collect();
        let found = of(text);
        let shown: Vec<String> = found["details"][0]["statements"]
            .as_array()
            .unwrap()
            .iter()
            .map(|s| {
                let at = |i: usize| usize::try_from(s["span"][i].as_u64().unwrap()).unwrap();
                String::from_utf16(&units[at(0)..at(1)]).unwrap()
            })
            .collect();
        assert!(
            shown.contains(&"wasDerivedFrom(ex:a, ex:a)".to_owned()),
            "{shown:?}"
        );
    }

    #[test]
    fn times_that_run_backwards_are_flagged_and_do_not_fail() {
        let text = "document prefix ex <http://e/>\n\
                    activity(ex:a, 2026-03-02T17:00:00Z, 2026-03-02T09:00:00Z)\n\
                    activity(ex:b, 2026-03-02T09:00:00Z, 2026-03-02T17:00:00Z)\n\
                    wasStartedBy(ex:c, -, -, 2026-03-02T17:00:00Z)\n\
                    wasEndedBy(ex:c, -, -, 2026-03-02T09:00:00Z)\n\
                    activity(ex:d, 2026-03-02T17:00:00, 2026-03-02T09:00:00Z)\nendDocument";
        let found = of(text);
        let clock = found["clock"].as_array().unwrap();
        assert_eq!(clock.len(), 2);
        assert_eq!(clock[0]["activity"], "ex:a");
        assert_eq!(clock[0]["statements"].as_array().unwrap().len(), 1);
        assert_eq!(clock[1]["activity"], "ex:c");
        assert_eq!(clock[1]["statements"][1]["kind"], "wasEndedBy");
        assert_eq!(found["details"].as_array().unwrap().len(), 0);
    }
}
