//! Reading for the Python and browser packages, and what a page needs beside
//! a validation report: where each statement is in the text.

mod detail;
mod locate;

pub use detail::detail;
pub use locate::locate;

use provkit::{Document, Error, json, provn};

/// A format the packages read.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Format {
    /// PROV-JSON.
    Json,
    /// PROV-N.
    Provn,
}

impl Format {
    /// The name the packages and the command line use.
    pub fn name(self) -> &'static str {
        match self {
            Format::Json => "json",
            Format::Provn => "provn",
        }
    }

    /// The format of that name.
    pub fn from_name(name: &str) -> Option<Format> {
        [Format::Json, Format::Provn]
            .into_iter()
            .find(|format| format.name() == name)
    }

    /// PROV-JSON for text that starts with `{`, and PROV-N for any other,
    /// so that its reader says what is wrong with text that is neither.
    pub fn of(text: &str) -> Format {
        let text = text.strip_prefix('\u{FEFF}').unwrap_or(text);
        if text
            .trim_start_matches([' ', '\t', '\r', '\n'])
            .starts_with('{')
        {
            Format::Json
        } else {
            Format::Provn
        }
    }
}

/// Reads `text` as the command line does, PROV-N under the default profile.
///
/// # Errors
///
/// As [`json::read`] and [`provn::read`].
pub fn read(text: &str, format: Format) -> Result<Document, Error> {
    match format {
        Format::Json => json::read(text),
        Format::Provn => provn::read(text),
    }
}

/// The line and column in `text`, both from 1, that `error` names.
pub fn position(error: &Error) -> Option<(usize, usize)> {
    match error {
        Error::Syntax { line, column, .. } | Error::At { line, column, .. } => {
            Some((*line, *column))
        }
        Error::Json(e) => e.line().zip(e.column()),
        Error::InRecord { error, .. } => position(error),
        // The position is only in the message, at its end.
        Error::JsonStructure { message, .. } => {
            let (_, tail) = message.rsplit_once(" at line ")?;
            let (line, column) = tail.split_once(" column ")?;
            Some((line.parse().ok()?, column.parse().ok()?))
        }
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_first_character_tells_the_format() {
        assert_eq!(Format::of("\u{FEFF} \n{\"entity\":{}}"), Format::Json);
        assert_eq!(Format::of("document endDocument"), Format::Provn);
        assert_eq!(Format::of(""), Format::Provn);
    }

    #[test]
    fn a_read_error_has_a_position() {
        let at = |text| position(&read(text, Format::of(text)).unwrap_err());
        assert_eq!(at("document\n  entity(ex:e)\nendDocument"), Some((2, 10)));
        assert_eq!(at("{\n  \"entity\": }"), Some((2, 13)));
        assert_eq!(at("{\n  \"entities\": {}}"), Some((2, 17)));
        assert_eq!(at("hello"), Some((1, 1)));
    }
}
