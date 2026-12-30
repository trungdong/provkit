"""The package gives the answers of the command line, over the corpus."""

import json
import os
import subprocess
from pathlib import Path

import provkit
import pytest

ROOT = Path(__file__).resolve().parents[3]
CORPUS = ROOT / "corpus"
FILES = sorted([*CORPUS.rglob("*.json"), *CORPUS.rglob("*.provn")])

CYCLE = """document
prefix ex <http://example.org/>
entity(ex:a)
entity(ex:b)
wasDerivedFrom(ex:a, ex:b)
wasDerivedFrom(ex:b, ex:a)
endDocument"""


def cli(*arguments):
    target = Path(os.environ.get("CARGO_TARGET_DIR", ROOT / "target"))
    command = os.environ.get("PROVKIT_CLI", target / "release" / "provkit")
    return subprocess.run(
        [command, "validate", *arguments], capture_output=True, encoding="utf-8"
    )


def given(path):
    """The package's report as JSON, or None for a file it does not read."""
    try:
        text = path.read_bytes().decode("utf-8")
        return provkit.validate(text, path.suffix[1:])
    except ValueError:
        return None


def test_every_report_is_the_one_of_the_command_line():
    run = cli("--json", *FILES)
    expected = {}
    for report in json.loads(run.stdout):
        expected[report.pop("file")] = report
    assert (len(FILES), len(expected)) == (1323, 1178)
    invalid = 0
    for path in FILES:
        report = given(path)
        got = report and json.loads(report.to_json())
        assert got == expected.get(str(path)), path
        if report:
            assert report.is_valid == got["valid"], path
            invalid += not report.is_valid
    assert invalid > 100


def test_the_text_is_the_one_of_the_command_line(tmp_path):
    path = tmp_path / "cycle.provn"
    path.write_text(CYCLE)
    run = cli(path)
    assert run.returncode == 1
    assert run.stdout == f"{path}: {provkit.validate(CYCLE)}\n"


def test_a_failure_holds_its_rule_statements_and_chain():
    report = provkit.validate(CYCLE)
    assert not report.is_valid
    assert not report.truncated
    (failure,) = report.failures
    assert failure.rule == 42
    assert failure.clause.text == "Constraint 42"
    assert failure.cause == "order-cycle"
    assert failure.bundle is None
    assert [s.index for s in failure.statements] == [0, 1, 2, 3]
    assert failure.statements[2].text.startswith("wasDerivedFrom(ex:a, ex:b")
    assert [step.strict for step in failure.chain][:2] == [True, True]


def test_a_valid_document():
    report = provkit.validate("document endDocument")
    assert report.is_valid
    assert report.failures == ()
    assert str(report) == "valid"


def test_what_is_not_prov_is_an_error():
    with pytest.raises(ValueError, match="line 2, column 8"):
        provkit.validate("document\nentity(")
    with pytest.raises(ValueError, match="line 1 column"):
        provkit.validate("{")
    with pytest.raises(ValueError, match="'json' or 'provn'"):
        provkit.validate(CYCLE, "xml")
    with pytest.raises(TypeError, match="not bytes"):
        provkit.validate(CYCLE.encode())


def test_a_document_of_the_prov_package():
    model = pytest.importorskip("prov.model")
    document = model.ProvDocument()
    document.add_namespace("ex", "http://example.org/")
    bundle = document.bundle("ex:b")
    assert provkit.validate(document).is_valid
    bundle.entity("ex:a")
    bundle.entity("ex:b")
    bundle.wasDerivedFrom("ex:a", "ex:b")
    bundle.wasDerivedFrom("ex:b", "ex:a")
    (failure,) = provkit.validate(document).failures
    assert failure.bundle == "http://example.org/b"
    with pytest.raises(TypeError, match="text only"):
        provkit.validate(document, "json")
