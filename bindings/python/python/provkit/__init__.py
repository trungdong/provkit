"""Validates W3C PROV records against PROV-CONSTRAINTS.

>>> import provkit
>>> report = provkit.validate('''document
...   prefix ex <http://example.org/>
...   entity(ex:a)
...   wasDerivedFrom(ex:a, ex:a)
... endDocument''')
>>> report.is_valid
False
>>> report.failures[0].rule
42
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from typing import TYPE_CHECKING, Any, Literal

from . import _provkit

if TYPE_CHECKING:
    from prov.model import ProvDocument

__all__ = ["Failure", "Report", "Rule", "Statement", "Step", "validate"]


@dataclass(frozen=True)
class Rule:
    """A clause of the specification."""

    text: str
    """As the specification cites it, such as ``Constraint 24``."""
    number: int | None
    """Its number in PROV-CONSTRAINTS, if it has one."""
    name: str
    url: str


@dataclass(frozen=True)
class Statement:
    """A statement of the document."""

    index: int
    """Its position in the top level or its bundle, from 0."""
    text: str
    """In PROV-N, with ``...`` for its attributes."""


@dataclass(frozen=True)
class Step:
    """A step of the explanation of a failure."""

    rule: Rule
    text: str
    strict: bool | None
    """For a step of an ordering cycle, whether it rules out "at the same
    time". ``None`` for any other step."""
    statements: tuple[int, ...]
    """The ``index`` of each statement the step follows from."""


@dataclass(frozen=True)
class Failure:
    """One reason a document is invalid."""

    clause: Rule
    """The rule that is broken."""
    cause: str
    """The kind of failure, such as ``order-cycle`` or ``conflict``."""
    message: str
    statements: tuple[Statement, ...]
    """The statements that together cause the failure."""
    chain: tuple[Step, ...]
    """How the statements lead to it."""
    bundle: str | None
    """The IRI of the bundle it is in, or ``None`` for the top level."""

    @property
    def rule(self) -> int | None:
        """The number of the rule in PROV-CONSTRAINTS, if it has one."""
        return self.clause.number


@dataclass(frozen=True)
class Report:
    """The answer to one validation. ``str(report)`` explains it."""

    failures: tuple[Failure, ...]
    truncated: bool
    """Whether there may be more failures than ``failures`` holds."""
    _json: str = field(repr=False)
    _text: str = field(repr=False)

    @property
    def is_valid(self) -> bool:
        return not self.failures

    def to_json(self) -> str:
        """The report as ``provkit validate --json`` prints it, for one file."""
        return self._json

    def __str__(self) -> str:
        return self._text


def validate(
    text: str | ProvDocument, format: Literal["json", "provn"] | None = None
) -> Report:
    """Validates PROV-JSON or PROV-N text, or a ``prov.model.ProvDocument``.

    Without ``format``, text that starts with ``{`` is PROV-JSON and any other
    text is PROV-N. A ``ProvDocument`` is validated as the PROV-JSON it
    serialises to. Raises ``ValueError`` for text that is not a PROV document.
    """
    if not isinstance(text, str):
        serialize = getattr(text, "serialize", None)
        if serialize is None:
            raise TypeError(
                f"expected a str or a ProvDocument, not {type(text).__name__}"
            )
        if format is not None:
            raise TypeError("format is for text only")
        text, format = serialize(format="json"), "json"
    as_json, as_text = _provkit.validate(text, format)
    report = json.loads(as_json)
    return Report(
        failures=tuple(_failure(failure) for failure in report["failures"]),
        truncated=report["truncated"],
        _json=as_json,
        _text=as_text,
    )


def _failure(failure: dict[str, Any]) -> Failure:
    instance = failure["instance"]
    return Failure(
        clause=Rule(**failure["rule"]),
        cause=failure["cause"],
        message=failure["message"],
        statements=tuple(Statement(**s) for s in failure["statements"]),
        chain=tuple(
            Step(Rule(**s["rule"]), s["text"], s["strict"], tuple(s["statements"]))
            for s in failure["chain"]
        ),
        bundle=instance and instance["id"],
    )
