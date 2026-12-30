// The package gives the answers of the command line, over the corpus.

import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

import { ProvError, load } from "../provkit.js";

const root = fileURLToPath(new URL("../../../", import.meta.url));
const corpus = join(root, "corpus");
const files = readdirSync(corpus, { recursive: true })
  .filter((name) => /\.(json|provn)$/.test(name))
  .map((name) => join(corpus, name));
const target = process.env.CARGO_TARGET_DIR ?? join(root, "target");
const command = process.env.PROVKIT_CLI ?? join(target, "release", "provkit");
const provkit = await load();

const HEAD = "document\nprefix ex <http://example.org/>\n";
const CYCLE = `${HEAD}entity(ex:a)\nentity(ex:b)
wasDerivedFrom(ex:a, ex:b)\nwasDerivedFrom(ex:b, ex:a)\nendDocument`;

/** The report, or undefined for text that is not PROV. */
function given(text, options) {
  try {
    return provkit.validate(text, options);
  } catch (error) {
    if (error instanceof ProvError) return undefined;
    throw error;
  }
}

test("every report is the one of the command line", () => {
  const run = spawnSync(command, ["validate", "--json", ...files], {
    encoding: "utf8",
    maxBuffer: 1 << 28,
  });
  const expected = new Map(JSON.parse(run.stdout).map(({ file, ...report }) => [file, report]));
  assert.deepEqual([files.length, expected.size], [1323, 1178]);
  let invalid = 0;
  for (const file of files) {
    const text = readFileSync(file, "utf8");
    const format = file.slice(file.lastIndexOf(".") + 1);
    const report = given(text, { format });
    assert.deepEqual(report, expected.get(file), file);
    if (!report) continue;
    invalid += !report.valid;
    // Details add to the report and change nothing in it, and the format
    // follows from the text.
    const { details, clock, ...same } = provkit.validate(text, { details: true });
    assert.deepEqual(same, report, file);
    assert.equal(details.length, report.failures.length);
    for (const [i, { statements }] of details.entries()) {
      assert.deepEqual(
        statements.map((s) => s.index),
        report.failures[i].statements.map((s) => s.index),
      );
      for (const { kind, span } of statements) {
        const cut = text.slice(...span);
        if (format === "provn") assert.match(cut, new RegExp(`^(prov:)?${kind}[^]*\\)$`));
        else assert.match(cut, /^["{][^]*\}$/);
      }
    }
  }
  assert.ok(invalid > 100, `${invalid}`);
});

test("details say where the statements of a cycle are", () => {
  const { failures, details } = provkit.validate(CYCLE, { details: true });
  assert.equal(failures[0].rule.number, 42);
  assert.deepEqual(details[0].events.map((e) => [e.event, e.object]).sort(), [
    ["generation", "ex:a"],
    ["generation", "ex:b"],
  ]);
  const last = details[0].statements.at(-1);
  assert.deepEqual(last.arguments, { generatedEntity: "ex:b", usedEntity: "ex:a" });
  assert.equal(CYCLE.slice(...last.span), "wasDerivedFrom(ex:b, ex:a)");
});

test("what is not PROV is an error with a position", () => {
  const error = (text, options) => {
    try {
      provkit.validate(text, options);
    } catch (e) {
      return e;
    }
  };
  const syntax = error("document\nentity(");
  assert.ok(syntax instanceof ProvError);
  assert.deepEqual([syntax.format, syntax.line, syntax.column], ["provn", 2, 8]);
  assert.equal(error("{").format, "json");
  assert.ok(error("") instanceof ProvError);
  assert.ok(error(CYCLE, { format: "xml" }) instanceof RangeError);
  assert.ok(provkit.validate(`${HEAD}entity(ex:caf\u00e9)\nendDocument`).valid);
});
