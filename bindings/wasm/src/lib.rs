//! The functions `provkit.js` calls. JavaScript writes UTF-8 text to the
//! buffer `provkit_input` gives, calls `provkit_validate`, and reads as many
//! bytes as that returns from `provkit_output`.
//!
//! The only unsafe part is the attribute that keeps the exported names.
#![allow(unsafe_code)]

use std::cell::RefCell;

use provkit::validate::validate;
use provkit_bindings_core::{Format, detail, position, read};
use serde_json::json;

thread_local! {
    static INPUT: RefCell<Vec<u8>> = const { RefCell::new(Vec::new()) };
    static OUTPUT: RefCell<String> = const { RefCell::new(String::new()) };
}

/// The address of a buffer of `len` bytes for the text.
#[unsafe(no_mangle)]
pub extern "C" fn provkit_input(len: usize) -> *mut u8 {
    INPUT.with_borrow_mut(|input| {
        input.clear();
        input.resize(len, 0);
        input.as_mut_ptr()
    })
}

/// Validates the text in the buffer and returns the length of the answer,
/// which is a report as [`provkit::validate::Report::to_json`] writes it or
/// an object with the member `error`. `format` is 0 to go by the text, 1 for
/// PROV-JSON and 2 for PROV-N. Unless `details` is 0, a report also has the
/// members of [`detail`].
#[unsafe(no_mangle)]
pub extern "C" fn provkit_validate(format: u32, details: u32) -> usize {
    let input = INPUT.with_borrow_mut(std::mem::take);
    // `TextEncoder` writes nothing but UTF-8.
    let text = String::from_utf8(input).unwrap_or_default();
    let answer = answer(&text, format, details != 0);
    let len = answer.len();
    OUTPUT.set(answer);
    len
}

/// The address of the last answer, in UTF-8.
#[unsafe(no_mangle)]
pub extern "C" fn provkit_output() -> *const u8 {
    OUTPUT.with_borrow(|output| output.as_ptr())
}

fn answer(text: &str, format: u32, details: bool) -> String {
    let format = match format {
        1 => Format::Json,
        2 => Format::Provn,
        _ => Format::of(text),
    };
    let document = match read(text, format) {
        Ok(document) => document,
        Err(error) => {
            let (line, column) = position(&error).unzip();
            return json!({"error": {
                "message": error.to_string(),
                "format": format.name(),
                "line": line,
                "column": column,
            }})
            .to_string();
        }
    };
    let report = validate(&document);
    let json = report.to_json(&document);
    if !details {
        return json;
    }
    // Both are JSON objects, and neither is empty.
    let detail = detail(text, format, &document, &report);
    format!("{},{}", &json[..json.len() - 1], &detail[1..])
}
