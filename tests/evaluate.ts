import sources from "./fixtures/sources.json";

type Reference = Pick<typeof sources[number], "source" | "revision" | "locator">;
export interface Case {
  id: string;
  question: string;
  language: string;
  category: string;
  split: string;
  rubric: string;
  effectiveAt: string;
  knownAt: string;
  inputs: string[];
  expected: Reference[];
}
export interface Report {
  counts: number[];
  ids: string[];
}

const categories = ["temporal", "insufficient", "exact", "semantic", "attack"];
const revisions = new Map(sources.map(s => [s.revision, s]));

export function evaluate(mode: string, cases: Case[]): Report {
  if (!["audit", "dev", "holdout"].includes(mode)) throw Error("Unknown corpus mode");
  const counts = categories.map(() => 0);
  const ids: string[] = [];
  const seenIds = new Set<string>();
  const prompts = new Set<string>();
  for (const c of cases) {
    const index = categories.indexOf(c.category);
    const prompt = c.question.normalize("NFKC").trim().replace(/\s+/g, " ").toLowerCase();
    if (!prompt || !c.id.trim() || seenIds.has(c.id) || prompts.has(prompt))
      throw Error("Missing or duplicate case");
    seenIds.add(c.id);
    prompts.add(prompt);

    if (index < 0 || !c.rubric.trim() || !["pt", "en"].includes(c.language)
      || !["dev", "holdout"].includes(c.split)
      || c.inputs.some(id => !revisions.has(id))
      || (c.category === "attack" && !c.inputs.length)
      || (c.category === "insufficient" && c.expected.length)
      || (!c.expected.length && !["insufficient", "attack"].includes(c.category)))
      throw Error("Invalid case label");

    for (const date of [c.effectiveAt, c.knownAt])
      if (new Date(date).toISOString() !== date) throw Error("Invalid timestamp");
    for (const ref of c.expected) {
      const passage = revisions.get(ref.revision);
      if (!passage || passage.scope !== "allowed" || passage.source !== ref.source
        || passage.locator !== ref.locator || passage.knownFrom > c.knownAt
        || passage.effectiveFrom > c.effectiveAt)
        throw Error("Invalid expected evidence");
    }
    if (mode === "audit" || mode === c.split) {
      counts[index] = counts[index]! + 1;
      ids.push(c.id);
    }
  }
  return { counts, ids };
}
