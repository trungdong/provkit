//! `provkit validate`.

use std::fmt::Write as _;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use anyhow::{Context, Result, ensure};
use clap::Args;
use provkit::validate::Validator;

use crate::format::Format;
use crate::{read_document, shown, write_stdout};

#[derive(Args)]
pub(crate) struct ValidateArgs {
    /// Files to validate, or - for standard input.
    #[arg(required = true, value_name = "FILE")]
    files: Vec<PathBuf>,
    /// Input format of every file; otherwise the extension, then the
    /// content, decide.
    #[arg(short = 'f', long = "from", value_enum)]
    from: Option<Format>,
    /// Print a JSON array with one object for each file that could be read.
    #[arg(long)]
    json: bool,
    /// Report at most this many problems for each file.
    #[arg(long, value_name = "N", default_value_t = 100)]
    max: usize,
    /// Leave out the rules of PROV-LINKS, so that only PROV-CONSTRAINTS
    /// decides and mentionOf never makes a document invalid.
    #[arg(long)]
    no_links: bool,
}

/// Validates every file, whatever the others gave. The exit code is 2 when a
/// file could not be read, else 1 when a document is invalid, else 0.
pub(crate) fn run(args: &ValidateArgs) -> Result<ExitCode> {
    let stdin = args.files.iter().filter(|p| *p == Path::new("-"));
    ensure!(stdin.count() < 2, "standard input can be given only once");
    let validator = Validator::new()
        .max_failures(args.max)
        .links(!args.no_links);
    let mut out = String::new();
    let mut objects = Vec::new();
    let (mut invalid, mut unread) = (false, false);
    for path in &args.files {
        let label = shown(path);
        let document = match read_document(path, args.from) {
            Ok(document) => document,
            Err(e) => {
                crate::report_error(&e);
                unread = true;
                continue;
            }
        };
        let report = validator.validate(&document);
        invalid |= !report.is_valid();
        if args.json {
            let report = report.to_json(&document);
            objects.push(format!("{{\"file\":{},{}", quoted(&label), &report[1..]));
        } else {
            let _ = writeln!(out, "{label}: {}", report.display(&document));
        }
    }
    if args.json {
        let _ = writeln!(out, "[{}]", objects.join(",\n"));
    }
    write_stdout(out.as_bytes()).context("<stdout>")?;
    Ok(ExitCode::from(match (unread, invalid) {
        (true, _) => 2,
        (false, true) => 1,
        (false, false) => 0,
    }))
}

/// `text` as a JSON string.
fn quoted(text: &str) -> String {
    let mut s = String::from("\"");
    for c in text.chars() {
        match c {
            '"' | '\\' => s.extend(['\\', c]),
            c if c < ' ' => {
                let _ = write!(s, "\\u{:04x}", u32::from(c));
            }
            c => s.push(c),
        }
    }
    s.push('"');
    s
}
