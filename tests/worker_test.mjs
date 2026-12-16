// worker/ria-scorer.js: passes on the requests the site's own tools make, as
// those pages make them today, and nothing else; counts each visitor and the
// whole day; and stops when the count cannot be kept.
//   node tests/worker_test.mjs
import fs from 'node:fs';
import worker, { admit, admitReader, shotAsk, lookAsk, lookPrompt, lookReading, LOOK_CHECKS, reading, RUBRIC } from '../worker/ria-scorer.js';

let n = 0, fails = 0;
const check = (name, cond) => { n++; if (!cond) { fails++; console.log('FAIL ' + name); } };

// the instructions as the live pages send them, lifted from the pages
const scorer = fs.readFileSync(new URL('../site/tools/website-scorer/index.html', import.meta.url), 'utf8');
const parser = fs.readFileSync(new URL('../site/tools/resume-parser/index.html', import.meta.url), 'utf8');
const lift = (src, re) => { const m = src.match(re); if (!m) throw new Error('page changed: ' + re); return m[1]; };
// the fifth rating's name: one constant on the scorer's page, which the relay's copy of the rubric follows
const LOWEST = lift(scorer, /\nconst LOWEST_RATING = "([^"]+)";/);
const websitePrompt = lift(scorer, /askClaude\(`(You are a knowledgeable digital marketing consultant[\s\S]*?)`, SCORE_ASK\)/).replace('${url}', 'https://example.com');
const linkedinPrompt = lift(scorer, /askClaude\(`(Evaluate LinkedIn presence[\s\S]*?)`\)/).replace(/\\n/g, '\n').replace('${urlLine}', 'LinkedIn URL: https://www.linkedin.com/company/example');
// the firm lookup: its instructions with a name of the longest kind in them, and the sizes the page asks for
const findPrompt = lift(scorer, /askClaude\(`(Find the official website of a financial advisory firm[\s\S]*?)`, FIND_ASK\)/).replace('${name}', 'Smith Wealth Management '.repeat(4).slice(0, 80));
const findAsk = lift(scorer, /const FIND_ASK = \{ maxTokens:(\d+), effort:"low", searches:(\d+) \};/) && scorer.match(/const FIND_ASK = \{ maxTokens:(\d+), effort:"low", searches:(\d+) \};/);
const repairPrompt = lift(scorer, /content:`(The assessment below was meant to be a JSON object[\s\S]*?)` \}\]/).replace(/\\n/g, '\n').replace('${text}', '{"a":"b" "c"}');
const resumePrompt = lift(parser, /const RESUME_PARSE_PROMPT = `([\s\S]*?)`;/) + '\n\n---\n\nParse this resume:\n\nJordan Example, CFP';
const SEARCH = [{ type: 'web_search_20260209', name: 'web_search', max_uses: 6 }];
const user = (content) => [{ role: 'user', content }];
const score = { model: 'claude-sonnet-5-5', max_tokens: 16000, output_config: { effort: 'medium' }, tools: SEARCH, messages: user(websitePrompt) };
const linkedin = { ...score, messages: user(linkedinPrompt) };
const find = { model: 'claude-sonnet-5-5', max_tokens: Number(findAsk[1]), output_config: { effort: 'low' }, tools: [{ type: 'web_search_20260209', name: 'web_search', max_uses: Number(findAsk[2]) }], messages: user(findPrompt) };
const repair = { model: 'claude-sonnet-5-5', max_tokens: 8000, output_config: { effort: 'low', format: { type: 'json_schema', schema: { type: 'object' } } }, messages: user(repairPrompt) };
const resume = { model: 'claude-sonnet-5-5', max_tokens: 8000, messages: user(resumePrompt) };
const photo = { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: 'AAAA' } };
const resumePhotos = { ...resume, messages: user([{ type: 'text', text: resumePrompt }, photo, photo]) };
const paused = { ...score, messages: [...user(websitePrompt), { role: 'assistant', content: [{ type: 'server_tool_use', id: 's', name: 'web_search', input: {} }] }] };

// --- what is let through
for (const [name, req, kind] of [['website score', score, 'score'], ['LinkedIn score', linkedin, 'linkedin'], ['a firm\'s name looked up', find, 'find'], ['repair', repair, 'repair'], ['resume', resume, 'resume'], ['resume as photos', resumePhotos, 'resume'], ['a paused search carried on', paused, 'score']]) {
  const a = admit(req);
  check(name + ' is passed on', !a.error && a.rule.kind === kind);
}
// --- one person's LinkedIn profile (Individual mode): its PDF, and a picture or two of its top
const profileStart = lift(scorer, /return `(Score a financial professional's LinkedIn profile for Spatacco Analytics\.)/);
const profileWords = profileStart + '\n\n' + lift(scorer, /(You are reading one person's LinkedIn profile:[\s\S]*?)\$\{clean \? "\\n\\n<pasted>/) + '\n\n<pasted>\n' + 'p'.repeat(15000) + '\n</pasted>';
const pdf = { type: 'document', source: { type: 'base64', media_type: 'application/pdf', data: 'JVBERi0xLjcK' } };
const profile = { model: 'claude-sonnet-5-5', max_tokens: 8000, output_config: { effort: 'medium', format: { type: 'json_schema', schema: { type: 'object' } } }, messages: user([{ type: 'text', text: profileWords }, pdf]) };
const withPics = (...rest) => ({ ...profile, messages: user([{ type: 'text', text: profileWords }, ...rest]) });
check('a profile with its PDF is passed on, at the length and size the page asks for', !admit(profile).error && admit(profile).rule.kind === 'profile' && admit(profile).rule.allowance === 'PROFILES_PER_DAY' && /max_tokens: 8000,\s*\n\s*output_config: \{ effort:"medium", format:\{ type:"json_schema", schema:IND_SCHEMA \} \}/.test(scorer));
check('a profile with its PDF and a screenshot is passed on, the file and the format with it', (() => { const a = admit(withPics(pdf, photo)); return !a.error && a.body.messages[0].content[1].type === 'document' && a.body.output_config.format.type === 'json_schema' && a.body.tools === undefined; })());
check('a profile may carry two pictures', !admit(withPics(pdf, photo, photo)).error);
for (const [why, req] of [['no PDF', withPics()], ['words alone', { ...profile, messages: user(profileWords) }], ['a picture and no PDF', withPics(photo)], ['two PDFs', withPics(pdf, pdf)], ['its PDF after a picture', withPics(photo, pdf)], ['three pictures', withPics(pdf, photo, photo, photo)],
  ['a file that is not a PDF', withPics({ type: 'document', source: { type: 'base64', media_type: 'application/pdf', data: 'AAAA' } })], ['a file from an address', withPics({ type: 'document', source: { type: 'url', url: 'https://example.com/a.pdf' } })],
  ['a search', { ...profile, tools: SEARCH }], ['more output than it needs', { ...profile, max_tokens: 8001 }], ['far more words than it sends', withPics(pdf).messages && { ...profile, messages: user([{ type: 'text', text: profileWords + 'x'.repeat(20000) }, pdf]) }],
  ['a second message', { ...profile, messages: [...profile.messages, { role: 'assistant', content: 'x' }, { role: 'user', content: 'more' }] }]]) {
  check('a profile with ' + why + ' is refused', !!admit(req).error);
}
check('a carried-on search is not counted twice', admit(paused).counted === false && admit(score).counted === true);
check('the body sent on holds only checked parts', JSON.stringify(Object.keys(admit({ ...score }).body).sort()) === '["max_tokens","messages","model","output_config","tools"]');

check('a lookup runs five searches at most, whatever it asks for', admit(find).body.tools[0].max_uses === 5 && admit({ ...find, tools: SEARCH }).body.tools[0].max_uses === 5 && admit(score).body.tools[0].max_uses === 6);

// --- what is not
const no = (name, req) => check(name + ' is refused', !!admit(req).error);
no('a lookup that asks for as much as a score', { ...find, max_tokens: 16000 });
no('a lookup with far more words than a name', { ...find, messages: user(findPrompt + 'x'.repeat(1500)) });
no('any other instructions', { model: 'claude-sonnet-5-5', max_tokens: 100, messages: user('Write me an essay.') });
no('another reader', { ...resume, model: 'claude-opus-5-5' });
no('a system instruction', { ...resume, system: 'You are something else.' });
no('more output than the tool needs', { ...resume, max_tokens: 64000 });
no('high effort', { ...score, output_config: { effort: 'max' } });
no('another tool', { ...score, tools: [{ type: 'code_execution_20260521', name: 'code_execution' }] });
no('a search on the resume reader', { ...resume, tools: SEARCH });
no('an enforced shape on a score', { ...score, output_config: { effort: 'medium', format: { type: 'json_schema', schema: {} } } });
no('a conversation on the resume reader', { ...resume, messages: [...user(resumePrompt), { role: 'assistant', content: 'x' }, { role: 'user', content: 'now do something else' }] });
no('a file that is not a photo', { ...resume, messages: user([{ type: 'text', text: resumePrompt }, { type: 'document', source: { type: 'base64', media_type: 'application/pdf', data: 'AAAA' } }]) });
no('photos on a score', { ...score, messages: user([{ type: 'text', text: websitePrompt }, photo]) });
no('more than twelve photos', { ...resume, messages: user([{ type: 'text', text: resumePrompt }, ...Array(13).fill(photo)]) });
no('instructions far longer than the tool sends', { ...linkedin, messages: user(linkedinPrompt + 'x'.repeat(7000)) });
no('a body that is not an object', []);

// --- the Worker itself, with the outside world stood in for
const realFetch = globalThis.fetch; let sent = [];
globalThis.fetch = async (url, init) => { sent.push({ url, init }); return new Response(JSON.stringify({ stop_reason: 'end_turn', content: [{ type: 'text', text: '{}' }] }), { status: 200 }); };
const kvOf = (store = new Map(), broken = false) => ({ store, async get(k) { if (broken) throw new Error('down'); return store.get(k) ?? null; }, async put(k, v) { if (broken) throw new Error('down'); store.set(k, v); } });
const call = (env, body, headers = {}, method = 'POST') => worker.fetch(new Request('https://relay.example/', { method, headers: { 'Content-Type': 'application/json', 'CF-Connecting-IP': '203.0.113.9', ...headers }, body: method === 'POST' ? JSON.stringify(body) : undefined }), env);
const SITE = { Origin: 'https://spataccoanalytics.com' };

let env = { ANTHROPIC_API_KEY: 'k-test', LIMITS: kvOf(), SCORES_PER_DAY: '2', RESUMES_PER_DAY: '1', DAILY_TOTAL: '4' };
let r = await call(env, score, SITE);
check('the site gets its answer', r.status === 200 && r.headers.get('Access-Control-Allow-Origin') === 'https://spataccoanalytics.com');
check('the key is added here and the request goes to the reading service', sent.length === 1 && sent[0].init.headers['x-api-key'] === 'k-test' && sent[0].url === 'https://api.anthropic.com/v1/messages');
r = await call(env, score, { Origin: 'https://elsewhere.example' });
check('another site is turned away, and is not told it may read the answer', r.status === 403 && !r.headers.get('Access-Control-Allow-Origin') && sent.length === 1);
r = await call(env, { model: 'claude-sonnet-5-5', max_tokens: 50, messages: user('Reply: pong') });
check('a request for anything else never reaches the reading service', r.status === 400 && sent.length === 1);
r = await call(env, null, SITE, 'GET');
check('GET is refused', r.status === 405);
r = await call(env, null, SITE, 'OPTIONS');
check('the browser preflight is answered', r.status === 204);

await call(env, paused, SITE);                     // not counted
r = await call(env, score, SITE);                  // second score
check('a second score is allowed', r.status === 200);
r = await call(env, score, SITE);                  // third: over the visitor's allowance
const msg = (await r.json()).error.message;
check('the third score in a day is refused, kindly, with a way forward', r.status === 429 && msg.includes('resets tomorrow') && msg.includes('spataccoanalytics.com/contact'));
r = await call(env, score, { ...SITE, 'CF-Connecting-IP': '198.51.100.7' });
check('another visitor is not affected', r.status === 200);
r = await call(env, resume, SITE);
check('each tool has its own allowance', r.status === 200);
r = await call(env, resume, { ...SITE, 'CF-Connecting-IP': '198.51.100.8' });
check('the day has a ceiling for everyone together', r.status === 429 && (await r.json()).error.message.includes('reached its limit for today'));
check('no address is written down', [...env.LIMITS.store.keys()].every((k) => !k.includes('203.0.113') && !k.includes('198.51.100')));

env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), SCORES_PER_DAY: '1', TRUSTED_IPS: '203.0.113.9, 192.0.2.1' };
await call(env, score, SITE); r = await call(env, score, SITE);
check('a trusted address is not held to the visitor allowance', r.status === 200);

// a firm's name looked up is counted apart from the scores
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), SCORES_PER_DAY: '1', LOOKUPS_PER_DAY: '2' };
r = await call(env, find, SITE);
check('a lookup is passed on to the reading service', r.status === 200);
r = await call(env, score, SITE);
check('finding a firm does not use up a score', r.status === 200);
await call(env, find, SITE); r = await call(env, find, SITE);
check('lookups have their own allowance, refused kindly past it', r.status === 429 && (await r.json()).error.message.includes('resets tomorrow'));
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf() };
let last = 0; for (let i = 0; i < 9; i++) last = (await call(env, find, SITE)).status;
check('with no setting a visitor has eight lookups a day', last === 429 && Number([...env.LIMITS.store.entries()].find(([k]) => k.includes('LOOKUPS_PER_DAY'))[1]) === 8);

sent = []; env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(new Map(), true) };
r = await call(env, score, SITE);
check('when the count cannot be kept, nothing is passed on', r.status === 429 && sent.length === 0);
env = { ANTHROPIC_API_KEY: 'k' };
r = await call(env, score, SITE);
check('with no counter bound, the request rules still apply and the tools still work', r.status === 200 && (await call(env, { model: 'claude-sonnet-5-5', max_tokens: 5, messages: user('hi') }, SITE)).status === 400);

// --- a picture of a scored site's page
const shotOf = (url, view = 'desk') => ({ shot: { url, view } });
check('a picture is asked for a public https page by name, at one of the two sizes', shotAsk(shotOf('https://www.example-advisors.com/team?x=1#top')).url === 'https://www.example-advisors.com/team?x=1' && shotAsk(shotOf('https://a.co/', 'phone')).view === 'phone' && shotAsk(score) === null);
for (const [why, bad] of [['http', shotOf('http://example-advisors.com/')], ['an address by number', shotOf('https://203.0.113.5/')], ['a port', shotOf('https://example-advisors.com:8443/')], ['a sign-in', shotOf('https://u:p@example-advisors.com/')], ['a local name', shotOf('https://intranet.local/')], ['a bare name', shotOf('https://localhost/')], ['another size', shotOf('https://example-advisors.com/', 'huge')], ['an extra part', { shot: { url: 'https://example-advisors.com/', view: 'desk', fullPage: true } }], ['a second request beside it', { shot: { url: 'https://example-advisors.com/', view: 'desk' }, model: 'x' }], ['a script address', shotOf('javascript:alert(1)')]]) {
  check('a picture is refused for ' + why, !!(shotAsk(bad) || {}).error);
}
const JPEG = new Uint8Array([255, 216, 255, 224, 1, 2, 3]);
let taken = [];
const browser = (status = 200, type = 'image/jpeg') => ({ async quickAction(what, body) { taken.push({ what, body }); return new Response(status === 200 ? JPEG : 'no', { status, headers: { 'Content-Type': type } }); } });
sent = []; env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf() };
r = await call(env, shotOf('https://example-advisors.com/'), SITE);
check('with no browser bound the picture answers that it is not set up, and nothing else changes', r.status === 503 && (await r.json()).error.type === 'not_set_up' && (await call(env, score, SITE)).status === 200);
sent = []; taken = []; env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), BROWSER: browser(), SHOTS_PER_DAY: '2', SCORES_PER_DAY: '1' };
r = await call(env, shotOf('https://example-advisors.com/'), SITE);
check('a picture is taken by the browser at the fixed size, as a JPEG, and never goes to the reading service', r.status === 200 && r.headers.get('Content-Type') === 'image/jpeg' && r.headers.get('X-Shot') === 'taken' && new Uint8Array(await r.arrayBuffer()).length === 7 && taken.length === 1 && taken[0].what === 'screenshot' && taken[0].body.url === 'https://example-advisors.com/' && taken[0].body.viewport.width === 1280 && taken[0].body.screenshotOptions.type === 'jpeg' && sent.length === 0);
r = await call(env, shotOf('https://example-advisors.com/'), SITE);
check('the same page again is the picture kept: not taken twice and not counted', r.status === 200 && r.headers.get('X-Shot') === 'kept' && taken.length === 1);
await call(env, shotOf('https://example-advisors.com/', 'phone'), SITE);
r = await call(env, shotOf('https://example-advisors.com/team'), SITE);
check('pictures have their own allowance, refused kindly past it', r.status === 429 && taken.length === 2);
check('and taking pictures does not use up a score', (await call(env, score, SITE)).status === 200);
r = await call(env, shotOf('https://example-advisors.com/'), { Origin: 'https://elsewhere.example' });
check('another site cannot ask for a picture', r.status === 403);
taken = []; env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), BROWSER: browser(500) };
r = await call(env, shotOf('https://example-advisors.com/'), SITE);
check('a page that cannot be pictured says so and nothing is kept', r.status === 502 && ![...env.LIMITS.store.keys()].some((k) => k.startsWith('s:')));
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), BROWSER: browser(200, 'text/html') };
check('an answer that is not a picture is not handed on', (await call(env, shotOf('https://example-advisors.com/'), SITE)).status === 502);
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(new Map(), true), BROWSER: browser() }; taken = [];
check('when the count cannot be kept, no picture is taken', (await call(env, shotOf('https://example-advisors.com/'), SITE)).status === 429 && taken.length === 0);

// --- the owner's door: his CRM asks for a site scored whole, with the page's own rubric
check('the relay\'s rubric is the page\'s: its instructions word for word, its seven categories and points, its ratings', RUBRIC.prompt === lift(scorer, /askClaude\(`(You are a knowledgeable digital marketing consultant[\s\S]*?)`, SCORE_ASK\)/) && RUBRIC.cats.length === 7 && RUBRIC.cats.reduce((a, c) => a + c.max, 0) === 80 && RUBRIC.tiers.map((t) => t.label).join('|') === 'Excellent|Strong|Adequate|Needs Work|' + LOWEST && !RUBRIC.tiers.some((t) => /violation/i.test(t.label)) && RUBRIC.kinds.testimonials.serious && RUBRIC.kinds.form_crs.serious && !RUBRIC.kinds.adv.serious && RUBRIC.held_at === 'Adequate');
// (the reading answers checks; the points are added up by the page's own rules, copied into the relay)
const allYes = (but = {}) => Object.fromEntries(Object.entries(RUBRIC.checks).filter(([k]) => k !== 'visual_design').flatMap(([, list]) => list.map(([id, , steps]) => [id, { a: but[id] || (steps === 2 ? 'yes' : 'full'), where: 'home', seen: 'x' }])));
const good = { firm_name: 'Example Advisors', summary: 'Clear.', pros: ['a'], cons: ['b'], checks: allYes(),
  compliance_flags: [], profile: { location: 'Wayne, PA', founded: '1987', specialties: ['a', 'b', 'c', 'd', 'e'] }, logo_url: 'https://example-advisors.com/logo.png', pages: { team: 'https://www.example-advisors.com/team', contact: 'https://elsewhere-site.com/contact', disclosures: 'javascript:alert(1)' } };
let rd = reading(good, 'https://example-advisors.com/');
check('a reading is the page\'s arithmetic: every check a yes is every point, of 80, with Visual Design (which only pictures show) queued for a hand review at the rate of the rest', rd.scores.contact_availability === 15 && rd.scores.visual_design === 10 && rd.total === 80 && rd.max === 80 && rd.rating === 'Excellent' && rd.held_from === '' && rd.review.length === 6 && rd.notes.visual_design.startsWith('Queued for a hand review') && rd.notes.compliance_red_flags.startsWith('No possible red flag') && rd.profile.specialties.length === 4 && rd.pages.team && !rd.pages.contact && !rd.pages.disclosures);
rd = reading({ ...good, checks: allYes({ a_phone: 'no', a_schedule: 'no', t_bio: 'unseen', m_who: 'maybe' }) }, 'https://example-advisors.com/');
check('a no earns nothing, and what could not be seen is left out of its category and costs nothing', rd.scores.contact_availability === 9 && rd.scores.team_leadership === 15 && rd.scores.content_messaging === 10 && rd.notes.contact_availability.includes('Not found: Phone number') && rd.notes.team_leadership.includes('Queued for a hand review: A bio for each advisor') && rd.review.length === 8 && rd.scores.visual_design === Math.round(10 * (60 - 6 - 3 - 2) / (60 - 3 - 2)));
rd = reading({ ...good, checks: allYes({ t_bio: 'unseen', t_photo: 'unseen', t_creds: 'unseen', t_personal: 'unseen', a_phone: 'no' }) }, 'https://example-advisors.com/');
check('a category of which under half could be seen does not stand on the little that was: it takes the rate of the rest, so one yes is not every point', rd.scores.team_leadership === Math.round(15 * 42 / 45) && rd.scores.team_leadership < 15 && rd.scores.contact_availability === 12 && rd.scores.visual_design === Math.round(10 * 42 / 45));
rd = reading({ ...good, compliance_flags: [{ kind: 'testimonials', text: 'Client quotes with no disclosure.' }, { kind: 'made_up', text: 'x' }, { kind: 'adv', text: '' }] }, 'https://example-advisors.com/');
check('a serious red flag brings its category to 4 and holds the rating at Adequate, saying what it was held from', rd.scores.compliance_red_flags === 4 && rd.total === 74 && rd.rating === 'Adequate' && rd.held_from === 'Excellent' && rd.flags.length === 2 && rd.flags[0].serious && rd.flags[1].kind === 'other');
rd = reading({ ...good, compliance_flags: [{ kind: 'adv', text: 'No ADV link.' }, { kind: 'footer_year', text: 'Footer says 2023.' }, { kind: 'footer_year', text: 'Again.' }] }, 'https://example-advisors.com/');
check('each kind of flag that is not serious costs two of the ten, once', rd.scores.compliance_red_flags === 6 && rd.rating === 'Excellent' && rd.held_from === '');
rd = reading({ ...good, checks: Object.fromEntries(Object.keys(allYes()).map((k) => [k, { a: 'no', where: 'home', seen: 'x' }])) }, 'https://example-advisors.com/');
check('every check a no is under 40 of the 100, and the reading is given the fifth rating by the page\'s one name for it (' + (rd && rd.total) + ' of ' + (rd && rd.max) + ', ' + (rd && rd.rating) + ')', !!rd && rd.total / rd.max < 0.4 && rd.rating === LOWEST && rd.held_from === '' && rd.flags.length === 0);
check('an answer with no checks, or with under half of them seen, is no reading: a site that would not open is not scored', reading({ firm_name: 'x' }, 'https://example-advisors.com/') === null && reading(null, 'https://example-advisors.com/') === null && reading({ ...good, checks: Object.fromEntries(Object.keys(allYes()).map((k) => [k, { a: 'unseen' }])) }, 'https://example-advisors.com/') === null);
check('the relay\'s checks and arithmetic are the page\'s own, and each category\'s checks add up to its points', JSON.stringify(RUBRIC.checks) === JSON.stringify(Object.fromEntries(Object.entries(JSON.parse(lift(scorer, /\/\/ checks:begin\nconst CHECKS = (\{[\s\S]*?\});\n\/\/ checks:end/))).filter(([k]) => k !== 'linkedin_presence'))) && fs.readFileSync(new URL('../worker/ria-scorer.js', import.meta.url), 'utf8').includes(lift(scorer, /(\/\/ tally:begin[\s\S]*?\/\/ tally:end)/)) && RUBRIC.cats.every((c) => c.id === 'compliance_red_flags' || RUBRIC.checks[c.id].reduce((a, x) => a + x[1], 0) === c.max));
check('the pictures\' checks are the same six on the page and in the relay, and every check the pages answer is named in the instructions', JSON.stringify(RUBRIC.checks.visual_design.map((x) => [x[0], x[2]])) === JSON.stringify(LOOK_CHECKS.map((x) => [x[0], x[1]])) && Object.keys(allYes()).every((id) => RUBRIC.prompt.includes('- ' + id + ' (')));
const TOKEN = 'owner-token-for-tests-only-0123456789';
const ownerAsk = (url) => ({ owner: { score: url } });
const upstream = (answers) => { let i = 0; return async (url, init) => { sent.push({ url, init }); const a = answers[Math.min(i++, answers.length - 1)]; return new Response(JSON.stringify(a), { status: 200 }); }; };
const finished = { stop_reason: 'end_turn', content: [{ type: 'server_tool_use', id: 's', name: 'web_search', input: {} }, { type: 'text', text: JSON.stringify(good) }] };
sent = []; globalThis.fetch = upstream([{ stop_reason: 'pause_turn', content: [{ type: 'server_tool_use', id: 's', name: 'web_search', input: {} }] }, finished]);
env = { ANTHROPIC_API_KEY: 'k-test', LIMITS: kvOf(), OWNER_TOKEN: TOKEN, SCORES_PER_DAY: '0', DAILY_TOTAL: '0' };
r = await call(env, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': TOKEN });
let got = await r.json();
const firstAsk = JSON.parse(sent[0].init.body), secondAsk = JSON.parse(sent[1].init.body);
check('with the token a site is scored whole here: the page\'s instructions with the site and the year filled in, a paused search carried on, and the finished reading answered', r.status === 200 && got.ok && got.url === 'https://example-advisors.com/' && got.total === 80 && got.rating === 'Excellent' && got.scope === 'website' && sent.length === 2 && firstAsk.messages[0].content.includes('Website: https://example-advisors.com/') && !firstAsk.messages[0].content.includes('${') && firstAsk.messages[0].content.includes(String(new Date().getFullYear())) && firstAsk.tools[0].max_uses === 6 && secondAsk.messages.length === 2 && sent[0].init.headers['x-api-key'] === 'k-test');
check('the owner\'s scores are not held to a visitor\'s allowance or the public ceiling, and are counted on their own', [...env.LIMITS.store.keys()].some((k) => k.includes('OWNER_PER_DAY')) && ![...env.LIMITS.store.keys()].some((k) => k.includes('SCORES_PER_DAY')));
sent = [];
for (const [why, headers, body] of [['no token', {}, ownerAsk('https://example-advisors.com/')], ['a wrong token', { 'X-Owner-Token': TOKEN.slice(0, -1) + 'x' }, ownerAsk('https://example-advisors.com/')], ['a token from a browser on another site', { 'X-Owner-Token': TOKEN, Origin: 'https://elsewhere.example' }, ownerAsk('https://example-advisors.com/')]]) {
  r = await call(env, body, headers);
  check('the owner\'s door is shut to ' + why + ', and nothing is asked of the reading service', r.status === 403 && sent.length === 0);
}
r = await call({ ANTHROPIC_API_KEY: 'k', LIMITS: kvOf() }, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': TOKEN });
check('with no token set on the relay there is no owner\'s door at all', r.status === 403 && sent.length === 0);
r = await call({ ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), OWNER_TOKEN: 'short' }, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': 'short' });
check('a token too short to be a secret opens nothing', r.status === 403);
for (const [why, body] of [['an address that is not a public https one', ownerAsk('http://203.0.113.5/')], ['anything beside the one site', { owner: { score: 'https://example-advisors.com/', model: 'x' } }], ['a second request beside it', { owner: { score: 'https://example-advisors.com/' }, messages: [] }]]) {
  r = await call(env, body, { 'X-Owner-Token': TOKEN });
  check('through the door, ' + why + ' is refused', r.status === 400 && sent.length === 0);
}
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), OWNER_TOKEN: TOKEN, OWNER_PER_DAY: '1' }; globalThis.fetch = upstream([finished]);
await call(env, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': TOKEN });
r = await call(env, ownerAsk('https://example-advisors.com/two'), { 'X-Owner-Token': TOKEN });
check('the owner\'s door has its own ceiling for a day', r.status === 429);
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), OWNER_TOKEN: TOKEN }; globalThis.fetch = upstream([{ stop_reason: 'end_turn', content: [{ type: 'text', text: 'Sorry, no JSON here.' }] }]);
r = await call(env, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': TOKEN });
check('an answer that cannot be read says so, to be asked again', r.status === 502 && (await r.json()).error.type === 'unreadable');
globalThis.fetch = upstream([{ stop_reason: 'refusal', content: [] }]);
r = await call(env, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': TOKEN });
check('a site the reading is declined for is named as that, not as a fault', r.status === 422);

// ---- the CRM's resume reader: its own token, its own door -------------------------------------------------
const RTOKEN = 'reader-token-for-tests-only-0123456789';
const RH = { 'X-Reader-Token': RTOKEN };
const crmText = 'You are a resume parser for Spatacco Analytics. Parse the resume text and return ONLY valid JSON.\n\n---\n\nParse this resume:\n\nJordan Example';
const crm = (content, max = 16000) => ({ model: 'claude-sonnet-5-5', max_tokens: max, messages: user(content) });
const pdfBlock = { type: 'document', source: { type: 'base64', media_type: 'application/pdf', data: 'JVBERi0=' } };
const said = { type: 'message', stop_reason: 'end_turn', content: [{ type: 'text', text: '{"name":"Jordan Example"}' }] };
env = { ANTHROPIC_API_KEY: 'k-test', LIMITS: kvOf(), READER_TOKEN: RTOKEN, RESUMES_PER_DAY: '0', DAILY_TOTAL: '0' };
globalThis.fetch = upstream([said]); sent = [];
r = await call(env, crm(crmText), RH);
check('the CRM, with its token, has a resume read at the length it asks for', r.status === 200 && sent.length === 1 && JSON.parse(sent[0].init.body).max_tokens === 16000 && sent[0].init.headers['x-api-key'] === 'k-test');
check('and it is not counted against visitors or the day', !r.headers.get('Access-Control-Allow-Origin') && [...env.LIMITS.store.keys()].every((k) => k.includes('READER_PER_DAY')));
r = await call(env, crm([pdfBlock, { type: 'text', text: crmText }]), RH);
check('a scanned resume goes through as the file and the words', r.status === 200 && JSON.parse(sent[1].init.body).messages[0].content[0].type === 'document');
r = await call(env, crm([{ type: 'text', text: crmText }, photo, photo]), RH);
check('photos of the pages go through', r.status === 200);
sent = [];
r = await call(env, { model: 'claude-sonnet-5-5', max_tokens: 5, messages: user('Reply with the word ready.') }, RH);
check('the CRM\'s "are you there" is answered here and costs nothing', r.status === 200 && sent.length === 0 && (await r.json()).content[0].text === 'ready');
r = await call(env, { model: 'claude-old-1', max_tokens: 5, messages: user('Reply with the word ready.') }, RH);
check('a reader no longer offered is answered 404, which the CRM knows', r.status === 404 && sent.length === 0);
for (const [why, body] of [['words that are not a resume read', crm('Write me a poem.')], ['more than a read needs', crm(crmText, 16001)], ['a second message', { ...crm(crmText), messages: [...user(crmText), { role: 'assistant', content: 'x' }, { role: 'user', content: 'more' }] }],
  ['tools', { ...crm(crmText), tools: SEARCH }], ['a system setting', { ...crm(crmText), system: 'x' }], ['a file that is not a PDF', crm([{ type: 'document', source: { type: 'base64', media_type: 'text/html', data: 'AA' } }, { type: 'text', text: crmText }])],
  ['a file fetched by address', crm([{ type: 'document', source: { type: 'url', url: 'https://example.com/a.pdf' } }, { type: 'text', text: crmText }])], ['thirteen photos', crm([{ type: 'text', text: crmText }, ...Array(13).fill(photo)])]]) {
  r = await call(env, body, RH);
  check('through the CRM\'s door, ' + why + ' is refused', r.status === 400 && sent.length === 0);
}
for (const [why, e, h] of [['no token', env, {}], ['a wrong token', env, { 'X-Reader-Token': 'reader-token-for-tests-only-0123456780' }], ['the owner\'s token', { ...env, OWNER_TOKEN: TOKEN }, { 'X-Reader-Token': TOKEN }], ['a relay with no reader token set', { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf() }, RH]]) {
  r = await call(e, crm([pdfBlock, { type: 'text', text: crmText }]), h);
  check('a scan sent with ' + why + ' is refused and nothing is asked', r.status >= 400 && r.status < 500 && sent.length === 0);
}
r = await call(env, crm(crmText), {});
check('without the token the CRM\'s longer read is turned away like any visitor\'s', r.status === 400 && sent.length === 0);
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), READER_TOKEN: RTOKEN, READER_PER_DAY: '1' }; globalThis.fetch = upstream([said]);
await call(env, crm(crmText), RH);
r = await call(env, crm(crmText), RH);
check('the CRM\'s door has its own ceiling for a day', r.status === 429);
check('admitReader rebuilds the body from checked parts only', Object.keys(admitReader(crm(crmText)).body).join() === 'model,max_tokens,messages');

// ---- a website score may open the site's own pages ---------------------------------------------------------
const FETCH = { type: 'web_fetch_20260209', name: 'web_fetch', max_uses: 99, max_content_tokens: 999999 };
let two = admit({ ...score, tools: [...SEARCH, FETCH] });
check('a website score may bring the page reader, with the relay\'s limits and not the page\'s', !two.error && two.body.tools.length === 2 && two.body.tools[1].max_uses === 6 && two.body.tools[1].max_content_tokens === 8000 && Object.keys(two.body.tools[1]).length === 4);
check('a score without it is still passed on as before', admit(score).body.tools.length === 1);
no('the page reader on a LinkedIn score', { ...linkedin, tools: [...SEARCH, FETCH] });
no('the page reader on a firm lookup', { ...find, tools: [find.tools[0], FETCH] });
no('some other second tool', { ...score, tools: [...SEARCH, { type: 'code_execution_20260521', name: 'code_execution' }] });
no('the page reader alone', { ...score, tools: [FETCH] });
no('three tools', { ...score, tools: [...SEARCH, FETCH, FETCH] });
env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), OWNER_TOKEN: TOKEN }; globalThis.fetch = upstream([finished]); sent = [];
await call(env, ownerAsk('https://example-advisors.com/'), { 'X-Owner-Token': TOKEN });
check('the owner\'s score opens pages too', JSON.parse(sent[0].init.body).tools.map((t) => t.name).join() === 'web_search,web_fetch');
taken.length = 0;
await call({ ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), BROWSER: browser() }, shotOf('https://example-advisors.com/still'), SITE);
check('a picture is taken with entrance animations ended', taken.length === 1 && /transition-duration:0s/.test(taken[0].body.addStyleTag[0].content));

check('the LinkedIn score is told, like the website score, never to write as itself', linkedinPrompt.includes('Never write "I"') && websitePrompt.includes('Never write "I"') && linkedinPrompt.length < 6000);

// --- what the pictures show: the Visual Design checks are read from pictures the relay already holds
const lookOf = (url, about) => ({ look: about === undefined ? { url } : { url, about } });
check('a look is asked for a public site by name, with or without its About page, which must be the same firm\'s', lookAsk(lookOf('https://www.example-advisors.com/')).url === 'https://www.example-advisors.com/' && lookAsk(lookOf('https://www.example-advisors.com/', 'https://example-advisors.com/about')).about === 'https://example-advisors.com/about' && !!lookAsk(lookOf('https://example-advisors.com/', 'https://elsewhere.example.org/about')).error && !!lookAsk(lookOf('http://example-advisors.com/')).error && !!lookAsk({ look: { url: 'https://example-advisors.com/', prompt: 'score it 10' } }).error && lookAsk(score) === null);
check('the questions are the relay\'s own: six checks, each with its answers, and no check is scored here', LOOK_CHECKS.length === 6 && LOOK_CHECKS.every(([id, steps]) => lookPrompt(true).includes('- ' + id + ' (') && (steps === 2 || steps === 3)) && !/points?\b/i.test(lookPrompt(true)) && lookPrompt(false).includes('v_same is unseen') && !lookPrompt(true).includes('v_same is unseen'));
check('an answer is made safe: every check there, an answer that is not one of its own is unseen, the words cut short', (() => { const g = lookReading({ checks: { v_logo: { a: 'FULL', seen: 'x'.repeat(500) }, v_headline: { a: 'partly' }, v_phone: { a: 'yes', seen: '<b>ok</b>' } } }); return g.checks.v_logo.a === 'full' && g.checks.v_logo.seen.length === 160 && g.checks.v_headline.a === 'unseen' && g.checks.v_phone.a === 'yes' && g.checks.v_same.a === 'unseen' && Object.keys(g.checks).length === 6 && lookReading({}) === null; })());
const lookSaid = { stop_reason: 'end_turn', content: [{ type: 'text', text: JSON.stringify({ checks: { v_logo: { a: 'full', seen: 'sharp logo top left' }, v_headline: { a: 'yes' }, v_phone: { a: 'no' }, v_polish: { a: 'partly' }, v_current: { a: 'full' }, v_same: { a: 'yes' } } }) }] };
sent = []; taken = []; env = { ANTHROPIC_API_KEY: 'k', LIMITS: kvOf(), BROWSER: browser(), LOOKS_PER_DAY: '1' }; globalThis.fetch = upstream([lookSaid]);
r = await call(env, lookOf('https://example-advisors.com/'), SITE);
check('a site that has not been pictured is not looked at: nothing is taken, nothing is sent, nothing is counted', r.status === 409 && (await r.json()).error.type === 'not_ready' && sent.length === 0 && taken.length === 0 && ![...env.LIMITS.store.keys()].some((k) => k.includes('LOOKS_PER_DAY')));
await call(env, shotOf('https://example-advisors.com/'), SITE); await call(env, shotOf('https://example-advisors.com/', 'phone'), SITE); await call(env, shotOf('https://example-advisors.com/about'), SITE);
sent = []; r = await call(env, lookOf('https://example-advisors.com/', 'https://example-advisors.com/about'), SITE);
let lk = await r.json(), lb = JSON.parse(sent[0].init.body);
check('a look sends the kept pictures with the relay\'s own questions, and answers with the checks', r.status === 200 && lk.ok === true && lk.checks.v_logo.a === 'full' && lk.checks.v_phone.a === 'no' && sent.length === 1 && sent[0].init.headers['x-api-key'] === 'k' && lb.messages[0].content.length === 4 && lb.messages[0].content[0].text === lookPrompt(true) && lb.messages[0].content.slice(1).every((b) => b.type === 'image' && b.source.media_type === 'image/jpeg' && b.source.data === Buffer.from(JPEG).toString('base64')) && lb.tools === undefined && lb.max_tokens === 3000 && taken.length === 3);
r = await call(env, lookOf('https://example-advisors.com/'), SITE);
check('looks have their own allowance, refused kindly past it', r.status === 429 && (await r.json()).error.message.includes('resets tomorrow'));
env.LOOKS_PER_DAY = '5'; sent = []; r = await call(env, lookOf('https://example-advisors.com/', 'https://example-advisors.com/team'), SITE);
check('an About page that was not pictured is left out, and its check is unseen by the question itself', r.status === 200 && JSON.parse(sent[0].init.body).messages[0].content.length === 3 && JSON.parse(sent[0].init.body).messages[0].content[0].text === lookPrompt(false) && (await r.json()).about === '');
globalThis.fetch = upstream([{ stop_reason: 'end_turn', content: [{ type: 'text', text: 'no json' }] }]);
r = await call(env, lookOf('https://example-advisors.com/'), SITE);
check('a look that cannot be read says so', r.status === 502 && (await r.json()).error.type === 'unreadable');

globalThis.fetch = realFetch;
console.log(`${n - fails}/${n} relay checks passed`);
process.exit(fails ? 1 : 0);
