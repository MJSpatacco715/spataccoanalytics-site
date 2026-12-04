/**
 * Spatacco Analytics: the scoring relay (Cloudflare Worker "ria-scorer").
 *
 * The Website Scorer and the Resume Parser on spataccoanalytics.com send
 * their requests here, and this adds the API key and passes them on. The key
 * never reaches a browser.
 *
 * It is not an open door. A request is passed on only if it is one of the
 * five requests those two tools make, for the one reader they use, within
 * the sizes they need, or the picture and look requests the scorer makes. Each visitor gets a daily allowance per tool, and the
 * whole relay has a daily ceiling, so the most anyone can cost in a day is
 * known in advance.
 *
 * Settings (Worker > Settings > Variables and Secrets):
 *   ANTHROPIC_API_KEY   secret, required
 *   LIMITS              KV namespace binding. Without it the request rules
 *                       still apply but nothing is counted.
 *   SCORES_PER_DAY      per visitor, website and LinkedIn scores each (default 8)
 *   LOOKUPS_PER_DAY     per visitor, a firm's name looked up for its website (default 8)
 *   RESUMES_PER_DAY     per visitor, resume reads (default 4)
 *   PROFILES_PER_DAY    per visitor, LinkedIn profiles scored in Individual mode (default 8)
 *   DAILY_TOTAL         all visitors together, every kind (default 300)
 *   TRUSTED_IPS         comma-separated addresses that are not counted
 *   BROWSER             Browser Run binding (Worker > Settings > Bindings). With it the relay
 *                       also takes a picture of a scored site's page; without it that one
 *                       request answers "not set up" and everything else is as it was.
 *   SHOTS_PER_DAY       per visitor, pictures taken (default 16; one kept is not counted)
 *   SHOTS_TOTAL         all visitors together, pictures taken (default 120)
 *   LOOKS_PER_DAY       per visitor, looks at a scored site's pictures for its Visual Design (default 8)
 *   OWNER_TOKEN         secret. With it set the relay also answers the owner's CRM, which sends it in
 *                       X-Owner-Token and asks for a site to be scored whole. Without it that door is shut.
 *   OWNER_PER_DAY       sites scored through the owner's door in a day (default 250)
 *   READER_TOKEN        secret. With it set the relay also answers the owner's CRM resume reader, which sends
 *                       it in X-Reader-Token. Without it that door is shut.
 *   READER_PER_DAY      resumes read through the CRM's door in a day (default 60)
 *
 * The source of truth is worker/ria-scorer.js in the site's repository.
 * It is deployed by pasting it into the Worker's editor (worker/README.md).
 */

const ALLOWED_ORIGINS = ["https://spataccoanalytics.com", "https://www.spataccoanalytics.com"];
const MODELS = ["claude-sonnet-5-5"];
const UPSTREAM = "https://api.anthropic.com/v1/messages";
const MAX_BODY_BYTES = 20 * 1024 * 1024; // a resume as up to 12 photos
const IMAGE_TYPES = ["image/jpeg", "image/png", "image/webp", "image/gif"];
const CONTACT = "https://spataccoanalytics.com/contact/";

// The five requests the tools make, told apart by how their instructions begin.
// (searches: the most web searches one request may run, six unless it says fewer.)
const KINDS = [
  { kind: "score", allowance: "SCORES_PER_DAY", search: true, fetch: true, maxTokens: 16000, maxText: 12000,
    starts: "You are a knowledgeable digital marketing consultant helping a financial advisor or RIA" },
  { kind: "linkedin", allowance: "SCORES_PER_DAY", search: true, maxTokens: 16000, maxText: 6000,
    starts: "Evaluate LinkedIn presence for a financial advisory firm." },
  // A firm's name typed into the scorer in place of its website: the sites it could mean.
  // Short, a few searches, and counted apart from the scores so that finding a firm does
  // not use one up.
  { kind: "find", allowance: "LOOKUPS_PER_DAY", search: true, searches: 5, maxTokens: 4000, maxText: 2500,
    starts: "Find the official website of a financial advisory firm from the name a visitor typed." },
  { kind: "repair", allowance: "SCORES_PER_DAY", search: false, maxTokens: 8000, maxText: 40000, format: true,
    starts: "The assessment below was meant to be a JSON object but does not parse." },
  { kind: "resume", allowance: "RESUMES_PER_DAY", search: false, maxTokens: 8000, maxText: 250000, images: 12,
    starts: "You are a resume parser for Spatacco Analytics." },
  // One person's LinkedIn profile (Individual mode, 2026-12-03): the PDF LinkedIn makes of it, with a screenshot of
  // its top if the visitor gives one. Nothing is searched or fetched, and the relay keeps none of it.
  { kind: "profile", allowance: "PROFILES_PER_DAY", search: false, maxTokens: 8000, maxText: 30000, format: true, docs: 1, images: 2,
    starts: "Score a financial professional's LinkedIn profile for Spatacco Analytics." },
];
const MAX_PDF_CHARS = 9 * 1024 * 1024; // a 6 MB PDF, as base64
// A website score may also open the site's own pages (the owner, 2026-11-30, of a score that said it "could not
// open the site's pages directly"). The limits are the relay's, whatever the page asks: a few pages, each cut short.
// (six: home, team, one advisor's own profile, contact, disclosures, writing. With five, a firm whose bios sit on
// profile pages had its Advisor Profiles read three different ways in five runs, 2026-12-01.)
const FETCH_TOOL = { type: "web_fetch_20260209", name: "web_fetch", max_uses: 6, max_content_tokens: 8000 };
const DEFAULTS = { SCORES_PER_DAY: 8, LOOKUPS_PER_DAY: 8, RESUMES_PER_DAY: 4, DAILY_TOTAL: 300, SHOTS_PER_DAY: 16, SHOTS_TOTAL: 120, LOOKS_PER_DAY: 8, OWNER_PER_DAY: 250, READER_PER_DAY: 60, PROFILES_PER_DAY: 8 };

// ---- a picture of a scored site's page ---------------------------------------------------------------------
// The scorer shows the site it scored. The request is { "shot": { "url": ..., "view": "desk" | "phone" } } and
// nothing else: a public https page by name, at one of two fixed sizes, answered as a JPEG. It is counted on its
// own allowance and its own ceiling, and a picture taken is kept a week, so the same page is not taken twice.
const SHOT_RULE = { allowance: "SHOTS_PER_DAY", total: "SHOTS_TOTAL" };
const SHOT_VIEWS = { desk: { width: 1280, height: 800 }, phone: { width: 390, height: 780 } };
const SHOT_KEEP_SECONDS = 60 * 60 * 24 * 7;
const SHOT_MAX_BYTES = 1500000;
const SHOT_STILL = "*,*::before,*::after{animation-duration:0s!important;animation-delay:0s!important;transition-duration:0s!important;transition-delay:0s!important}";
// A public site by its name: https, no address by number, no port, no sign-in, nothing local. Its address, or "".
export function publicPage(v) {
  if (typeof v !== "string" || v.length > 300) return "";
  let u;
  try { u = new URL(v); } catch { return ""; }
  const h = u.hostname.toLowerCase();
  if (u.protocol !== "https:" || u.port || u.username || u.password) return "";
  if (!/^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,24}$/.test(h)) return "";
  if (/(^|\.)(localhost|local|internal|lan|home|corp|test|invalid|example)$/.test(h)) return "";
  return u.origin + u.pathname + u.search;
}
export function shotAsk(input) {
  if (!isObject(input) || !("shot" in input)) return null;
  const bad = { error: "That is not a picture this tool takes." };
  const a = input.shot;
  if (!onlyKeys(input, ["shot"]) || !isObject(a) || !onlyKeys(a, ["url", "view"])) return bad;
  if (!Object.hasOwn(SHOT_VIEWS, a.view)) return bad;
  const url = publicPage(a.url);
  return url ? { url, view: a.view } : bad;
}
async function takeShot(env, ask) {
  // entrance animations are ended before the picture, or a page is caught half faded in
  const body = { url: ask.url, viewport: SHOT_VIEWS[ask.view], screenshotOptions: { type: "jpeg", quality: 72 },
    gotoOptions: { waitUntil: "networkidle2", timeout: 25000 }, addStyleTag: [{ content: SHOT_STILL }] };
  if (env.BROWSER && typeof env.BROWSER.quickAction === "function") return env.BROWSER.quickAction("screenshot", body);
  return fetch("https://api.cloudflare.com/client/v4/accounts/" + env.CF_ACCOUNT_ID + "/browser-run/screenshot", {
    method: "POST", headers: { "Content-Type": "application/json", Authorization: "Bearer " + env.BROWSER_TOKEN }, body: JSON.stringify(body) });
}
async function shot(env, ask, ip, origin) {
  if (!env.BROWSER && !(env.CF_ACCOUNT_ID && env.BROWSER_TOKEN)) return refuse(503, "not_set_up", "Pictures are not set up on this relay.", origin);
  const jpeg = (bytes, kept) => new Response(bytes, { status: 200, headers: { "Content-Type": "image/jpeg", "Cache-Control": "private, max-age=86400", "X-Shot": kept ? "kept" : "taken", ...cors(origin) } });
  const key = "s:" + (await sha(ask.view + "|" + ask.url));
  if (env.LIMITS) {
    try { const kept = await env.LIMITS.get(key, "arrayBuffer"); if (kept && kept.byteLength) return jpeg(kept, true); } catch (e) { /* take it afresh */ }
  }
  const no = await allow(env, SHOT_RULE, ip);
  if (no) return refuse(429, "rate_limit_error", no, origin);
  try {
    const r = await takeShot(env, ask);
    if (!r || !r.ok) return refuse(r && r.status === 429 ? 429 : 502, "shot_error", "That page could not be pictured just now.", origin);
    const bytes = await r.arrayBuffer();
    if (!bytes.byteLength || bytes.byteLength > SHOT_MAX_BYTES || !/^image\//.test(r.headers.get("Content-Type") || "")) {
      return refuse(502, "shot_error", "That page could not be pictured just now.", origin);
    }
    if (env.LIMITS) { try { await env.LIMITS.put(key, bytes, { expirationTtl: SHOT_KEEP_SECONDS }); } catch (e) { /* not kept this time */ } }
    return jpeg(bytes, false);
  } catch (err) {
    return refuse(502, "shot_error", "That page could not be pictured just now.", origin);
  }
}

// ---- what the pictures show -------------------------------------------------------------------------------------
// A website score's Visual Design is read from the pictures, not guessed from the page's code (the owner's mark-up of
// the checks, 2026-12-01: "Image/logo quality needs to be factored ... needs to look polished and professional. Needs
// to look current."). The request is { "look": { "url": home, "about": the About or team page, optional } } and
// nothing else. It uses only pictures this relay has already taken and kept (the scorer asks for them first), so a
// look takes no picture and cannot be pointed at anything the relay has not pictured. The questions are the relay's
// own, below: a visitor sends an address, never words. It answers the checks; it does not score. The points are the
// scorer page's. A look is counted on its own allowance and on the day's ceiling.
const LOOK_RULE = { allowance: "LOOKS_PER_DAY" };
export const LOOK_CHECKS = [
  ["v_logo", 3, "The firm's logo is at the top of the home page. full: sharp and large enough to read at a glance. partly: there, but blurry, pixelated or very small. no: no logo."],
  ["v_headline", 2, "One clear headline can be read on the home page without scrolling."],
  ["v_phone", 2, "On the phone picture the text is readable and nothing is cut off or overlapping."],
  ["v_polish", 3, "Polished and professional. full: even spacing and alignment, a deliberate colour palette, sharp images, nothing out of place. partly: tidy but plain, or one visible flaw (a stretched or soft image, a crowded block, mismatched type). no: several such flaws, a broken layout, or bare default styling."],
  ["v_current", 3, "Looks current. full: wide sections, large readable type, present-day photography or illustration. partly: serviceable but dated in one respect (small type, a narrow fixed column, clip-art or obviously stock imagery). no: dated in several respects."],
  ["v_same", 2, "The About (or team) page uses the same colours and type as the home page."],
];
const LOOK_ANSWERS = { 2: ["yes", "no", "unseen"], 3: ["full", "partly", "no", "unseen"] };
export function lookAsk(input) {
  if (!isObject(input) || !("look" in input)) return null;
  const bad = { error: "That is not a look this tool takes." };
  const a = input.look;
  if (!onlyKeys(input, ["look"]) || !isObject(a) || !onlyKeys(a, ["url", "about"])) return bad;
  const url = publicPage(a.url);
  if (!url) return bad;
  let about = "";
  if (a.about !== undefined && a.about !== "") {
    about = publicPage(a.about);
    const h = about ? new URL(about).hostname.replace(/^www\./, "") : "", home = new URL(url).hostname.replace(/^www\./, "");
    // the other page is the same firm's, or it is not looked at
    if (!about || (h !== home && !h.endsWith("." + home))) return bad;
  }
  return { url, about };
}
export function lookPrompt(hasAbout) {
  return "You are shown pictures of a financial advisory firm's website, each taken at the top of the page without scrolling.\n"
    + "Picture 1: the home page on a computer. Picture 2: the home page on a phone." + (hasAbout ? " Picture 3: the About or team page on a computer." : "") + "\n\n"
    + "Answer each check from what the pictures show, by the plain words of the check. Answer unseen only when the picture that would show it is missing, blank, an error page or a cookie or sign-in wall."
    + (hasAbout ? "" : " There is no third picture, so v_same is unseen.") + "\n\n"
    + LOOK_CHECKS.map(([id, steps, text]) => "- " + id + " (" + LOOK_ANSWERS[steps].join(" | ") + "): " + text).join("\n")
    + "\n\nFor each answer give seen: up to twelve words on what in the picture shows it. Write about the site only, in the third person; never mention yourself or the pictures as files.\n"
    + "Return ONLY valid JSON, no markdown: {\"checks\":{\"<check id>\":{\"a\":\"<answer>\",\"seen\":\"<words>\"}}}";
}
// The answer made safe: every check present, each answer one of its own, the words cut short.
export function lookReading(parsed) {
  if (!isObject(parsed) || !isObject(parsed.checks)) return null;
  const checks = {};
  for (const [id, steps] of LOOK_CHECKS) {
    const c = isObject(parsed.checks[id]) ? parsed.checks[id] : {};
    const a = String(c.a == null ? "" : c.a).toLowerCase().trim();
    checks[id] = { a: LOOK_ANSWERS[steps].includes(a) ? a : "unseen", seen: String(c.seen == null ? "" : c.seen).replace(/\s+/g, " ").trim().slice(0, 160) };
  }
  return { checks };
}
function b64(buf) {
  const u = new Uint8Array(buf); let s = "";
  for (let i = 0; i < u.length; i += 0x8000) s += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000));
  return btoa(s);
}
async function look(env, ask, ip, origin) {
  if (!env.LIMITS) return refuse(503, "not_set_up", "Pictures are not set up on this relay.", origin);
  const kept = async (view, url) => { try { const b = await env.LIMITS.get("s:" + (await sha(view + "|" + url)), "arrayBuffer"); return b && b.byteLength ? b : null; } catch (e) { return null; } };
  const [desk, phone, about] = await Promise.all([kept("desk", ask.url), kept("phone", ask.url), ask.about ? kept("desk", ask.about) : null]);
  // nothing is looked at until the home page has been pictured both ways
  if (!desk || !phone) return refuse(409, "not_ready", "That site has not been pictured yet.", origin);
  const no = await allow(env, LOOK_RULE, ip);
  if (no) return refuse(429, "rate_limit_error", no, origin);
  const img = (b) => ({ type: "image", source: { type: "base64", media_type: "image/jpeg", data: b64(b) } });
  const content = [{ type: "text", text: lookPrompt(!!about) }, img(desk), img(phone)];
  if (about) content.push(img(about));
  try {
    const r = await fetch(UPSTREAM, { method: "POST",
      headers: { "Content-Type": "application/json", "x-api-key": env.ANTHROPIC_API_KEY, "anthropic-version": "2023-06-01" },
      body: JSON.stringify({ model: MODELS[0], max_tokens: 3000, output_config: { effort: "low" }, messages: [{ role: "user", content }] }) });
    if (!r.ok) return refuse(r.status === 429 || r.status === 529 ? 503 : 502, "api_error", "The reading service answered " + r.status + ".", origin);
    const data = await r.json();
    const text = (Array.isArray(data.content) ? data.content : []).filter((b) => b.type === "text").map((b) => b.text).join("\n");
    const got = lookReading(jsonIn(text));
    if (!got) return refuse(502, "unreadable", "The look could not be read. Ask again.", origin);
    return answer(200, { ok: true, url: ask.url, about: about ? ask.about : "", ...got }, origin);
  } catch (err) {
    return refuse(502, "api_error", "The reading service could not be reached. Please try again.", origin);
  }
}

function cors(origin) {
  const h = { "Access-Control-Allow-Methods": "POST, OPTIONS", "Access-Control-Allow-Headers": "Content-Type", "Vary": "Origin" };
  if (origin && ALLOWED_ORIGINS.includes(origin)) h["Access-Control-Allow-Origin"] = origin;
  return h;
}
function answer(status, body, origin) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store", ...cors(origin) } });
}
function refuse(status, type, message, origin) {
  return answer(status, { type: "error", error: { type, message } }, origin);
}
const isObject = (v) => v !== null && typeof v === "object" && !Array.isArray(v);
const onlyKeys = (o, keys) => Object.keys(o).every((k) => keys.includes(k));

// The text a message opens with, whether it is plain words or blocks.
function openingText(content) {
  if (typeof content === "string") return content;
  if (Array.isArray(content) && isObject(content[0]) && content[0].type === "text" && typeof content[0].text === "string") return content[0].text;
  return "";
}

// Checks the request against the five the tools make. Returns {rule, body}
// with the body rebuilt from the checked parts only, or {error}.
export function admit(input) {
  if (!isObject(input)) return { error: "The request is not in the expected form." };
  if (!onlyKeys(input, ["model", "max_tokens", "messages", "tools", "output_config"])) return { error: "The request carries a setting this relay does not pass on." };
  if (!MODELS.includes(input.model)) return { error: "This relay does not serve that reader." };
  const messages = input.messages;
  if (!Array.isArray(messages) || messages.length < 1 || messages.length > 9) return { error: "The request is not in the expected form." };
  for (let i = 0; i < messages.length; i++) {
    const m = messages[i];
    if (!isObject(m) || !onlyKeys(m, ["role", "content"]) || m.role !== (i % 2 === 0 ? "user" : "assistant")) return { error: "The request is not in the expected form." };
  }
  const first = messages[0].content;
  const text = openingText(first);
  const rule = KINDS.find((k) => text.startsWith(k.starts));
  if (!rule) return { error: "This relay only serves the Spatacco Analytics tools." };
  if (text.length > rule.maxText) return { error: "That is too long for this tool." };

  if (!Number.isInteger(input.max_tokens) || input.max_tokens < 1 || input.max_tokens > rule.maxTokens) return { error: "The request asks for more than this tool needs." };

  // what the first message may hold besides its words
  if (Array.isArray(first)) {
    const rest = first.slice(1);
    // a profile: its one PDF first, then its pictures. Every other tool: pictures only.
    const docs = rest.filter((b) => isObject(b) && b.type === "document");
    if (docs.length !== (rule.docs || 0) || docs.some((b, i) => rest[i] !== b)) return { error: "The request is not in the expected form." };
    for (const b of docs) {
      const s = isObject(b.source) ? b.source : null;
      if (!onlyKeys(b, ["type", "source"]) || !s || !onlyKeys(s, ["type", "media_type", "data"]) || s.type !== "base64" || s.media_type !== "application/pdf"
        || typeof s.data !== "string" || !s.data.startsWith("JVBERi0") || s.data.length > MAX_PDF_CHARS) return { error: "Only the profile's PDF can be sent." };
    }
    const pics = rest.slice(docs.length);
    if (pics.length > (rule.images || 0)) return { error: "The request is not in the expected form." };
    for (const b of pics) {
      const s = isObject(b) && b.type === "image" && isObject(b.source) ? b.source : null;
      if (!s || s.type !== "base64" || !IMAGE_TYPES.includes(s.media_type) || typeof s.data !== "string") return { error: "Only photos of the pages can be sent with a resume." };
    }
  } else if (rule.docs) {
    return { error: "The request is not in the expected form." };
  }
  // a search that paused partway is carried on; nothing else continues
  if (messages.length > 1 && !rule.search) return { error: "The request is not in the expected form." };

  const body = { model: input.model, max_tokens: input.max_tokens, messages };
  if (rule.search) {
    const t = input.tools;
    if (!Array.isArray(t) || t.length < 1 || t.length > 2 || !isObject(t[0]) || t[0].type !== "web_search_20260209" || t[0].name !== "web_search") return { error: "The request is not in the expected form." };
    const most = rule.searches || 6;
    const uses = Number.isInteger(t[0].max_uses) ? Math.min(most, Math.max(1, t[0].max_uses)) : most;
    body.tools = [{ type: "web_search_20260209", name: "web_search", max_uses: uses }];
    if (t.length === 2) {
      // the one other tool, only for a website score, and with the relay's limits
      if (!rule.fetch || !isObject(t[1]) || t[1].type !== FETCH_TOOL.type || t[1].name !== FETCH_TOOL.name) return { error: "The request is not in the expected form." };
      body.tools.push({ ...FETCH_TOOL });
    }
  } else if (input.tools !== undefined) {
    return { error: "The request is not in the expected form." };
  }
  if (input.output_config !== undefined) {
    const oc = input.output_config;
    if (!isObject(oc) || !onlyKeys(oc, ["effort", "format"])) return { error: "The request is not in the expected form." };
    const out = {};
    if (oc.effort !== undefined) {
      if (!["low", "medium"].includes(oc.effort)) return { error: "The request asks for more than this tool needs." };
      out.effort = oc.effort;
    }
    if (oc.format !== undefined) {
      if (!rule.format || !isObject(oc.format) || oc.format.type !== "json_schema" || !isObject(oc.format.schema)) return { error: "The request is not in the expected form." };
      out.format = { type: "json_schema", schema: oc.format.schema };
    }
    body.output_config = out;
  }
  // only the first request of a score or a read is counted, not a carried-on search
  return { rule, body, counted: messages.length === 1 };
}

// ---- the owner's door ------------------------------------------------------------------------------------------
// The owner's CRM scores the sites of a campaign for him (2026-11-28: "a button to score all sites in a particular
// campaign"). It is a server, not a visitor: it sends the secret OWNER_TOKEN in X-Owner-Token and
// { "owner": { "score": "https://firm.example" } }, and the relay does the whole of a website score itself, with
// the page's own rubric (RUBRIC below, copied from the scorer's page by scripts/relay_rubric.py), and answers with
// the finished reading. Nothing a visitor sends can reach this: without the token it is not there.
// rubric:begin (written by scripts/relay_rubric.py from the scorer's page; do not edit here)
export const RUBRIC = {"prompt":"You are a knowledgeable digital marketing consultant helping a financial advisor or RIA understand how their website compares to best practices. Be constructive, specific, and actionable.\n\nWebsite: ${url}\n\nYou do not score anything. You answer the checks below from what the site's own pages show, and the points are added up elsewhere.\n\nWHICH PAGES. Open exactly these with web fetch, and no others:\n1. home: the address above.\n2. team: the page that lists the firm's people. Find it from the home page's menu and footer. It may stand under another name (About, Our Story, Who We Are, Leadership, Our Firm).\n3. contact: the contact page. It may be a section of another page.\n4. disclosures: the page or document with the firm's disclosures, Form CRS or Form ADV. It is usually linked from the footer (Disclosures, Legal, Important Information, Form CRS).\n5. writing: the blog, insights, articles or resources index, if the menu or footer links one.\n6. profile: only when the team page links each person to a page of their own. Open the profile of the first advisor the team page lists, and no other.\nCall web_fetch as a tool, one page a call. Its input is exactly {\"url\": \"https://...\"} and nothing else. Do not call it from code, and open each page once: read the whole of what comes back. Use web search only when a page will not open with web fetch. If a page does not exist, say so in pages; do not go looking elsewhere for what it would have held.\n\nHOW TO ANSWER A CHECK\n- yes or no (or full, partly, no where the check says so). Answer from what is on the pages you read, by the plain words of the check. Do not weigh quality: the check either holds or it does not.\n- \"Each advisor\" and \"every advisor\" hold when they hold for all the advisors on the team page, or all but one when five or more are shown. A firm of one person is judged on that person.\n- When bios sit on profile pages, the one profile you opened stands for all of them: answer the bio, credentials and personal checks from it. When the team page itself shows no bio and links to no profile, those checks are no.\n- A video, podcast or webinar counts as writing. Its date is the date shown beside it; with no date shown, it is not dated.\n- unseen: only when the page that would show it could not be opened or was cut short before the part that matters. A page that opened and does not show the thing is a no.\n- For every answer that is not no or unseen, give where: one of home, team, profile, contact, disclosures, writing; and seen: up to twelve of the page's own words that show it.\n\nTHE CHECKS\n\nCONTENT & MESSAGING\n- m_who (yes | no | unseen): The home page names who the firm serves: a kind of client, not \"everyone\" or \"individuals and families\" alone.\n- m_what (yes | no | unseen): The opening of the home page (its headline and the lines under it) names what the firm does: the services, such as financial planning or investment management, in plain words.\n- m_paid (yes | no | unseen): The site says how the firm is paid, or that it is fee-only or a fiduciary.\n- m_process (yes | no | unseen): The site explains its process: what working together looks like, in steps or stages.\n- m_fresh (yes | no | unseen): Articles, a blog or guides, with at least one dated in the last 12 months.\n\nNAVIGATION & UX\n- n_menu (yes | no | unseen): The main menu has 7 or fewer top items.\n- n_contact (yes | no | unseen): Contact is one click from the home page.\n- n_team (yes | no | unseen): Team or About is one click from the home page.\n- n_next (yes | no | unseen): The home page has a clear next-step button (schedule, contact, get started).\n- n_links (yes | no | unseen): No broken link among the pages read (answer no only if a link you followed failed).\n\nCREDIBILITY SIGNALS\n- c_standing (yes | no | unseen): At least one of these is named: a professional designation (CFP, CFA and the like), a professional affiliation (NAPFA, FPA and the like), or the firm's custodian.\n- c_years (yes | no | unseen): Years in business or the founding year is stated.\n- c_press (yes | no | unseen): Awards, press mentions or publications are shown.\n- c_writing (yes | no | unseen): Original writing or talks by named people at the firm.\n\nADVISOR PROFILES\n- t_named (yes | no | unseen): Every advisor is named with a title.\n- t_bio (yes | no | unseen): Each advisor has an individual bio.\n- t_photo (yes | no | unseen): Each advisor has a photo.\n- t_creds (yes | no | unseen): Each advisor's credentials or background (designations, licences, education or prior firms) are listed.\n- t_personal (yes | no | unseen): The bio says something about the person outside work (family, interests, community service, where they live), or links their own LinkedIn profile.\n\nCONTACT ACCESSIBILITY\n- a_phone (yes | no | unseen): A phone number on the home page or in the header.\n- a_form (yes | no | unseen): A contact form.\n- a_email (yes | no | unseen): An email address is written out on the site (text with an @ in it) or given as a mailto link, the firm's or an advisor's. A form, or the words email us with no address, is a no.\n- a_address (yes | no | unseen): A street address for an office is written on the contact page or in the footer. Where the site names branch offices, each has its address.\n- a_map (yes | no | unseen): A map or a directions link for an office.\n- a_schedule (yes | no | unseen): An online scheduling link: a link or button that opens a calendar or booking tool (Calendly, Microsoft Bookings, HubSpot meetings, ScheduleOnce and the like), or a page of the site whose purpose is to pick a time. Words like schedule a call that lead only to the contact form, a phone number or an email address are a no.\n\nCOMPLIANCE RED FLAGS. Look on the pages you read for these six things and nothing else:\n- testimonials: client testimonials, reviews, star ratings or endorsements shown with no clear, prominent disclosure of whether the person is a client, whether they were paid, and any conflict of interest.\n- form_crs: the site says the firm is registered with the SEC, and no link to its Form CRS (the relationship summary, Form ADV Part 3) can be found, or the link is broken or opens the wrong document.\n- adv: no link to the firm's Form ADV Part 2 brochure, or the link is broken or opens the wrong document.\n- disclosures: neither the home page's footer nor any disclosures page says who advisory services are offered through or how the firm is registered. If a disclosures page or a footer disclosure was found and says either, do not flag this. Use this kind, not form_crs, when no Form CRS is found and you cannot tell that the firm is SEC registered.\n- footer_year: the copyright year in the footer is earlier than ${new Date().getFullYear()}.\n- stale_info: contact or firm details that are plainly out of date: two pages you read give different addresses or phone numbers for the same office, an event or offer dated in the past is presented as still to come, or a page says in words that it is coming soon or under construction. Writing that is merely old is not this (another check covers it), and a suspicion is not enough: flag only what the pages themselves show.\nReport only what you saw. If you could not open a page or a document, do not flag it. Each is a possible red flag for the firm's compliance officer to review, never a finding of a violation: word each one that way, in one plain sentence that says what was seen and where.\n\nTHE FIRM'S NAME. Take it from the copyright line in the home page's footer: the name beside the copyright sign, which is the firm's own. A line that credits who built or hosts the site (FMG Suite, Twenty Over Ten, Snappy Kraken, Advisor Websites, Wix, Squarespace, WordPress and the like) is not the firm. If the footer has no copyright name, take it from the home page's title, before any dash or bar. If neither, from the words of the logo. Write it as the firm writes its name in words, with its spaces and capitals, never as a web address, and without Inc, LLC, LLP or Ltd on the end. name_from says which: footer, title or logo.\n\nFIRM PROFILE, from the site only. Leave a part empty when the site does not say:\n- location: the city and state of its main office, like \"Tampa, FL\"\n- founded: the year it was founded\n- specialties: up to four short phrases, in the site's own words, for who it serves or what it is known for (never AUM)\n- logo_url: the full address of the firm's own logo image, as its home page shows it\n\nHOW TO WRITE the summary, pros and cons: about the firm and its site only, in the third person. Never write \"I\" or \"we\", and never mention yourself, searching, fetching, tools, checks or points. Do not mention AUM.\n\nReturn ONLY valid JSON, no markdown, no backticks:\n{\"firm_name\":\"string\",\"name_from\":\"footer|title|logo\",\"pages\":{\"team\":\"address or empty\",\"contact\":\"address or empty\",\"disclosures\":\"address or empty\",\"writing\":\"address or empty\",\"profile\":\"address or empty\"},\"pages_note\":\"one sentence if a page stood under an unusual name or place, else empty\",\"checks\":{\"<check id>\":{\"a\":\"<answer>\",\"where\":\"<page>\",\"seen\":\"<words>\"}},\"compliance_flags\":[{\"kind\":\"testimonials|form_crs|adv|disclosures|footer_year|stale_info\",\"text\":\"one sentence\"}],\"summary\":\"2 sentences: clearest strength AND single biggest improvement opportunity\",\"pros\":[\"strength 1\",\"strength 2\",\"strength 3\"],\"cons\":[\"opportunity 1\",\"opportunity 2\",\"opportunity 3\"],\"profile\":{\"location\":\"\",\"founded\":\"\",\"specialties\":[]},\"logo_url\":\"\",\"linkedin_url\":\"the address of the firm's own LinkedIn company page if one of the pages you read links to it, else empty\"}\nEvery check id above must be in checks. compliance_flags is an empty list when none of the six was found.","cats":[{"id":"visual_design","max":10},{"id":"content_messaging","max":10},{"id":"navigation_ux","max":10},{"id":"credibility_signals","max":10},{"id":"compliance_red_flags","max":10},{"id":"team_leadership","max":15},{"id":"contact_availability","max":15}],"kinds":{"testimonials":{"label":"Testimonials and endorsements","serious":true},"form_crs":{"label":"Form CRS","serious":true},"adv":{"label":"Form ADV Part 2","serious":false},"disclosures":{"label":"Disclosures","serious":false},"footer_year":{"label":"Footer year","serious":false},"stale_info":{"label":"Stale information","serious":false},"other":{"label":"Other","serious":false}},"tiers":[{"from":85,"label":"Excellent"},{"from":70,"label":"Strong"},{"from":55,"label":"Adequate"},{"from":40,"label":"Needs Work"},{"from":0,"label":"Red Flags and Violations"}],"held_at":"Adequate","checks":{"visual_design":[["v_logo",2,3,"Logo at the top, sharp and easy to read"],["v_headline",1,2,"One clear headline without scrolling"],["v_phone",2,2,"On a phone: readable, nothing cut off"],["v_polish",2,3,"Polished and professional"],["v_current",2,3,"Looks current"],["v_same",1,2,"About page matches the home page"]],"content_messaging":[["m_who",2,2,"Says who the firm serves"],["m_what",2,2,"Opening says what the firm does"],["m_paid",2,2,"Says how the firm is paid"],["m_process",2,2,"Explains its process"],["m_fresh",2,2,"Writing dated in the last 12 months"]],"navigation_ux":[["n_menu",2,2,"Main menu of 7 items or fewer"],["n_contact",2,2,"Contact one click from home"],["n_team",2,2,"Team or About one click from home"],["n_next",2,2,"A clear next-step button"],["n_links",2,2,"No broken link among the pages read"]],"credibility_signals":[["c_standing",3,2,"A designation, affiliation or custodian named"],["c_years",2,2,"Years in business or founding year"],["c_press",2,2,"Awards, press or publications"],["c_writing",3,2,"Original writing or talks by named people"]],"team_leadership":[["t_named",3,2,"Every advisor named with a title"],["t_bio",3,2,"A bio for each advisor"],["t_photo",3,2,"A photo of each advisor"],["t_creds",3,2,"Each advisor's credentials listed"],["t_personal",3,2,"Something personal, or a LinkedIn link"]],"contact_availability":[["a_phone",3,2,"Phone number on the home page or in the header"],["a_form",3,2,"A contact form"],["a_email",3,2,"An email address"],["a_address",2,2,"Office address, branches included"],["a_map",1,2,"A map or directions link"],["a_schedule",3,2,"Online scheduling link"]]}};
// tally:begin (pure: scripts/relay_rubric.py copies this into the relay, for the owner's door)
const checkWorth = (pts, steps, a) => {
  a = String(a == null ? "" : a).toLowerCase().trim();
  if (steps === 2) return a === "yes" ? pts : a === "no" ? 0 : null;
  if (steps === 3) return a === "full" ? pts : a === "partly" ? pts / 2 : a === "no" ? 0 : null;
  return /^[0-3]$/.test(a) ? pts * Number(a) / 3 : null;
};
function tallyCat(list, answers) {
  const t = { earned: 0, seen: 0, of: 0, yes: [], part: [], no: [], unseen: [] };
  for (const [id, pts, steps, label] of list) {
    const one = answers && answers[id] && typeof answers[id] === "object" ? answers[id].a : undefined, w = checkWorth(pts, steps, one);
    t.of += pts;
    if (w === null) { t.unseen.push(label); continue; }
    t.earned += w; t.seen += pts; (w === pts ? t.yes : w === 0 ? t.no : t.part).push(label);
  }
  return t;
}
// Compliance Red Flags: ten, less two for each kind of flag; a serious one leaves 4 at most, and both serious ones,
// or a serious one with two others, 2.
function flagPoints(flags) {
  const list = (flags || []).filter((f) => f && f.kind), kinds = [...new Set(list.map((f) => f.kind))];
  const serious = kinds.filter((k) => list.some((f) => f.kind === k && f.serious)).length, other = kinds.length - serious;
  let s = 10 - 2 * other;
  if (serious) s = Math.min(s, 4);
  if (serious === 2 || (serious && other >= 2)) s = Math.min(s, 2);
  return Math.max(0, s);
}
const REVIEW = "Queued for a hand review";
function catNote(t) {
  const parts = [];
  if (t.yes.length) parts.push("In place: " + t.yes.join("; ") + ".");
  if (t.part.length) parts.push("Partly: " + t.part.join("; ") + ".");
  if (t.no.length) parts.push("Not found: " + t.no.join("; ") + ".");
  if (t.unseen.length) parts.push(REVIEW + ": " + t.unseen.join("; ") + ".");
  return parts.join(" ");
}
// A website's seven categories from its answers. `look` is what the pictures showed, or null. Null when under half
// of what the pages hold could be seen: that is not a reading, and is not scored.
function tallySite(checks, cats, answers, look, flags) {
  const t = {};
  let e = 0, s = 0, pageSeen = 0, pageOf = 0;
  for (const c of cats) {
    if (!checks[c.id]) continue;
    t[c.id] = tallyCat(checks[c.id], c.id === "visual_design" ? look : answers); e += t[c.id].earned; s += t[c.id].seen;
    if (c.id !== "visual_design") { pageSeen += t[c.id].seen; pageOf += t[c.id].of; }
  }
  if (pageSeen < pageOf / 2) return null;
  // A category stands on its own answers only when at least half of its points could be seen. On less (one check of
  // six, say, because a cookie banner covered the pictures) it takes the rate of the categories that do stand: one
  // yes scaled up had made a site nobody could see 10 of 10.
  const stands = (x) => x.seen * 2 >= x.of && x.seen > 0;
  e = 0; s = 0;
  for (const c of cats) if (t[c.id] && stands(t[c.id])) { e += t[c.id].earned; s += t[c.id].seen; }
  const rate = s ? e / s : 0, scores = {}, notes = {}, review = [];
  for (const c of cats) {
    if (!t[c.id]) { scores[c.id] = flagPoints(flags); continue; }
    scores[c.id] = Math.round((stands(t[c.id]) ? t[c.id].earned / t[c.id].seen : rate) * c.max);
    notes[c.id] = catNote(t[c.id]); review.push(...t[c.id].unseen);
  }
  return { scores, notes, review };
}
// LinkedIn: what was seen, out of what was seen.
function tallyLinkedin(list, answers) {
  const t = tallyCat(list, answers);
  return { score: Math.round(t.earned), max: t.seen, note: catNote(t), review: t.unseen };
}
// tally:end
// rubric:end
const OWNER_RULE = { allowance: "OWNER_PER_DAY", total: "OWNER_PER_DAY" };
const line = (v, max) => String(v == null ? "" : v).replace(/\s+/g, " ").trim().slice(0, max);
const lines = (v, n, max) => (Array.isArray(v) ? v.map((x) => line(x, max)).filter(Boolean).slice(0, n) : []);
const bareHost = (u) => { try { return new URL(u).hostname.toLowerCase().replace(/^www\./, ""); } catch { return ""; } };
function jsonIn(text) {
  const m = String(text || "").replace(/```json|```/g, "").match(/\{[\s\S]*\}/);
  if (!m) return null;
  try { return JSON.parse(m[0]); } catch { return null; }
}
// What the page makes of an answer (scoreWebsite, ratingOf): the checks added up by the page's own rules, a serious
// flag holding the rating at Adequate, the total and the rating.
export function reading(parsed, url, rubric = RUBRIC) {
  if (!isObject(parsed) || !isObject(parsed.checks)) return null;
  const flags = (Array.isArray(parsed.compliance_flags) ? parsed.compliance_flags : []).map((f) => {
    if (!isObject(f)) return null;
    const kind = Object.hasOwn(rubric.kinds, f.kind) ? f.kind : "other", text = line(f.text, 400);
    return text ? { kind, label: rubric.kinds[kind].label, text, serious: rubric.kinds[kind].serious } : null;
  }).filter(Boolean).slice(0, 8);
  // the page's own arithmetic (tallySite, copied in above). Nothing here looks at pictures, so Visual Design is
  // queued for a hand review and takes the rate of the rest. Under half the pages' checks seen is no reading.
  const got = tallySite(rubric.checks, rubric.cats, parsed.checks, null, flags);
  if (!got) return null;
  const scores = got.scores, notes = {};
  let total = 0, max = 0;
  for (const c of rubric.cats) { notes[c.id] = line(got.notes[c.id] || "", 600); total += scores[c.id]; max += c.max; }
  notes.compliance_red_flags = flags.length ? line(flags.map((f) => f.text).join(" "), 600) : "No possible red flag was found on the pages read.";
  const serious = flags.some((f) => f.serious);
  const pct = total / max * 100, tierOf = (p) => rubric.tiers.find((t) => p >= t.from).label;
  let rating = tierOf(pct), held = "";
  const order = rubric.tiers.map((t) => t.label);
  if (serious && order.indexOf(rating) < order.indexOf(rubric.held_at)) { held = rating; rating = rubric.held_at; }
  const home = bareHost(url), pages = {};
  for (const k of ["team", "contact", "disclosures", "writing"]) {
    const p = publicPage(isObject(parsed.pages) ? parsed.pages[k] : ""), h = p ? bareHost(p) : "";
    if (p && home && (h === home || h.endsWith("." + home))) pages[k] = p;
  }
  const prof = isObject(parsed.profile) ? parsed.profile : {};
  return { firm_name: line(parsed.firm_name, 160), summary: line(parsed.summary, 900), pros: lines(parsed.pros, 6, 300), cons: lines(parsed.cons, 6, 300),
    scores, notes, flags, total, max, rating, held_from: held, review: got.review.slice(0, 40),
    profile: { location: line(prof.location, 80), founded: /^(1[89]|20)\d\d$/.test(line(prof.founded, 8)) ? line(prof.founded, 8) : "", specialties: lines(prof.specialties, 4, 80) },
    logo_url: publicPage(parsed.logo_url), pages };
}
async function tokenOk(env, sent, name = "OWNER_TOKEN") {
  const want = String(env[name] || "");
  if (want.length < 24 || typeof sent !== "string" || !sent) return false;
  return (await sha("o|" + sent)) === (await sha("o|" + want)) && sent.length === want.length;
}
async function ownerScore(env, url) {
  const asked = RUBRIC.prompt.replace("${url}", url).split("${new Date().getFullYear()}").join(String(new Date().getFullYear()));
  const messages = [{ role: "user", content: asked }];
  for (let turn = 0; turn < 4; turn++) {
    const r = await fetch(UPSTREAM, { method: "POST",
      headers: { "Content-Type": "application/json", "x-api-key": env.ANTHROPIC_API_KEY, "anthropic-version": "2023-06-01" },
      body: JSON.stringify({ model: MODELS[0], max_tokens: 16000, output_config: { effort: "medium" }, tools: [{ type: "web_search_20260209", name: "web_search", max_uses: 6 }, { ...FETCH_TOOL }], messages }) });
    if (!r.ok) return { status: r.status === 429 || r.status === 529 ? 503 : 502, type: "api_error", message: "The reading service answered " + r.status + "." };
    const data = await r.json();
    if (data.stop_reason === "pause_turn") { messages.push({ role: "assistant", content: data.content }); continue; }
    if (data.stop_reason === "refusal") return { status: 422, type: "declined", message: "The reading was declined for this site." };
    if (data.stop_reason === "max_tokens") return { status: 502, type: "cut_off", message: "The reading ran long and was cut off." };
    const blocks = Array.isArray(data.content) ? data.content : [];
    let lastTool = -1;
    blocks.forEach((b, i) => { if (b.type !== "text" && b.type !== "thinking") lastTool = i; });
    const tail = blocks.slice(lastTool + 1).filter((b) => b.type === "text").map((b) => b.text).join("\n");
    const got = reading(jsonIn(tail || blocks.filter((b) => b.type === "text").map((b) => b.text).join("\n")), url);
    if (!got) return { status: 502, type: "unreadable", message: "The reading could not be read. Ask again." };
    return { status: 200, body: { ok: true, url, scored_at: new Date().toISOString(), scope: "website", ...got } };
  }
  return { status: 502, type: "too_many_steps", message: "The reading took too many steps. Ask again." };
}
async function owner(request, env, input) {
  // the same answer whether there is no door, no token or a wrong one: nothing to learn by knocking
  if (!(await tokenOk(env, request.headers.get("X-Owner-Token")))) return refuse(403, "permission_error", "This relay only serves the Spatacco Analytics tools.", null);
  const a = input.owner;
  if (!onlyKeys(input, ["owner"]) || !isObject(a) || !onlyKeys(a, ["score"])) return refuse(400, "invalid_request_error", "Ask for one site: { \"owner\": { \"score\": \"https://...\" } }.", null);
  const url = publicPage(a.score);
  if (!url) return refuse(400, "invalid_request_error", "That is not a public https address.", null);
  if (!RUBRIC.prompt) return refuse(503, "not_set_up", "The rubric is missing from this relay.", null);
  const no = await allow(env, OWNER_RULE, "owner");
  if (no) return refuse(429, "rate_limit_error", "Today's ceiling for the owner's scores is reached (OWNER_PER_DAY).", null);
  try {
    const got = await ownerScore(env, url);
    if (got.status !== 200) return refuse(got.status, got.type, got.message, null);
    return new Response(JSON.stringify(got.body), { status: 200, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });
  } catch (err) {
    return refuse(502, "api_error", "The reading service could not be reached. Ask again.", null);
  }
}

// ---- the CRM's resume reader ----------------------------------------------------------------------------------
// The owner's CRM reads resumes through this relay (the owner, 2026-11-30: keep "the CRM resume reader on the
// relay, with a token"). It is a server, not a visitor: it sends the secret READER_TOKEN in X-Reader-Token. With
// it, and only with it, a resume read may be longer than the public tool's and may be a scanned PDF. It is the
// resume read and nothing else: the same opening words, the one reader, one message. It is counted on its own
// ceiling (READER_PER_DAY), never on a visitor's.
const READER_RULE = { allowance: "READER_PER_DAY", total: "READER_PER_DAY" };
const READER_STARTS = "You are a resume parser for Spatacco Analytics.";
const READER_READY = "Reply with the word ready.";
export function admitReader(input) {
  const bad = { error: "The request is not in the expected form." };
  if (!isObject(input) || !onlyKeys(input, ["model", "max_tokens", "messages"])) return bad;
  if (!MODELS.includes(input.model)) return { error: "This relay does not serve that reader.", gone: true };
  const m = input.messages;
  if (!Array.isArray(m) || m.length !== 1 || !isObject(m[0]) || !onlyKeys(m[0], ["role", "content"]) || m[0].role !== "user") return bad;
  const content = m[0].content;
  // the CRM asks whether the reader is there before it is turned on: answered here, nothing is spent
  if (content === READER_READY && Number.isInteger(input.max_tokens) && input.max_tokens >= 1 && input.max_tokens <= 5) return { ready: true };
  if (!Number.isInteger(input.max_tokens) || input.max_tokens < 1 || input.max_tokens > 16000) return { error: "The request asks for more than this tool needs." };
  let text = "";
  if (typeof content === "string") text = content;
  else if (Array.isArray(content) && content.length >= 1 && content.length <= 14) {
    // a scan (the file, then the words), or the words and then photos of the pages
    const blocks = content.slice();
    const pdf = isObject(blocks[0]) && blocks[0].type === "document" ? blocks.shift() : null;
    if (pdf) {
      const s = isObject(pdf.source) ? pdf.source : null;
      if (!onlyKeys(pdf, ["type", "source"]) || !s || !onlyKeys(s, ["type", "media_type", "data"]) || s.type !== "base64" || s.media_type !== "application/pdf" || typeof s.data !== "string") return bad;
    }
    const first = blocks.shift();
    if (!isObject(first) || first.type !== "text" || typeof first.text !== "string" || !onlyKeys(first, ["type", "text"])) return bad;
    text = first.text;
    if (blocks.length > 12 || (pdf && blocks.length)) return bad;
    for (const b of blocks) {
      const s = isObject(b) && b.type === "image" && isObject(b.source) ? b.source : null;
      if (!s || s.type !== "base64" || !IMAGE_TYPES.includes(s.media_type) || typeof s.data !== "string") return bad;
    }
  } else return bad;
  if (!text.startsWith(READER_STARTS)) return { error: "This relay only serves the Spatacco Analytics tools." };
  if (text.length > 250000) return { error: "That is too long for this tool." };
  return { body: { model: input.model, max_tokens: input.max_tokens, messages: [{ role: "user", content }] } };
}
async function reader(request, env, input) {
  if (!(await tokenOk(env, request.headers.get("X-Reader-Token"), "READER_TOKEN"))) return refuse(403, "permission_error", "This relay only serves the Spatacco Analytics tools.", null);
  const ok = admitReader(input);
  if (ok.error) return refuse(ok.gone ? 404 : 400, ok.gone ? "not_found_error" : "invalid_request_error", ok.error, null);
  const plain = { "Content-Type": "application/json", "Cache-Control": "no-store" };
  if (ok.ready) return new Response(JSON.stringify({ type: "message", role: "assistant", stop_reason: "end_turn", content: [{ type: "text", text: "ready" }] }), { status: 200, headers: plain });
  const no = await allow(env, READER_RULE, "reader");
  if (no) return refuse(429, "rate_limit_error", "Today's ceiling for the CRM's resume reads is reached (READER_PER_DAY).", null);
  try {
    const upstream = await fetch(UPSTREAM, { method: "POST",
      headers: { "Content-Type": "application/json", "x-api-key": env.ANTHROPIC_API_KEY, "anthropic-version": "2023-06-01" }, body: JSON.stringify(ok.body) });
    return new Response(await upstream.text(), { status: upstream.status, headers: plain });
  } catch (err) {
    return refuse(502, "api_error", "The reading service could not be reached. Please try again.", null);
  }
}

async function sha(text) {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(d)].slice(0, 12).map((b) => b.toString(16).padStart(2, "0")).join("");
}
const setting = (env, name) => { const n = parseInt(env[name], 10); return Number.isFinite(n) && n >= 0 ? n : DEFAULTS[name]; };

// Counts one use against the visitor's allowance and the day's ceiling.
// Returns null when it may go ahead, or the words to refuse it with.
export async function allow(env, rule, ip) {
  const kv = env.LIMITS;
  if (!kv) return null;
  const day = new Date().toISOString().slice(0, 10);
  const trusted = String(env.TRUSTED_IPS || "").split(",").map((s) => s.trim()).filter(Boolean).includes(ip);
  const mine = "v:" + day + ":" + rule.allowance + ":" + (await sha(day + "|" + ip));
  const ceiling = rule.total || "DAILY_TOTAL";
  const all = "t:" + day + (rule.total ? ":" + rule.total : "");
  try {
    const [a, b] = await Promise.all([kv.get(mine), kv.get(all)]);
    const used = parseInt(a || "0", 10) || 0, total = parseInt(b || "0", 10) || 0;
    if (total >= setting(env, ceiling)) {
      return "This tool has reached its limit for today. It is back tomorrow. To have it run for you now, write to us: " + CONTACT;
    }
    if (!trusted && used >= setting(env, rule.allowance)) {
      return "You have reached today's free limit for this tool. It resets tomorrow. If you would like more, write to us: " + CONTACT;
    }
    const keep = { expirationTtl: 60 * 60 * 48 };
    await Promise.all([trusted ? null : kv.put(mine, String(used + 1), keep), kv.put(all, String(total + 1), keep)]);
    return null;
  } catch (e) {
    // If the counter cannot be read or written, nothing is passed on: an
    // uncounted relay is the open door this exists to close.
    return "This tool is resting for a moment. Please try again shortly, or write to us: " + CONTACT;
  }
}

export default {
  async fetch(request, env) {
    const origin = request.headers.get("Origin");
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(origin) });
    if (request.method !== "POST") return refuse(405, "invalid_request_error", "POST only.", origin);
    // A browser on another site says where it is from, and is turned away.
    if (origin && !ALLOWED_ORIGINS.includes(origin)) return refuse(403, "permission_error", "This relay only serves spataccoanalytics.com.", null);
    if (Number(request.headers.get("Content-Length") || 0) > MAX_BODY_BYTES) return refuse(413, "request_too_large", "That is too large for this tool.", origin);

    let input;
    try {
      const raw = await request.text();
      if (raw.length > MAX_BODY_BYTES) return refuse(413, "request_too_large", "That is too large for this tool.", origin);
      input = JSON.parse(raw);
    } catch {
      return refuse(400, "invalid_request_error", "The request is not in the expected form.", origin);
    }
    if (isObject(input) && "owner" in input) return owner(request, env, input);
    // a request that carries the CRM's token header is the CRM's, and is never treated as a visitor's
    if (request.headers.get("X-Reader-Token") !== null) return reader(request, env, input);
    const pic = shotAsk(input);
    if (pic) {
      if (pic.error) return refuse(400, "invalid_request_error", pic.error, origin);
      return shot(env, pic, request.headers.get("CF-Connecting-IP") || "unknown", origin);
    }
    const see = lookAsk(input);
    if (see) {
      if (see.error) return refuse(400, "invalid_request_error", see.error, origin);
      return look(env, see, request.headers.get("CF-Connecting-IP") || "unknown", origin);
    }
    const ok = admit(input);
    if (ok.error) return refuse(400, "invalid_request_error", ok.error, origin);

    if (ok.counted) {
      const ip = request.headers.get("CF-Connecting-IP") || "unknown";
      const no = await allow(env, ok.rule, ip);
      if (no) return refuse(429, "rate_limit_error", no, origin);
    }

    try {
      const upstream = await fetch(UPSTREAM, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-api-key": env.ANTHROPIC_API_KEY, "anthropic-version": "2023-06-01" },
        body: JSON.stringify(ok.body),
      });
      const data = await upstream.text();
      return new Response(data, { status: upstream.status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store", ...cors(origin) } });
    } catch (err) {
      return refuse(502, "api_error", "The reading service could not be reached. Please try again.", origin);
    }
  },
};
