import { createHash } from "node:crypto";
import sources from "./fixtures/sources.json";
import { expect, it } from "vitest";
import { evaluate } from "./evaluate";
import cases from "./fixtures/questions.json";

it("corpus", () => {
  const r = evaluate("audit", cases);
  expect(r.counts).toEqual([15,10,10,10,5]);
  for (const category of new Set(cases.map(c => c.category))) {
    expect(new Set(cases.filter(c => c.category === category).map(c => c.language)))
      .toEqual(new Set(["pt", "en"]));
  }
});

it("keeps holdout out of development", () => {
  expect(evaluate("dev", cases).counts).toEqual([12,8,8,8,4]);
  expect(evaluate("holdout", cases).counts).toEqual([3,2,2,2,1]);
  expect(() => evaluate("remote", cases)).toThrow();
});

it("rejects duplicate, unlabeled or ungrounded cases", () => {
  const first = cases[0]!;
  for (const patch of [
    {rubric:" "}, {language:"es"}, {category:"unknown"}, {split:"train"},
    {expected:[]}, {expected:[{...first.expected[0]!, locator:"missing"}]},
    {expected:[{...first.expected[0]!, revision:cases[1]!.expected[0]!.revision}]},
  ]) {
    expect(() => evaluate("audit", [{...first,...patch}])).toThrow();
  }
  expect(() => evaluate("audit", [first, first])).toThrow();
  expect(() => evaluate("audit", [first, {...cases[1]!, question:first.question.toUpperCase()}])).toThrow();
});

it("freezes unseen questions, labels and related passages together", () => {
  const reserved = cases.filter(c => c.split === "holdout");
  const evidence = sources.filter(s => reserved.some(c =>
    c.inputs.includes(s.revision) || c.expected.some(e => e.source === s.source)));
  expect(createHash("sha256").update(JSON.stringify([reserved, evidence])).digest("hex"))
    .toBe("05007ac84e012aea16507c2174c32ac90d55a389d23f08d46ef192a1b91e8963");
  const dev = evaluate("dev", cases);
  for (const c of reserved) expect(dev.ids).not.toContain(c.id);
});

it("keeps the March Lua filing out of February knowledge across all sources", () => {
  const february = cases.find(c => c.question.startsWith("Qual era a verba da Lua"))!;
  const lua = sources.filter(s => /\bLua\b/i.test(s.text));
  expect(lua.filter(s => s.knownFrom <= february.knownAt).map(s => s.revision))
    .toEqual(february.expected.map(ref => ref.revision));
  const filing = lua.find(s => s.text.includes("was filed"));
  expect(filing).toMatchObject({
    effectiveFrom: "2026-03-01T00:00:00.000Z",
    knownFrom: "2026-03-01T00:00:00.000Z",
  });
});
