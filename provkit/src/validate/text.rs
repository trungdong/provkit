//! Reports as text for people and as JSON.

use std::fmt::{self, Write as _};

use super::report::{
    Cause, Difference, Event, EventKind, Fact, Failure, Instance, Precedence, Report, Term,
};
use super::rule::Rule;
use crate::{Document, FormalRef, Kind, Namespaces, QName, Record};

/// Lines of a chain or a list of statements that the text shows before it
/// leaves out the middle.
const SHOWN: usize = 12;

impl Report {
    /// The report as text, with names and statements written as `document`
    /// writes them. `document` has to be the one that was validated.
    ///
    /// Statements are numbered from 1 within the top level or their bundle.
    /// The wording can change between versions.
    #[must_use]
    pub fn display<'a>(&'a self, document: &'a Document) -> impl fmt::Display + 'a {
        ReportText {
            report: self,
            document,
        }
    }

    /// The report as a JSON object, with names and statements written as
    /// `document` writes them. `document` has to be the one that was
    /// validated.
    ///
    /// The members are `valid`, `truncated` and `failures`. A failure has
    ///
    /// - `instance`: `null` for the top level or the document, else an object
    ///   with the bundle's `bundle` position, from 0, and its `id`,
    /// - `rule`: an object with the clause's `text`, `number` (or `null`),
    ///   `name` and `url`,
    /// - `cause`: the variant of [`Cause`] in lower case with hyphens,
    /// - `message`: what is wrong,
    /// - `chain`: the steps to it, each with `rule`, `text`, `strict` and
    ///   `statements`; for an ordering failure these begin with the steps
    ///   that make up the cycle, which have `strict` as `true` or `false`,
    ///   and in the others it is `null`,
    /// - `statements`: an array of objects with the `index` of a statement in
    ///   its instance, from 0, and its `text`. The `statements` of a step
    ///   hold such indices.
    #[must_use]
    pub fn to_json(&self, document: &Document) -> String {
        let mut out = format!(
            "{{\"valid\":{},\"truncated\":{},\"failures\":[",
            self.is_valid(),
            self.truncated
        );
        for (i, failure) in self.failures.iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            Writer::new(failure, document).json(failure, &mut out);
        }
        out.push_str("]}");
        out
    }
}

impl Failure {
    /// The failure as text, as in [`Report::display`].
    #[must_use]
    pub fn display<'a>(&'a self, document: &'a Document) -> impl fmt::Display + 'a {
        FailureText {
            failure: self,
            document,
        }
    }
}

struct ReportText<'a> {
    report: &'a Report,
    document: &'a Document,
}

impl fmt::Display for ReportText<'_> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let failures = &self.report.failures;
        if failures.is_empty() {
            return f.write_str("valid");
        }
        let more = if self.report.truncated {
            "at least "
        } else {
            ""
        };
        let plural = if failures.len() == 1 { "" } else { "s" };
        write!(f, "invalid: {more}{} problem{plural}", failures.len())?;
        for (i, failure) in failures.iter().enumerate() {
            write!(f, "\n\n{}. {}", i + 1, failure.display(self.document))?;
        }
        Ok(())
    }
}

struct FailureText<'a> {
    failure: &'a Failure,
    document: &'a Document,
}

impl fmt::Display for FailureText<'_> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let failure = self.failure;
        let writer = Writer::new(failure, self.document);
        f.write_str(&writer.message(failure))?;
        if let Instance::Bundle(i) = failure.instance {
            if let Some(bundle) = self.document.bundles.get(i) {
                write!(f, "\n   In bundle {}.", writer.name(&bundle.id))?;
            }
        }
        write!(f, "\n   Rule: {}", failure.rule)?;
        // The rules of PROV-LINKS have no number, only the name.
        if !matches!(
            failure.rule,
            Rule::MentionSpecialization | Rule::UniqueMention
        ) {
            write!(f, ", {}", failure.rule.name())?;
        }
        write!(f, " <{}>", failure.rule.url())?;
        let chain = writer.chain(failure);
        if !chain.is_empty() {
            f.write_str("\n   Why:")?;
            shorten(f, &chain, |f, link| {
                write!(f, "\n   - {} ({}", link.text, link.rule)?;
                match link.statements {
                    [] => {}
                    [one] => write!(f, ", statement {}", one + 1)?,
                    [first, rest @ ..] => {
                        write!(f, ", statements {}", first + 1)?;
                        for n in rest.iter().take(SHOWN) {
                            write!(f, ", {}", n + 1)?;
                        }
                        if rest.len() > SHOWN {
                            f.write_str(", ...")?;
                        }
                    }
                }
                f.write_str(")")
            })?;
        }
        if !failure.statements.is_empty() {
            f.write_str("\n   Statements:")?;
            shorten(f, &failure.statements, |f, &n| {
                write!(f, "\n   {:>5}  {}", n + 1, writer.statement(n))
            })?;
        }
        Ok(())
    }
}

/// Writes each item, or the first and last ones when there are many.
fn shorten<T>(
    f: &mut fmt::Formatter<'_>,
    items: &[T],
    mut each: impl FnMut(&mut fmt::Formatter<'_>, &T) -> fmt::Result,
) -> fmt::Result {
    if items.len() <= SHOWN + 1 {
        return items.iter().try_for_each(|item| each(f, item));
    }
    let (first, last) = (SHOWN - 3, 3);
    items[..first].iter().try_for_each(|item| each(f, item))?;
    write!(f, "\n     ... {} more ...", items.len() - first - last)?;
    items[items.len() - last..]
        .iter()
        .try_for_each(|item| each(f, item))
}

/// One line of an explanation.
struct Link<'a> {
    rule: Rule,
    text: String,
    statements: &'a [usize],
    /// For a step of an ordering cycle, whether it is strict.
    strict: Option<bool>,
}

/// Writes names and statements as one instance of the document does.
struct Writer<'a> {
    records: &'a [Record],
    document: &'a Document,
    own: &'a Namespaces,
}

impl<'a> Writer<'a> {
    fn new(failure: &Failure, document: &'a Document) -> Self {
        let own = match failure.instance {
            Instance::Bundle(i) => document.bundles.get(i).map(|b| &b.namespaces),
            _ => None,
        };
        Writer {
            records: failure.instance.records(document),
            document,
            own: own.unwrap_or(&document.namespaces),
        }
    }

    /// The name with a declared prefix, or in angle brackets.
    fn name(&self, name: &QName) -> String {
        let (namespace, local) = (name.namespace(), name.local());
        let outer = &self.document.namespaces;
        // A prefix the bundle binds anew does not reach through.
        let inherited = || {
            let prefix = outer.prefix_for(namespace)?;
            (self.own.lookup(prefix).is_none_or(|iri| iri == namespace)).then_some(prefix)
        };
        if let Some(prefix) = self.own.prefix_for(namespace).or_else(inherited) {
            return format!("{prefix}:{local}");
        }
        let default = self
            .own
            .default_namespace()
            .or_else(|| outer.default_namespace());
        if default == Some(namespace) && !local.is_empty() {
            return local.to_owned();
        }
        format!("<{name}>")
    }

    fn name_or(&self, name: Option<&QName>, otherwise: &str) -> String {
        name.map_or_else(|| otherwise.to_owned(), |name| self.name(name))
    }

    fn term(&self, term: &Term) -> String {
        match term {
            Term::Name(name) => self.name(name),
            Term::Time(time) => time.to_string(),
            Term::None => "none (-)".to_owned(),
            Term::Unknown {
                statement,
                kind,
                argument,
            } => {
                let what = argument.map_or("identifier", crate::FormalAttr::local_name);
                format!("the {what} left out of {} {}", kind.name(), statement + 1)
            }
        }
    }

    /// The statement as in PROV-N, with `...` for its attributes.
    fn statement(&self, n: usize) -> String {
        let Some(record) = self.records.get(n) else {
            return String::new();
        };
        let kind = record.kind();
        let mut s = format!("{}(", kind.name());
        if let Some(id) = record.id() {
            s.push_str(&self.name(id));
        }
        let formals = kind.formals();
        // An activity without times is written without them.
        if !(kind.is_element() && record.formals().is_empty()) {
            for (i, &attr) in formals.iter().enumerate() {
                match (i, record.id()) {
                    (0, None) => {}
                    (0, Some(_)) if !kind.is_element() => s.push_str("; "),
                    _ => s.push_str(", "),
                }
                match record.formal(attr) {
                    Some(FormalRef::Name(name)) => s.push_str(&self.name(name)),
                    Some(FormalRef::Time(time)) => {
                        let _ = write!(s, "{time}");
                    }
                    None => s.push('-'),
                }
            }
        }
        if !record.attributes().is_empty() {
            s.push_str(", [...]");
        }
        s.push(')');
        s
    }

    fn event(&self, event: &Event) -> String {
        let (what, unknown) = match event.kind {
            EventKind::Start => ("start", "an unnamed activity"),
            EventKind::End => ("end", "an unnamed activity"),
            EventKind::Generation => ("generation", "an unnamed entity"),
            EventKind::Usage => ("use", "an unnamed entity"),
            EventKind::Invalidation => ("invalidation", "an unnamed entity"),
        };
        let object = self.name_or(event.object.as_ref(), unknown);
        match &event.activity {
            Some(activity) => format!("the {what} of {object} by {}", self.name(activity)),
            None => format!("the {what} of {object}"),
        }
    }

    fn differences(&self, differences: &[Difference], between: (usize, usize)) -> String {
        let one = |difference: &Difference| {
            let what = difference
                .argument
                .map_or("identifier", crate::FormalAttr::local_name);
            format!(
                "the {what} is {} by statement {} and {} by statement {}",
                self.term(&difference.first),
                between.0 + 1,
                self.term(&difference.second),
                between.1 + 1
            )
        };
        differences.iter().map(one).collect::<Vec<_>>().join("; ")
    }

    /// What is wrong, in one or two sentences.
    fn message(&self, failure: &Failure) -> String {
        match &failure.cause {
            Cause::MissingArgument { kind, argument } => format!(
                "{} leaves out its {}, which it has to give.",
                capital(&article(*kind)),
                argument.local_name()
            ),
            Cause::Conflict {
                kind,
                between,
                differences,
            } => self.conflict(failure.rule, *kind, *between, differences),
            Cause::DerivationWithoutActivity => {
                "A derivation names a generation or a usage and no activity. Name the activity \
                 as well, or leave out all three."
                    .to_owned()
            }
            Cause::SpecializationCycle { entities } => {
                let first = entities.first().and_then(Option::as_ref);
                let first = self.name_or(first, "An unnamed entity");
                let through: Vec<String> = entities
                    .iter()
                    .skip(1)
                    .take(SHOWN)
                    .map(|e| self.name_or(e.as_ref(), "an unnamed entity"))
                    .collect();
                let more = if entities.len() > SHOWN + 1 {
                    ", ..."
                } else {
                    ""
                };
                if through.is_empty() {
                    format!("{first} is a specialization of itself.")
                } else {
                    format!(
                        "{first} is a specialization of itself, through {}{more}.",
                        through.join(", ")
                    )
                }
            }
            Cause::SharedIdentifier { id, first, second } => format!(
                "{} is the identifier of both {} and {}. These need different identifiers.",
                self.name_or(id.as_ref(), "One name"),
                article(*first),
                article(*second)
            ),
            Cause::EntityAndActivity { id } => format!(
                "{} is used as an entity and as an activity, and nothing can be both.",
                self.name_or(id.as_ref(), "One unnamed thing")
            ),
            Cause::EmptyCollectionMember { collection } => format!(
                "{} is a prov:EmptyCollection and has a member.",
                self.name_or(collection.as_ref(), "An unnamed collection")
            ),
            Cause::OrderCycle { cycle } => match cycle.as_slice() {
                [only] => format!(
                    "{} would have to come before itself.",
                    capital(&self.event(&only.from))
                ),
                _ => "These events cannot be put in order. Each has to come before the next, \
                      and the last before the first."
                    .to_owned(),
            },
            Cause::RepeatedBundle { id, bundles } => format!(
                "{} bundles have the identifier {}. Each bundle needs its own.",
                bundles.len(),
                self.name(id)
            ),
        }
    }

    fn conflict(
        &self,
        rule: Rule,
        kind: Kind,
        between: (usize, usize),
        differences: &[Difference],
    ) -> String {
        let name = kind.name();
        let what = match rule {
            Rule::Constraint(24..=27) => format!(
                "Two statements describe one {name} event, because its {} are the same, and \
                 give it different identifiers",
                match kind {
                    Kind::Start => "activity and starter",
                    Kind::End => "activity and ender",
                    _ => "entity and activity",
                }
            ),
            Rule::Constraint(28 | 29) => {
                format!("An activity and its {name} statement give different times")
            }
            Rule::UniqueMention => "Two mentionOf statements about one entity disagree".to_owned(),
            _ if kind == Kind::Influence => {
                "Statements with one identifier describe one influence, and these disagree"
                    .to_owned()
            }
            _ => format!("Two {name} statements with one identifier disagree"),
        };
        format!("{what}: {}.", self.differences(differences, between))
    }

    /// The explanation, line by line.
    fn chain<'f>(&self, failure: &'f Failure) -> Vec<Link<'f>> {
        let mut chain = Vec::new();
        if let Cause::OrderCycle { cycle } = &failure.cause {
            chain.extend(cycle.iter().map(|precedence| self.precedence(precedence)));
        }
        chain.extend(failure.steps.iter().map(|step| Link {
            rule: step.rule,
            text: self.fact(&step.fact),
            statements: &step.statements,
            strict: None,
        }));
        chain
    }

    fn precedence<'f>(&self, precedence: &'f Precedence) -> Link<'f> {
        let relation = if precedence.strict {
            "is strictly before"
        } else {
            "is before or at"
        };
        Link {
            rule: precedence.rule,
            text: format!(
                "{} {relation} {}",
                self.event(&precedence.from),
                self.event(&precedence.to)
            ),
            statements: &precedence.statements,
            strict: Some(precedence.strict),
        }
    }

    fn fact(&self, fact: &Fact) -> String {
        match fact {
            Fact::Same(a, b) => format!("{} has to be {}", self.term(a), self.term(b)),
            Fact::Declared(entity) => format!(
                "{} counts as declared, with the attributes of the more general entity",
                self.name_or(entity.as_ref(), "an unnamed entity")
            ),
            Fact::Implied(kind) => format!("this implies {}", article(*kind)),
            Fact::Occurs(event) => format!("this implies {}", self.event(event)),
            Fact::Simultaneous(a, b) => format!(
                "every generation, invalidation, start or end of one thing is one moment, so {} \
                 in statement {} is at the time of the one in statement {}",
                self.event(a),
                a.statement + 1,
                b.statement + 1
            ),
            Fact::Typed { id, entity } => format!(
                "{} is an {} here",
                self.name_or(id.as_ref(), "an unnamed thing"),
                if *entity { "entity" } else { "activity" }
            ),
        }
    }

    fn json(&self, failure: &Failure, out: &mut String) {
        out.push_str("{\"instance\":");
        match failure.instance {
            Instance::Bundle(i) => {
                let id = self.document.bundles.get(i).map(|b| b.id.iri());
                let _ = write!(out, "{{\"bundle\":{i},\"id\":");
                string(&id.unwrap_or_default(), out);
                out.push('}');
            }
            _ => out.push_str("null"),
        }
        out.push_str(",\"rule\":");
        rule(failure.rule, out);
        let _ = write!(
            out,
            ",\"cause\":\"{}\",\"message\":",
            cause_name(&failure.cause)
        );
        string(&self.message(failure), out);
        out.push_str(",\"chain\":[");
        for (i, link) in self.chain(failure).iter().enumerate() {
            if i > 0 {
                out.push(',');
            }
            out.push_str("{\"rule\":");
            rule(link.rule, out);
            out.push_str(",\"text\":");
            string(&link.text, out);
            let strict = link
                .strict
                .map_or("null", |s| if s { "true" } else { "false" });
            let _ = write!(out, ",\"strict\":{strict},\"statements\":[");
            for (i, n) in link.statements.iter().enumerate() {
                let _ = write!(out, "{}{n}", if i > 0 { "," } else { "" });
            }
            out.push_str("]}");
        }
        out.push_str("],\"statements\":[");
        for (i, &n) in failure.statements.iter().enumerate() {
            let comma = if i > 0 { "," } else { "" };
            let _ = write!(out, "{comma}{{\"index\":{n},\"text\":");
            string(&self.statement(n), out);
            out.push('}');
        }
        out.push_str("]}");
    }
}

fn rule(rule: Rule, out: &mut String) {
    let _ = write!(out, "{{\"text\":\"{rule}\",\"number\":");
    let _ = match rule.number() {
        Some(n) => write!(out, "{n}"),
        None => write!(out, "null"),
    };
    let (name, url) = (rule.name(), rule.url());
    let _ = write!(out, ",\"name\":\"{name}\",\"url\":\"{url}\"}}");
}

fn cause_name(cause: &Cause) -> &'static str {
    match cause {
        Cause::MissingArgument { .. } => "missing-argument",
        Cause::Conflict { .. } => "conflict",
        Cause::DerivationWithoutActivity => "derivation-without-activity",
        Cause::SpecializationCycle { .. } => "specialization-cycle",
        Cause::SharedIdentifier { .. } => "shared-identifier",
        Cause::EntityAndActivity { .. } => "entity-and-activity",
        Cause::EmptyCollectionMember { .. } => "empty-collection-member",
        Cause::OrderCycle { .. } => "order-cycle",
        Cause::RepeatedBundle { .. } => "repeated-bundle",
    }
}

/// `s` as a JSON string.
fn string(s: &str, out: &mut String) {
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c < ' ' => {
                let _ = write!(out, "\\u{:04x}", u32::from(c));
            }
            c => out.push(c),
        }
    }
    out.push('"');
}

/// The kind as a noun.
fn article(kind: Kind) -> String {
    match kind {
        Kind::Entity | Kind::Activity | Kind::Agent => format!("an {}", kind.name()),
        Kind::Alternate | Kind::Delegation => format!("an {} statement", kind.name()),
        _ => format!("a {} statement", kind.name()),
    }
}

fn capital(text: &str) -> String {
    let mut chars = text.chars();
    chars
        .next()
        .map(|c| c.to_uppercase().chain(chars).collect())
        .unwrap_or_default()
}
