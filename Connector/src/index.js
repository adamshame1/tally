// A mailbox between Claude and the Tally app. Claude adds foods with the log_food tool; the app collects them, and they are deleted here.
// If the app shares its diary, the newest copy is kept here for the read_tally tool.
import { DurableObject } from "cloudflare:workers";

const VERSIONS = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"];
const MOST_WAITING = 1000;
const BIGGEST_DIARY = 500_000;

const grams = (what) => ({ type: ["number", "null"], minimum: 0, maximum: 5000, description: `Grams of ${what} in the whole amount eaten` });
const TOOL = {
  name: "log_food",
  title: "Log food in Tally",
  description:
    "Saves foods the user ate to their Tally calorie log. Use it when the user says they ate or drank something, or asks to log it. " +
    "Don't use it for questions about a food or for planned meals. Estimate anything the user didn't give. One entry per food, " +
    "with totals for the whole amount eaten. Call it once per meal: calling it again with the same foods logs them twice.",
  inputSchema: {
    type: "object",
    properties: {
      foods: {
        type: "array",
        minItems: 1,
        maxItems: 30,
        items: {
          type: "object",
          properties: {
            name: { type: "string", minLength: 1, maxLength: 120, description: 'Food with its amount, such as "Chicken rice, 1 plate"' },
            kcal: { type: "number", minimum: 0, maximum: 20000, description: "Calories in the whole amount eaten" },
            protein: grams("protein"),
            carbs: grams("carbohydrates, sugar included"),
            fat: grams("fat"),
            sugar: grams("sugar"),
          },
          required: ["name", "kcal"],
        },
      },
      eaten_at: {
        type: "string",
        description: "The user's local date and time as YYYY-MM-DDTHH:MM. Only when they ate at another time than now, such as yesterday; leave it out otherwise.",
      },
    },
    required: ["foods"],
  },
  annotations: { title: "Log food in Tally", readOnlyHint: false, destructiveHint: false, idempotentHint: false, openWorldHint: false },
};

const READ_TOOL = {
  name: "read_tally",
  title: "Read Tally",
  description:
    "Reads the user's Tally diary: foods eaten with calories and nutrients, daily goals, steps, calories burned, body weight and gym workouts. " +
    "Use it before answering anything that depends on what they ate, what they have left today, or their progress. " +
    "Days are the user's local dates, newest first, and `today` is the date when the app last sent them. Missing values are unknown, not zero. " +
    "Foods in `waiting` were logged by Claude but aren't in the app's totals yet, so add them yourself.",
  inputSchema: {
    type: "object",
    properties: { days: { type: "integer", minimum: 1, maximum: 30, description: "How many days to read, today included. 7 when left out." } },
  },
  annotations: { title: "Read Tally", readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false },
};

/** Reads the tool's input, or says what to fix. */
export function readFoods(input) {
  const list = input?.foods;
  if (!Array.isArray(list) || !list.length || list.length > 30) throw new Error("foods must be a list of 1 to 30 foods.");
  const eatenAt = input.eaten_at ?? null;
  if (eatenAt !== null && !/^\d{4}-\d\d-\d\dT\d\d:\d\d/.test(eatenAt)) throw new Error("eaten_at must look like 2026-12-30T19:30.");
  const amount = (food, key, most, needed) => {
    const value = food[key] ?? null;
    if (value === null && !needed) return null;
    if (typeof value !== "number" || !(value >= 0 && value <= most)) throw new Error(`${key} must be a number from 0 to ${most}.`);
    return value;
  };
  return list.map((food) => {
    const name = typeof food?.name === "string" ? food.name.replace(/\s+/g, " ").trim().slice(0, 120) : "";
    if (!name) throw new Error("Every food needs a name.");
    return {
      id: crypto.randomUUID(),
      name,
      kcal: amount(food, "kcal", 20000, true),
      protein: amount(food, "protein", 5000),
      carbs: amount(food, "carbs", 5000),
      fat: amount(food, "fat", 5000),
      sugar: amount(food, "sugar", 5000),
      eatenAt: eatenAt?.slice(0, 16) ?? null,
      loggedAt: Date.now(),
    };
  });
}

export class Mailbox extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec("create table if not exists settings (name text primary key, value text)");
    this.sql.exec("create table if not exists foods (id text primary key, food text not null)");
  }

  key() {
    return this.sql.exec("select value from settings where name = 'key'").toArray()[0]?.value ?? null;
  }

  isSetUp() {
    return this.key() !== null;
  }

  /** Makes the private key. Works once, so nobody can take over a mailbox that is in use. */
  setUp() {
    if (this.isSetUp()) return null;
    const key = btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(32)))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
    this.sql.exec("insert into settings values ('key', ?)", key);
    return key;
  }

  opens(key) {
    const real = this.key();
    if (!real || key.length !== real.length) return false;
    const text = new TextEncoder();
    return crypto.subtle.timingSafeEqual(text.encode(key), text.encode(real));
  }

  add(foods) {
    const waiting = this.sql.exec("select count(*) as n from foods").one().n;
    if (waiting + foods.length > MOST_WAITING) return false;
    for (const food of foods) this.sql.exec("insert into foods values (?, ?)", food.id, JSON.stringify(food));
    return true;
  }

  waiting() {
    return this.sql.exec("select food from foods order by rowid").toArray().map((row) => JSON.parse(row.food));
  }

  /** Keeps the app's newest diary, or deletes it when there is none. */
  saveDiary(diary) {
    this.sql.exec("delete from settings where name = 'diary'");
    if (diary !== null) this.sql.exec("insert into settings values ('diary', ?)", JSON.stringify({ savedAt: Date.now(), diary }));
  }

  diary() {
    const text = this.sql.exec("select value from settings where name = 'diary'").toArray()[0]?.value;
    return text ? JSON.parse(text) : null;
  }

  collected(ids) {
    for (const id of ids) this.sql.exec("delete from foods where id = ?", id);
  }
}

const json = (value, status = 200) => Response.json(value, { status, headers: { "Cache-Control": "no-store" } });
const missing = () => json({ error: "Not found" }, 404);

async function callTool(params, mailbox) {
  const say = (text, isError = false) => ({ content: [{ type: "text", text }], isError });
  let foods;
  try {
    foods = readFoods(params.arguments);
  } catch (error) {
    return say(`Nothing was logged. ${error.message}`, true);
  }
  if (!(await mailbox.add(foods))) return say("Nothing was logged: too many foods are waiting. Ask the user to open the Tally app, which collects them.", true);
  const total = Math.round(foods.reduce((sum, food) => sum + food.kcal, 0));
  return say(`Saved ${foods.map((food) => food.name).join("; ")}: ${total} kcal in total. The Tally app adds it the next time it's opened.`);
}

async function readTally(params, mailbox) {
  const say = (text, isError = false) => ({ content: [{ type: "text", text }], isError });
  const saved = await mailbox.diary();
  if (!saved) return say("Tally isn't sharing its diary yet. Ask the user to open Tally, go to Settings, Claude connector, and turn on Let Claude read Tally.", true);
  const asked = params.arguments?.days ?? 7;
  if (!Number.isInteger(asked) || asked < 1 || asked > 30) return say("days must be a whole number from 1 to 30.", true);
  const { days = [], workouts = [], weights = [], today, ...rest } = saved.diary;
  const first = new Date(Date.parse(`${today}T00:00:00Z`) - (asked - 1) * 86_400_000).toISOString().slice(0, 10);
  const recent = (list) => list.filter((item) => item.date >= first);
  const waiting = (await mailbox.waiting()).map(({ id, ...food }) => food);
  return say(JSON.stringify({
    last_updated: new Date(saved.savedAt).toISOString(),
    minutes_since_update: Math.round((Date.now() - saved.savedAt) / 60_000),
    today, ...rest, days: recent(days), weights: recent(weights), workouts: recent(workouts), waiting,
  }));
}

/** The Model Context Protocol over plain HTTP: one JSON question, one JSON answer, nothing kept between them. */
async function answer(message, mailbox) {
  const { id, method, params } = message ?? {};
  if (typeof method !== "string") return { jsonrpc: "2.0", id: id ?? null, error: { code: -32600, message: "Invalid request" } };
  if (id === undefined) return null; // A notification needs no answer.
  const result = (value) => ({ jsonrpc: "2.0", id, result: value });
  switch (method) {
    case "initialize":
      return result({
        protocolVersion: VERSIONS.includes(params?.protocolVersion) ? params.protocolVersion : VERSIONS[0],
        capabilities: { tools: {} },
        serverInfo: { name: "adam-foods", title: "Tally", version: "1.1.0" },
      });
    case "ping":
      return result({});
    case "tools/list":
      return result({ tools: [TOOL, READ_TOOL] });
    case "tools/call":
      if (params?.name === READ_TOOL.name) return result(await readTally(params, mailbox));
      if (params?.name !== TOOL.name) return { jsonrpc: "2.0", id, error: { code: -32602, message: "Unknown tool" } };
      return result(await callTool(params, mailbox));
    default:
      return { jsonrpc: "2.0", id, error: { code: -32601, message: "Method not found" } };
  }
}

function page(body, status = 200) {
  return new Response(
    `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><meta name="robots" content="noindex"><title>Tally and Claude</title>
<style>body{font:17px/1.5 system-ui,sans-serif;max-width:34rem;margin:12vh auto;padding:0 20px;color-scheme:light dark}h1{font-size:1.6rem;line-height:1.2}
button{font:inherit;padding:.6em 1.1em;border:0;border-radius:10px;background:#c94021;color:#fff;cursor:pointer}code{display:block;padding:12px;margin:16px 0;border:1px solid #8886;border-radius:10px;overflow-wrap:anywhere;user-select:all}</style>
${body}</html>`,
    { status, headers: { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store", "Referrer-Policy": "no-referrer", "X-Frame-Options": "DENY" } },
  );
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const [first, action, ...rest] = url.pathname.split("/").filter(Boolean);
    const mailbox = env.MAILBOX.get(env.MAILBOX.idFromName("mine"));

    if (!first) {
      if (await mailbox.isSetUp()) return page("<h1>This connector is set up</h1><p>Its private link is in the Tally app: Settings, Claude connector, Copy link for Claude. If you lost it, delete this Worker in Cloudflare and set it up again.</p>");
      return page('<h1>Connect Claude to Tally</h1><p>This makes your private link. It is shown once, so have your iPhone ready.</p><form method="post" action="/setup"><button>Make my private link</button></form>');
    }
    if (first === "setup" && !action) {
      if (request.method !== "POST") return Response.redirect(url.origin, 303);
      const key = await mailbox.setUp();
      if (!key) return Response.redirect(url.origin, 303);
      return page(`<h1>Your private link</h1><code id="link">${url.origin}/${key}</code><button onclick="navigator.clipboard.writeText(document.getElementById('link').textContent).then(()=>this.textContent='Copied')">Copy link</button>
<p>In Tally, open Settings, Claude connector, and tap Paste. Do it before you close this page: the link isn't shown again.</p><p>Keep it to yourself. Anyone who has it can add foods to your log, and read your diary if you share it with Claude.</p>`);
    }

    // Everything else needs the key. A wrong one looks the same as a page that doesn't exist.
    if (rest.length || first.length > 100 || !(await mailbox.opens(first))) return missing();
    if (action === "foods" && request.method === "GET") return json({ foods: await mailbox.waiting(), readsDiary: true });
    if (action === "diary" && request.method === "POST") {
      const text = await request.text();
      if (text.length > BIGGEST_DIARY) return json({ error: "The diary is too big" }, 413);
      let diary;
      try { diary = JSON.parse(text); } catch { return json({ error: "Not JSON" }, 400); }
      const fits = diary === null || (/^\d{4}-\d\d-\d\d$/.test(diary?.today) && ["days", "weights", "workouts"].every((key) => Array.isArray(diary[key])));
      if (!fits) return json({ error: "Not a diary" }, 400);
      await mailbox.saveDiary(diary);
      return json({ ok: true });
    }
    if (action === "done" && request.method === "POST") {
      const ids = (await request.json().catch(() => null))?.ids;
      if (!Array.isArray(ids) || ids.length > MOST_WAITING || !ids.every((id) => typeof id === "string")) return json({ error: "ids must be a list" }, 400);
      await mailbox.collected(ids);
      return json({ ok: true });
    }
    if (action === "mcp") {
      if (request.method !== "POST") return new Response(null, { status: 405, headers: { Allow: "POST" } });
      const message = await request.json().catch(() => undefined);
      if (message === undefined) return json({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "Parse error" } }, 400);
      if (Array.isArray(message)) {
        const answers = [];
        for (const one of message.slice(0, 20)) answers.push(await answer(one, mailbox));
        const kept = answers.filter(Boolean);
        return kept.length ? json(kept) : new Response(null, { status: 202 });
      }
      const reply = await answer(message, mailbox);
      return reply ? json(reply) : new Response(null, { status: 202 });
    }
    return missing();
  },
};
