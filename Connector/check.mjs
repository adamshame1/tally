// Checks the connector the way Claude and the app use it.
// Start it with `npx wrangler dev --port 8799`, then: npm install --no-save @modelcontextprotocol/sdk && node check.mjs http://localhost:8799
import assert from "node:assert/strict";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StreamableHTTPClientTransport } from "@modelcontextprotocol/sdk/client/streamableHttp.js";

const site = process.argv[2];
const get = async (path) => (await fetch(site + path)).json();
assert.match(await (await fetch(site)).text(), /Make my private link/);
assert.equal((await fetch(`${site}/setup`, { redirect: "manual" })).status, 303, "opening the page doesn't use up the link");
const shown = await (await fetch(`${site}/setup`, { method: "POST" })).text();
const link = shown.match(/id="link">([^<]+)</)[1], key = new URL(link).pathname;
assert.match(key, /^\/[A-Za-z0-9_-]{43}$/);
assert.doesNotMatch(await (await fetch(`${site}/setup`, { method: "POST" })).text(), /id="link"/, "the link is given once");
for (const path of [`/${"x".repeat(43)}/foods`, "/foods", "/.well-known/oauth-protected-resource", `${key}/other`, `${key}/foods/more`]) assert.equal((await fetch(site + path)).status, 404, path);

const claude = new Client({ name: "check", version: "1" });
await claude.connect(new StreamableHTTPClientTransport(new URL(`${site}${key}/mcp`)));
const { tools } = await claude.listTools();
assert.deepEqual(tools.map((t) => t.name), ["log_food", "read_tally"]);
const log = (args) => claude.callTool({ name: "log_food", arguments: args });
const good = await log({ foods: [{ name: "Chicken rice, 1 plate", kcal: 617, protein: 25, carbs: 76, fat: 23, sugar: 3 }, { name: "Kopi", kcal: 110 }] });
assert.ok(!good.isError && /727 kcal/.test(good.content[0].text));
await log({ foods: [{ name: "Laksa", kcal: 590 }], eaten_at: "2026-12-29T12:30" });
for (const bad of [{}, { foods: [] }, { foods: [{ name: "Tea" }] }, { foods: [{ name: " ", kcal: 1 }] }, { foods: [{ name: "Tea", kcal: -1 }] }, { foods: [{ name: "Tea", kcal: "5" }] }, { foods: [{ name: "Tea", kcal: 5 }], eaten_at: "lunch" }])
  assert.ok((await log(bad)).isError, JSON.stringify(bad));

const { foods } = await get(`${key}/foods`);
assert.deepEqual(foods.map((f) => f.name), ["Chicken rice, 1 plate", "Kopi", "Laksa"]);
assert.equal(foods[2].eatenAt, "2026-12-29T12:30");
assert.equal((await get(`${key}/foods`)).foods.length, 3, "kept until the app says it has them");
const done = (ids) => fetch(`${site}${key}/done`, { method: "POST", body: JSON.stringify({ ids }) });
await done([foods[0].id]);
assert.deepEqual((await get(`${key}/foods`)).foods.map((f) => f.name), ["Kopi", "Laksa"]);
assert.equal((await done("all")).status, 400);
await done(foods.map((f) => f.id));
assert.deepEqual((await get(`${key}/foods`)).foods, []);

// The diary.
const read = async (args = {}) => { const answer = await claude.callTool({ name: "read_tally", arguments: args }); return { ...answer, text: answer.content[0].text }; };
const share = (body) => fetch(`${site}${key}/diary`, { method: "POST", body: typeof body === "string" ? body : JSON.stringify(body) });
assert.ok((await read()).isError, "nothing shared yet");
const day = (date) => ({ date, kcal: 1800, foods: [{ time: "12:30", name: "Laksa", kcal: 590 }] });
const diary = { today: "2027-01-01", goals: { kcal: 2000 }, days: ["2027-01-01", "2026-12-31", "2026-12-20"].map(day), weights: [{ date: "2026-12-26", kg: 70 }], workouts: [{ date: "2026-12-25", title: "Push" }] };
assert.equal((await share(diary)).status, 200);
await log({ foods: [{ name: "Kopi", kcal: 110 }] });
const week = JSON.parse((await read()).text);
assert.deepEqual(week.days.map((d) => d.date), ["2027-01-01", "2026-12-31"]);
assert.deepEqual([week.weights.length, week.workouts.length, week.goals.kcal, week.minutes_since_update, week.waiting[0].name], [1, 0, 2000, 0, "Kopi"]);
assert.equal(JSON.parse((await read({ days: 30 })).text).days.length, 3);
assert.ok((await read({ days: 0 })).isError && (await read({ days: 31 })).isError);
for (const [bad, status] of [["{", 400], [{ today: "x" }, 400], [`"${"x".repeat(500_001)}"`, 413]]) assert.equal((await share(bad)).status, status);
assert.equal((await fetch(`${site}/${"x".repeat(43)}/diary`, { method: "POST", body: "null" })).status, 404, "the diary needs the key");
assert.ok(!(await read()).isError, "bad diaries don't replace a good one");
assert.equal((await share(null)).status, 200);
assert.ok((await read()).isError, "erased");
assert.equal((await get(`${key}/foods`)).readsDiary, true);
await claude.close();
console.log("connector: all checks passed");
