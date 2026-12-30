#!/usr/bin/env python3
"""Turn PROV documents into the text format that `provcheck` reads.

  to_text.py a.provn b.json ...        PROV-N or PROV-JSON files, read by provkit
  to_text.py --jsonl < docs.jsonl      one PROV-JSON document per line, not through provkit

Files go through `provkit convert -t json`, so that names, times and optional
parameters are the ones provkit reads. $PROVKIT names the binary (default: the
release build in this repository, else the debug build, else `provkit`).

`mentionOf` is not in PROV-CONSTRAINTS; it is left out, with a note on standard
error. Times are written as xsd:dateTime values in UTC, so that two spellings of
one time are one constant. The meaning given to PROV-JSON here is not proved.
"""

import argparse
import datetime
import json
import os
import re
import subprocess
import sys
from pathlib import Path

PROV = "http://www.w3.org/ns/prov#"
XSD = "http://www.w3.org/2001/XMLSchema#"

# relation -> (has an identifier and attributes, parameters in the order of the specification)
RELATIONS = {
    "entity": (True, []),
    "activity": (True, ["startTime", "endTime"]),
    "agent": (True, []),
    "wasGeneratedBy": (True, ["entity", "activity", "time"]),
    "used": (True, ["activity", "entity", "time"]),
    "wasInformedBy": (True, ["informed", "informant"]),
    "wasStartedBy": (True, ["activity", "trigger", "starter", "time"]),
    "wasEndedBy": (True, ["activity", "trigger", "ender", "time"]),
    "wasInvalidatedBy": (True, ["entity", "activity", "time"]),
    "wasDerivedFrom": (True, ["generatedEntity", "usedEntity", "activity", "generation", "usage"]),
    "wasAttributedTo": (True, ["entity", "agent"]),
    "wasAssociatedWith": (True, ["activity", "agent", "plan"]),
    "actedOnBehalfOf": (True, ["delegate", "responsible", "activity"]),
    "wasInfluencedBy": (True, ["influencee", "influencer"]),
    "alternateOf": (False, ["alternate1", "alternate2"]),
    "specializationOf": (False, ["specificEntity", "generalEntity"]),
    "hadMember": (False, ["collection", "entity"]),
}
TIMES = {"time", "startTime", "endTime"}


def provkit():
    if "PROVKIT" in os.environ:
        return os.environ["PROVKIT"]
    root = Path(__file__).resolve().parents[2] / "target"
    for build in ("release", "debug"):
        if (root / build / "provkit").exists():
            return str(root / build / "provkit")
    return "provkit"


def field(text):
    """A field without tabs or line ends; different texts stay different."""
    return text.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n").replace("\r", "\\r")


def time(text):
    m = re.fullmatch(r"(-?\d{4,}-\d\d-\d\dT\d\d:\d\d:\d\d)(\.\d+)?(Z|[+-]\d\d:\d\d)?", text.strip())
    if not m:
        return text
    base, fraction, zone = m.groups()
    fraction = (fraction or "").rstrip("0").rstrip(".")
    if zone is None:
        return base + fraction
    try:
        moment = datetime.datetime.fromisoformat(base)
        if zone != "Z":
            hours, minutes = int(zone[1:3]), int(zone[4:6])
            shift = datetime.timedelta(hours=hours, minutes=minutes)
            moment = moment - shift if zone[0] == "+" else moment + shift
        return moment.isoformat() + fraction + "Z"
    except (ValueError, OverflowError):
        return text


class Instance:
    def __init__(self, prefixes):
        self.prefixes = prefixes
        self.blanks = {}

    def iri(self, name):
        prefix, colon, local = name.partition(":")
        if colon and prefix in self.prefixes:
            return self.prefixes[prefix] + local
        if not colon and "default" in self.prefixes:
            return self.prefixes["default"] + name
        return name

    def term(self, value):
        if isinstance(value, dict):
            value = value["$"]
        if value.startswith("_:"):
            return "_%d" % self.blanks.setdefault(value, len(self.blanks))
        return field("i" + self.iri(value))

    def attributes(self, record, formal):
        out = []
        for name, values in record.items():
            if name in formal:
                continue
            for value in values if isinstance(values, list) else [values]:
                iri = self.iri(name)
                key = "prov:" + iri[len(PROV):] if iri.startswith(PROV) else iri
                if isinstance(value, dict) and self.iri(value.get("type", "")) in (
                        XSD + "QName", PROV + "QUALIFIED_NAME"):
                    text = self.iri(value["$"])
                    text = "prov:" + text[len(PROV):] if text.startswith(PROV) else "<" + text
                else:
                    text = '"' + json.dumps(value, sort_keys=True)
                out += [field(key), field(text)]
        return out

    def lines(self, body):
        for relation, records in body.items():
            if relation in ("prefix", "bundle"):
                continue
            if relation not in RELATIONS:
                print(f"to_text: {relation} left out", file=sys.stderr)
                continue
            identified, parameters = RELATIONS[relation]
            for key, group in records.items():
                for record in group if isinstance(group, list) else [group]:
                    formal = ["prov:" + p for p in parameters]
                    rows = [record]
                    if relation == "hadMember" and isinstance(record.get("prov:entity"), list):
                        rows = [dict(record, **{"prov:entity": e}) for e in record["prov:entity"]]
                    for row in rows:
                        fields = [relation]
                        if identified:
                            blank = key.startswith("_:") and relation not in (
                                "entity", "activity", "agent")
                            fields.append(self.term(key) if not blank or key in self.used else "-")
                        for p, name in zip(parameters, formal):
                            value = row.get(name)
                            if value is None:
                                fields.append("-")
                            elif p in TIMES:
                                value = value["$"] if isinstance(value, dict) else value
                                fields.append(field("t" + time(value)))
                            else:
                                fields.append(self.term(value))
                        if identified:
                            attributes = self.attributes(row, formal)
                            if attributes:
                                fields += ["|"] + attributes
                        yield "\t".join(fields)

    def scan(self, body):
        """Blank names used as arguments: these are variables, any other blank key is `-`."""
        self.used = {
            value for relation, records in body.items() if relation in RELATIONS
            for group in records.values() for record in (group if isinstance(group, list) else [group])
            for p in RELATIONS[relation][1] if p not in TIMES
            for value in [record.get("prov:" + p)]
            if isinstance(value, str) and value.startswith("_:")}
        return self


def convert(label, document):
    def prefixes(body, outer):
        return {**outer, **body.get("prefix", {})}
    top = prefixes(document, {"prov": PROV, "xsd": XSD})
    yield "document\t" + field(label)
    yield from Instance(top).scan(document).lines(document)
    for name, group in document.get("bundle", {}).items():
        for body in group if isinstance(group, list) else [group]:
            yield "bundle\t" + field(Instance(top).iri(name))
            yield from Instance(prefixes(body, top)).scan(body).lines(body)


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--jsonl", action="store_true")
    parser.add_argument("files", nargs="*")
    options = parser.parse_args()
    failed = 0
    if options.jsonl:
        for number, line in enumerate(sys.stdin, 1):
            print("\n".join(convert(str(number), json.loads(line))))
    for path in options.files:
        run = subprocess.run([provkit(), "convert", "-t", "json", path], capture_output=True, text=True)
        if run.returncode:
            print(f"to_text: {path}: {run.stderr.strip()}", file=sys.stderr)
            failed = 1
            continue
        print("\n".join(convert(path, json.loads(run.stdout))))
    return failed


if __name__ == "__main__":
    sys.exit(main())
