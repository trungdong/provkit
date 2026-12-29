//! Every statement of the corpus is found in its text.

use std::fs;
use std::path::{Path, PathBuf};

use provkit::{Document, Kind, Record};
use provkit_bindings_core::{Format, locate, read};
use serde_json::{Value, json};

/// Files under `corpus/` with this extension.
fn files(extension: &str) -> Vec<PathBuf> {
    let mut found = Vec::new();
    let mut open = vec![Path::new(env!("CARGO_MANIFEST_DIR")).join("../../corpus")];
    while let Some(directory) = open.pop() {
        for entry in fs::read_dir(&directory).expect("run `git submodule update --init`") {
            let path = entry.unwrap().path();
            if path.is_dir() {
                open.push(path);
            } else if path.extension().is_some_and(|e| e == extension) {
                found.push(path);
            }
        }
    }
    found.sort();
    found
}

/// Reads each file, cuts out each statement and hands it to `alone`, which
/// reads it on its own. Returns the numbers of files and statements.
fn check(
    extension: &str,
    format: Format,
    alone: impl Fn(&str, &Record, &Document, Option<usize>, &str) -> Vec<Record>,
) -> (usize, usize) {
    let (mut documents, mut statements) = (0, 0);
    for path in files(extension) {
        let Ok(text) = fs::read_to_string(&path) else {
            continue;
        };
        let Ok(document) = read(&text, format) else {
            continue;
        };
        let name = path.display();
        let spans = locate(&text, format, &document).unwrap_or_else(|| panic!("{name}"));
        documents += 1;
        for (i, spans) in spans.iter().enumerate() {
            let bundle = i.checked_sub(1);
            let records = bundle.map_or(&document.records, |b| &document.bundles[b].records);
            assert_eq!(spans.len(), records.len(), "{name}");
            for (span, record) in spans.iter().zip(records) {
                let read = alone(&text[span.clone()], record, &document, bundle, &text);
                assert!(read.contains(record), "{name}: {}", &text[span.clone()]);
                statements += 1;
            }
        }
    }
    (documents, statements)
}

/// The prefixes a statement sees.
fn prefixes(document: &Document, bundle: Option<usize>) -> provkit::Namespaces {
    match bundle {
        Some(b) => document.bundles[b]
            .namespaces
            .with_fallback(&document.namespaces),
        None => document.namespaces.clone(),
    }
}

#[test]
fn every_provn_statement_reads_the_same_on_its_own() {
    let counts = check("provn", Format::Provn, |cut, _, document, bundle, _| {
        let names = prefixes(document, bundle);
        let mut lines = vec!["document".to_owned()];
        lines.extend(
            names
                .default_namespace()
                .map(|iri| format!("default <{iri}>")),
        );
        lines.extend(
            names
                .iter()
                .map(|(prefix, iri)| format!("prefix {prefix} <{iri}>")),
        );
        lines.extend([cut.to_owned(), "endDocument".to_owned()]);
        let text = lines.join("\n");
        let document = read(&text, Format::Provn).unwrap_or_else(|e| panic!("{e}\n{text}"));
        assert_eq!(document.records.len(), 1, "{cut}");
        document.records
    });
    assert_eq!(counts, (612, 2398));
}

#[test]
fn every_json_record_reads_the_same_on_its_own() {
    let counts = check("json", Format::Json, |cut, record, document, bundle, _| {
        let names = prefixes(document, bundle);
        let mut prefix: Value = names
            .iter()
            .map(|(p, iri)| (p.to_owned(), json!(iri)))
            .collect::<serde_json::Map<_, _>>()
            .into();
        if let Some(iri) = names.default_namespace() {
            prefix["default"] = json!(iri);
        }
        let section = record.kind().name();
        // One of several objects under a key is cut out without the key.
        let text = if cut.starts_with('{') {
            let id = record.id().map_or("_:x".to_owned(), |id| {
                let mut names = names.clone();
                let prefix = names.ensure_prefix(id.namespace()).unwrap();
                format!("{prefix}:{}", id.local())
            });
            format!(
                "{{\"prefix\":{prefix},\"{section}\":{{{}:{cut}}}}}",
                json!(id)
            )
        } else {
            format!("{{\"prefix\":{prefix},\"{section}\":{{{cut}}}}}")
        };
        let document = read(&text, Format::Json).unwrap_or_else(|e| panic!("{e}\n{text}"));
        assert!(
            record.kind() == Kind::Membership || document.records.len() == 1,
            "{cut}"
        );
        document.records
    });
    assert_eq!(counts, (566, 1181));
}

#[test]
fn comments_strings_and_names_do_not_confuse_the_scan() {
    let text = r"document/**/
prefix ex <http://example.org/>
endDocument";
    assert!(
        read(text, Format::Provn).is_err(),
        "a name can hold / and *"
    );

    let text = r#"document // (
prefix ex <http://example.org/(>
/* entity(ex:no) */ entity(ex:a//b, [ex:k="a \" ) b", ex:l="""x " ( y""", ex:m='ex:q\)', ex:n="x"@en-GB//)
 , ex:o=-5//(
 ])
activity(ex:bundle, 2026-01-01T00:00:00Z/* ( */, -//)
)
ex:extension(ex:a, {("k", 1)})
used (ex:u\(;ex:bundle, -, -)
prov:mentionOf(ex:a, ex:b, ex:c)
bundle ex:prefix prefix document <http://d/> entity(document:x) wasDerivedFrom(document:x,document:x) endBundle
agent(ex:last)
endDocument"#;
    let document = read(text, Format::Provn).unwrap();
    let spans = locate(text, Format::Provn, &document).unwrap();
    let cut: Vec<Vec<&str>> = spans
        .iter()
        .map(|s| s.iter().map(|s| &text[s.clone()]).collect())
        .collect();
    assert_eq!(cut[0].len(), 5);
    assert!(cut[0][0].starts_with("entity(ex:a//b") && cut[0][0].ends_with("])"));
    assert!(cut[0][1].starts_with("activity(") && cut[0][1].ends_with("-//)\n)"));
    assert_eq!(cut[0][2], r"used (ex:u\(;ex:bundle, -, -)");
    assert_eq!(cut[0][4], "agent(ex:last)");
    assert_eq!(
        cut[1],
        [
            "entity(document:x)",
            "wasDerivedFrom(document:x,document:x)"
        ]
    );
}

#[test]
fn json_spans_hold_the_key_and_survive_odd_keys() {
    let text = "\u{FEFF}{\"prefix\": {\"ex\": \"http://e/\"}, \"entity\" : { \"ex:\\u0061\" :\n {} },
        \"hadMember\": {\"_:m\": {\"prov:collection\": \"ex:c\", \"prov:entity\": [\"ex:1\", \"ex:2\"]}},
        \"used\": {\"_:u\": [{\"prov:activity\": \"ex:x\"}, {\"prov:activity\": \"ex:y\"}]},
        \"bundle\": {\"ex:b\": {\"agent\": {\"ex:g\": {}}}}}";
    let document = read(text, Format::Json).unwrap();
    let spans = locate(text, Format::Json, &document).unwrap();
    let cut = |i: usize, n: usize| &text[spans[i][n].clone()];
    assert_eq!(cut(0, 0), "\"ex:\\u0061\" :\n {}");
    assert_eq!(spans[0][1], spans[0][2]);
    assert!(cut(0, 1).starts_with("\"_:m\""));
    assert_eq!(cut(0, 4), "{\"prov:activity\": \"ex:y\"}");
    assert_eq!(cut(1, 0), "\"ex:g\": {}");
}
