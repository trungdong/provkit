// The validator of provkit for JavaScript, in a browser or in Node.
//
//     import { load } from "./provkit.js";
//     const provkit = await load();
//     const report = provkit.validate(text);
//     report.valid; report.failures[0]?.message;

/** Text that is not a PROV document. `line` and `column` count from 1. */
export class ProvError extends Error {
  constructor({ message, format, line, column }) {
    super(message);
    this.name = "ProvError";
    Object.assign(this, { format, line, column });
  }
}

const FORMATS = { json: 1, provn: 2 };

/**
 * Loads the validator. `source` is the content of `provkit.wasm` as an
 * ArrayBuffer, a typed array or a WebAssembly.Module, or the address to
 * fetch it from. By default that is `provkit.wasm` beside this file.
 */
export async function load(source = new URL("provkit.wasm", import.meta.url)) {
  if (typeof source === "string" || source instanceof URL) {
    if (String(source).startsWith("file:") && globalThis.process?.versions?.node) {
      const { readFile } = await import("node:fs/promises");
      source = await readFile(new URL(source));
    } else {
      const response = await fetch(source);
      if (!response.ok) throw new Error(`${response.status} for ${source}`);
      source = await response.arrayBuffer();
    }
  }
  const module = source instanceof WebAssembly.Module ? source : await WebAssembly.compile(source);
  let { exports } = await WebAssembly.instantiate(module);

  /**
   * Validates PROV-JSON or PROV-N text and returns the report, the object
   * `Report::to_json` describes. `format` is "json" or "provn", and without
   * it the first character decides. With `details` the report also says
   * where the statements of each failure are in `text`.
   */
  function validate(text, { format, details = false } = {}) {
    if (format != null && !Object.hasOwn(FORMATS, format)) {
      throw new RangeError(`format must be "json" or "provn", not ${format}`);
    }
    const bytes = new TextEncoder().encode(text);
    let answer;
    try {
      const input = exports.provkit_input(bytes.length);
      new Uint8Array(exports.memory.buffer, input, bytes.length).set(bytes);
      const length = exports.provkit_validate(FORMATS[format] ?? 0, details ? 1 : 0);
      const output = new Uint8Array(exports.memory.buffer, exports.provkit_output(), length);
      answer = JSON.parse(new TextDecoder().decode(output));
    } catch (error) {
      // Out of memory or a bug stops the instance for good, so start afresh.
      exports = new WebAssembly.Instance(module).exports;
      throw error;
    }
    if (answer.error) throw new ProvError(answer.error);
    return answer;
  }

  return { validate };
}
