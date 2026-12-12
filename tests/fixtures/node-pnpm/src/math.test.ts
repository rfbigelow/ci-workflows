import assert from "node:assert/strict";
import { test } from "node:test";
import { add } from "./math.ts";

test("add", () => {
  assert.equal(add(1, 2), 3);
});
