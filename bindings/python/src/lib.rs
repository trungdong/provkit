//! The compiled half of the Python package `provkit`.

use provkit::validate::validate as check;
use provkit_bindings_core::{Format, read};
use pyo3::exceptions::PyValueError;
use pyo3::prelude::*;

/// Validates `text` and returns the report as JSON and as text.
#[pyfunction]
fn validate(py: Python<'_>, text: &str, format: Option<&str>) -> PyResult<(String, String)> {
    let format = match format {
        None => Format::of(text),
        Some(name) => Format::from_name(name).ok_or_else(|| {
            PyValueError::new_err(format!("format must be 'json' or 'provn', not {name:?}"))
        })?,
    };
    py.detach(|| {
        let document = read(text, format)?;
        let report = check(&document);
        Ok((
            report.to_json(&document),
            report.display(&document).to_string(),
        ))
    })
    .map_err(|error: provkit::Error| PyValueError::new_err(error.to_string()))
}

#[pymodule]
#[pyo3(name = "_provkit")]
fn provkit_module(module: &Bound<'_, PyModule>) -> PyResult<()> {
    module.add_function(wrap_pyfunction!(validate, module)?)
}
