//! Where the statements of a document are in its text.

use std::ops::Range;

use indexmap::IndexMap;
use provkit::provn::{self, Profile};
use provkit::{DateTime, Document, Kind, Record};
use serde_json::value::RawValue;

use crate::Format;

/// The statements of one instance in order: the kind read from the text and
/// the bytes it spans.
type Spans = Vec<(Kind, Range<usize>)>;

/// The byte range in `text` of every record of `document`: first those of
/// the top level, then those of each bundle.
///
/// `document` has to be what [`read`](crate::read) gives for `text`. The
/// ranges come from a second, simpler scan, so they are given only when the
/// scan finds the same number of statements of the same kinds.
pub fn locate(text: &str, format: Format, document: &Document) -> Option<Vec<Vec<Range<usize>>>> {
    let mark = if text.starts_with('\u{FEFF}') { 3 } else { 0 };
    let body = &text[mark..];
    let found = match format {
        Format::Json => json(body)?,
        Format::Provn => statements(body)?,
    };
    let bundles = document.bundles.iter().map(|bundle| &bundle.records);
    let read: Vec<&Vec<Record>> = std::iter::once(&document.records).chain(bundles).collect();
    let same = |(spans, records): (&Spans, &&Vec<Record>)| {
        spans.len() == records.len() && spans.iter().zip(*records).all(|(s, r)| s.0 == r.kind())
    };
    if found.len() != read.len() || !found.iter().zip(&read).all(same) {
        return None;
    }
    let moved = |(_, span): (Kind, Range<usize>)| span.start + mark..span.end + mark;
    Some(
        found
            .into_iter()
            .map(|spans| spans.into_iter().map(moved).collect())
            .collect(),
    )
}

/// A section or a bundle's body.
type Object<'a> = IndexMap<String, &'a RawValue>;

fn json(text: &str) -> Option<Vec<Spans>> {
    let top: Object = serde_json::from_str(text).ok()?;
    let mut instances = vec![sections(text, &top)?];
    if let Some(bundles) = top.get("bundle") {
        let bundles: IndexMap<String, Object> = serde_json::from_str(bundles.get()).ok()?;
        for bundle in bundles.values() {
            instances.push(sections(text, bundle)?);
        }
    }
    Some(instances)
}

/// The records of one instance. A record under a key of its own spans the
/// key too, and one of several under a key its object alone.
fn sections(text: &str, sections: &Object) -> Option<Spans> {
    let mut spans = Spans::new();
    for (name, section) in sections {
        let Some(kind) = Kind::from_name(name) else {
            continue;
        };
        let records: Object = serde_json::from_str(section.get()).ok()?;
        for value in records.values() {
            let whole = span(text, value.get())?;
            if value.get().starts_with('[') {
                let bodies: Vec<&RawValue> = serde_json::from_str(value.get()).ok()?;
                for body in bodies {
                    let range = span(text, body.get())?;
                    spans.extend(vec![(kind, range); records_in(kind, body)?]);
                }
            } else {
                let range = key_before(text, whole.start)?..whole.end;
                spans.extend(vec![(kind, range); records_in(kind, value)?]);
            }
        }
    }
    Some(spans)
}

/// How many records one JSON object gives: several for a `hadMember` with
/// an array of members.
fn records_in(kind: Kind, body: &RawValue) -> Option<usize> {
    if kind != Kind::Membership {
        return Some(1);
    }
    let body: Object = serde_json::from_str(body.get()).ok()?;
    let members = body
        .iter()
        .find(|(key, _)| key.rsplit(':').next() == Some("entity"))?
        .1
        .get();
    if members.starts_with('[') {
        let members: Vec<&RawValue> = serde_json::from_str(members).ok()?;
        return Some(members.len());
    }
    Some(1)
}

/// Where `part`, a slice of `text`, lies in it.
fn span(text: &str, part: &str) -> Option<Range<usize>> {
    let start = part.as_ptr().addr().checked_sub(text.as_ptr().addr())?;
    (start + part.len() <= text.len()).then_some(start..start + part.len())
}

/// The start of the JSON key whose value begins at `value`.
fn key_before(text: &str, value: usize) -> Option<usize> {
    const SPACE: [char; 4] = [' ', '\t', '\r', '\n'];
    let key = text[..value].trim_end_matches(SPACE).strip_suffix(':')?;
    let inside = key.trim_end_matches(SPACE).strip_suffix('"')?;
    // The quote that opens the key is the last one no backslash escapes.
    let mut end = inside.len();
    loop {
        let quote = inside[..end].rfind('"')?;
        let before = &inside[..quote];
        if (before.len() - before.trim_end_matches('\\').len()) % 2 == 0 {
            return Some(quote);
        }
        end = quote;
    }
}

/// The PROV-N statements. `text` is known to parse, so this only has to tell
/// tokens apart, not to check them.
fn statements(text: &str) -> Option<Vec<Spans>> {
    // Extensibility expressions look like statements and give no record.
    let ignored = provn::read_report(text, Profile::Default).ok()?.ignored;
    let mut ignored = ignored
        .into_iter()
        .map(|expression| expression.name)
        .peekable();
    let mut scan = Scan { text, at: 0 };
    let mut instances = vec![Spans::new()];
    let mut current = 0;
    while let Some(token) = scan.token() {
        let start = token.start;
        match &text[token] {
            "document" | "endDocument" => {}
            "endBundle" => current = 0,
            "default" => {
                scan.token()?;
            }
            "prefix" => {
                scan.token()?;
                scan.token()?;
            }
            "bundle" => {
                scan.token()?;
                instances.push(Spans::new());
                current = instances.len() - 1;
            }
            keyword => {
                let mut depth = 0_usize;
                loop {
                    match &text[scan.token()?] {
                        "(" => depth += 1,
                        ")" if depth <= 1 => break,
                        ")" => depth -= 1,
                        _ => {}
                    }
                }
                if ignored.next_if(|name| name == keyword).is_none() {
                    let kind = Kind::from_name(keyword.strip_prefix("prov:").unwrap_or(keyword))?;
                    instances[current].push((kind, start..scan.at));
                }
            }
        }
    }
    Some(instances)
}

/// Splits PROV-N into tokens as the reader does.
struct Scan<'a> {
    text: &'a str,
    at: usize,
}

impl Scan<'_> {
    /// The next token, or `None` at the end of the text.
    fn token(&mut self) -> Option<Range<usize>> {
        self.trivia();
        let rest = &self.text[self.at..];
        let first = rest.chars().next()?;
        let len = match first {
            '(' | ')' | '[' | ']' | '{' | '}' | ',' | ';' | '=' => 1,
            '<' => rest.find('>')? + 1,
            '"' if rest.starts_with("\"\"\"") => quoted(rest, "\"\"\"")?,
            '"' => quoted(rest, "\"")?,
            '\'' => quoted(rest, "'")?,
            // A language tag.
            '@' => 1 + run(&rest[1..], |c| c.is_ascii_alphanumeric() || c == '-'),
            '%' if rest.starts_with("%%") => 2,
            '-' | '0'..='9' if time(rest) > 0 => time(rest),
            '-' => 1 + run(&rest[1..], |c| c.is_ascii_digit()),
            _ => name(rest),
        };
        let start = self.at;
        self.at += len;
        Some(start..self.at)
    }

    /// Moves past white space and comments.
    fn trivia(&mut self) {
        loop {
            let rest = &self.text[self.at..];
            self.at += if rest.starts_with([' ', '\t', '\r', '\n']) {
                1
            } else if rest.starts_with("//") {
                rest.find(['\n', '\r']).unwrap_or(rest.len())
            } else if let Some(body) = rest.strip_prefix("/*") {
                body.find("*/").map_or(rest.len(), |end| end + 4)
            } else {
                return;
            };
        }
    }
}

/// The length of the longest start of `text` whose characters all pass.
fn run(text: &str, pass: impl Fn(char) -> bool) -> usize {
    text.find(|c| !pass(c)).unwrap_or(text.len())
}

/// The length of the literal between `quote`s that `text` starts with.
fn quoted(text: &str, quote: &str) -> Option<usize> {
    let mut at = quote.len();
    loop {
        let rest = &text[at..];
        if rest.starts_with(quote) {
            return Some(at + quote.len());
        }
        let mut chars = rest.chars();
        let c = chars.next()?;
        at += c.len_utf8();
        if c == '\\' {
            at += chars.next()?.len_utf8();
        }
    }
}

/// The length of the time that `text` starts with, or 0.
fn time(text: &str) -> usize {
    let len = run(text, |c| {
        c.is_ascii_digit() || matches!(c, '-' | '+' | ':' | '.' | 'T' | 'Z')
    });
    if DateTime::parse(&text[..len]).is_ok() {
        len
    } else {
        0
    }
}

/// The length of the name or number that `text` starts with, which is never
/// 0. A `/` or a `*` is part of a name, and a `\` escapes what follows it.
fn name(text: &str) -> usize {
    let mut chars = text.char_indices();
    while let Some((i, c)) = chars.next() {
        match c {
            '\\' => {
                chars.next();
            }
            ' ' | '\t' | '\r' | '\n' | '(' | ')' | '[' | ']' | '{' | '}' | ',' | ';' | '='
            | '<' | '>' | '"' | '\''
                if i > 0 =>
            {
                return i;
            }
            _ => {}
        }
    }
    text.len()
}
