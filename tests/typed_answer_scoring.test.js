const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");

const html = fs.readFileSync("index.html", "utf8");
const start = html.indexOf("function normalizeTypedAnswer(value){");
const end = html.indexOf("\nfunction startStandardSession", start);
assert.notEqual(start, -1, "typed-answer normalization helper must exist");
assert.notEqual(end, -1, "typed-answer scoring helpers must have a clear boundary");

const sandbox = {};
vm.runInNewContext(
  html.slice(start, end) + "\nthis.compareTypedAnswer = compareTypedAnswer;",
  sandbox
);
const compare = sandbox.compareTypedAnswer;

function expect(answer, expected, score, rating, hasAnswer = true) {
  const result = compare(answer, expected);
  assert.equal(result.score, score, `unexpected match score for ${JSON.stringify(answer)} vs ${JSON.stringify(expected)}`);
  assert.equal(result.rating, rating, `unexpected rating for ${JSON.stringify(answer)} vs ${JSON.stringify(expected)}`);
  assert.equal(result.hasAnswer, hasAnswer);
}

expect(" ŁÓDŹ! ", "lodz", 100, 3);
expect("Hello,   world!", "hello world", 100, 3);
expect("world hello", "hello world", 100, 3);
expect("house", "hous", 80, 2);
expect("house", "hou", 60, 1);
expect("house", "xyz", 0, 0);
expect("the red apple", "red apple", 80, 2);
expect("", "correct answer", 0, 0, false);
expect("   ", "correct answer", 0, 0, false);
expect("...", "correct answer", 0, 0, false);

console.log("Typed-answer scoring: 10 cases passed.");
