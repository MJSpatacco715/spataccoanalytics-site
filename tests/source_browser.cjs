// Where a visitor came from, in a real browser against the real endpoints. Run by tests/arrive_test.sh, which
// serves a copy of site/ with PHP and hands this the address and the folder the endpoints keep their lines in:
//   node tests/source_browser.cjs http://127.0.0.1:PORT /path/to/sa-leads
// The relay is stood in for: no lookup and no score leaves the machine. The record (score/run.php), the lead
// (score/lead.php) and the contact form (contact/submit.php) are the site's own, writing to that folder.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const base = process.argv[2], kept = process.argv[3];
const fails = []; let n = 0;
function check(name, pass) { n++; if (!pass) fails.push(name); }
const lines = (f) => { try { return fs.readFileSync(path.join(kept, f), 'utf8').split('\n').filter(Boolean).map((l) => JSON.parse(l)); } catch (e) { return []; } };
const settle = async (f, want, ms = 6000) => { const t = Date.now(); while (Date.now() - t < ms) { if (lines(f).length >= want) return; await new Promise((r) => setTimeout(r, 100)); } };

const page0 = fs.readFileSync(path.join(__dirname, '..', 'site', 'tools', 'website-scorer', 'index.html'), 'utf8');
const CHECKS = JSON.parse(page0.match(/\/\/ checks:begin\nconst CHECKS = (\{[\s\S]*?\});\n\/\/ checks:end/)[1]);
const IDS = Object.entries(CHECKS).filter(([k]) => k !== 'visual_design' && k !== 'linkedin_presence').flatMap(([, l]) => l.map((x) => x[0]));
const SCORED = JSON.stringify({ firm_name: 'Smith Wealth Management', summary: 'Clear site.', pros: ['a'], cons: ['b'], checks: Object.fromEntries(IDS.map((id) => [id, { a: 'yes', where: 'home', seen: 'x' }])) });
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const TAGGED = '/tools/website-scorer/?utm_source=press&utm_medium=release&utm_campaign=presence-index-launch';

(async () => {
  const browser = await chromium.launch();
  const visitor = async (opts) => {
    const ctx = await browser.newContext({ viewport: { width: 1255, height: 607 }, userAgent: UA, ...opts });
    const page = await ctx.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(String(e)));
    await page.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
    await page.route(/ria-scorer\.[a-z-]+\.workers\.dev/, (route) => {
      const req = route.request(), cors = { 'Access-Control-Allow-Origin': '*' };
      if (req.method() === 'OPTIONS') return route.fulfill({ status: 204, headers: { ...cors, 'Access-Control-Allow-Headers': 'Content-Type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' } });
      const body = JSON.parse(req.postData() || '{}');
      if (body.shot || body.look) return route.fulfill({ status: 503, contentType: 'application/json', headers: cors, body: JSON.stringify({ type: 'error', error: { type: 'x', message: 'not set up' } }) });
      return route.fulfill({ status: 200, contentType: 'application/json', headers: cors, body: JSON.stringify({ stop_reason: 'end_turn', content: [{ type: 'text', text: SCORED }] }) });
    });
    return { ctx, page, errors };
  };
  const source = (page) => page.evaluate(() => window.saSource());

  // --- the press address, then a look round the site, then a score and an unlock
  {
    const { ctx, page, errors } = await visitor();
    await page.goto(base + '/presence-index/', { waitUntil: 'load' });
    await page.waitForURL(/\/tools\/website-scorer\/\?/, { timeout: 8000 });
    await page.waitForLoadState('load');
    check('the press address lands on the scorer with its three tags (' + page.url().replace(base, '') + ')', page.url() === base + TAGGED);
    await settle('scorer-arrivals.jsonl', 1);
    let arr = lines('scorer-arrivals.jsonl');
    check('one load, one arrival (' + arr.length + ')', arr.length === 1);
    const a0 = arr[0] || {};
    check('the arrival is the press release, on a computer, landed on the scorer', a0.kind === 'arrive' && a0.utm_source === 'press' && a0.utm_medium === 'release' && a0.utm_campaign === 'presence-index-launch' && a0.ua_type === 'desktop' && a0.landing === '/tools/website-scorer/' && a0.via === '' && a0.referrer === '');
    check('the scorer opened as it always does, with no error', errors.length === 0 && await page.evaluate(() => !!document.getElementById('inp-website')));

    // on to the services page by the scorer's own link, then back by the services page's link to the scorer
    await Promise.all([page.waitForURL(/\/services\/\?utm_source=scorer/), page.evaluate(() => { location.href = document.querySelector('a[href^="/services/?utm_source=scorer"]').href; })]);
    await page.waitForLoadState('load');
    const onServices = await source(page);
    check('on the services page the visitor is still the press release, reached by the scorer', onServices.utm_source === 'press' && onServices.utm_campaign === 'presence-index-launch' && onServices.via === 'scorer' && onServices.landing === '/tools/website-scorer/');
    await Promise.all([page.waitForURL(/website-scorer\/\?scope=website&utm_source=services/), page.click('a[href*="website-scorer/?scope=website&utm_source=services"]')]);
    await page.waitForLoadState('load');
    await settle('scorer-arrivals.jsonl', 2);
    arr = lines('scorer-arrivals.jsonl');
    const a1 = arr[1] || {};
    check('the second load of the scorer is a second arrival: still press, by way of the services page (' + arr.length + ')', arr.length === 2 && a1.utm_source === 'press' && a1.utm_medium === 'release' && a1.utm_campaign === 'presence-index-launch' && a1.via === 'services' && a1.run !== a0.run);

    await page.fill('#inp-website', 'smithwealth.example'); await page.click('#btn-analyze');
    await page.waitForSelector('#screen-results:not(.hidden)', { timeout: 20000 }).catch(() => {});
    await settle('scorer-runs.jsonl', 1);
    const sc = lines('scorer-runs.jsonl').find((r) => r.kind === 'score') || {};
    check('the score is kept as the press release, by way of the services page, on the arrival\'s run', sc.utm_source === 'press' && sc.utm_medium === 'release' && sc.utm_campaign === 'presence-index-launch' && sc.via === 'services' && sc.run === a1.run && sc.landing === '/tools/website-scorer/');
    await page.fill('#gate-name', 'Pat Visitor'); await page.fill('#gate-email', 'pat@example.com');
    await page.click('#btn-gate-submit');
    await settle('scorer.jsonl', 1);
    const lead = lines('scorer.jsonl')[0] || {};
    check('the unlock is kept as the press release too, with the same run', lead.utm_source === 'press' && lead.utm_medium === 'release' && lead.utm_campaign === 'presence-index-launch' && lead.via === 'services' && lead.run === a1.run && lead.email === 'pat@example.com');
    check('no arrival is kept among the runs, and nothing threw', lines('scorer-runs.jsonl').every((r) => r.kind !== 'arrive') && errors.length === 0);
    await ctx.close();
  }

  // --- an untagged link from an article: the outlet's host is what is known
  {
    const before = lines('scorer-arrivals.jsonl').length;
    const { ctx, page } = await visitor();
    await page.goto(base + '/tools/website-scorer/', { waitUntil: 'load', referer: 'https://www.advisor-news.example/2026/12/a-story?ref=home' });
    await settle('scorer-arrivals.jsonl', before + 1);
    const a = lines('scorer-arrivals.jsonl')[before] || {};
    check('an untagged arrival keeps the referring host, and only the host (' + a.referrer + ')', a.referrer === 'advisor-news.example' && a.utm_source === '' && a.via === '' && a.landing === '/tools/website-scorer/' && !JSON.stringify(a).includes('a-story'));
    await page.reload({ waitUntil: 'load' });
    await settle('scorer-arrivals.jsonl', before + 2);
    await page.waitForTimeout(500);
    const after = lines('scorer-arrivals.jsonl');
    check('a second load is a second arrival, no more, and still the same outlet (' + (after.length - before) + ')', after.length === before + 2 && after[before + 1].referrer === 'advisor-news.example');

    // the contact form, reached by the scorer's own link, says the same
    await Promise.all([page.waitForURL(/\/contact\/\?utm_source=scorer/), page.evaluate(() => { location.href = document.querySelector('a[href^="/contact/?utm_source=scorer"]').href; })]);
    await page.waitForLoadState('load');
    await page.fill('#contactName', 'Sam Reader'); await page.fill('#contactEmail', 'sam@example.com');
    await page.click('#form-send');
    await settle('contact.jsonl', 1);
    const c = lines('contact.jsonl')[0] || {};
    check('the contact form sends the outlet, the first page and the link that led to it', c.name === 'Sam Reader' && c.referrer === 'advisor-news.example' && c.landing === '/tools/website-scorer/' && c.via === 'scorer' && c.utm_source === '');
    await ctx.close();
  }

  // --- a link inside the site is never the source
  {
    const before = lines('scorer-arrivals.jsonl').length;
    const { ctx, page } = await visitor();
    await page.goto(base + '/services/', { waitUntil: 'load' });
    await Promise.all([page.waitForURL(/website-scorer\/\?scope=website&utm_source=services/), page.click('a[href*="website-scorer/?scope=website&utm_source=services"]')]);
    await page.waitForLoadState('load');
    await settle('scorer-arrivals.jsonl', before + 1);
    const a = lines('scorer-arrivals.jsonl')[before] || {};
    check('a visitor who came straight to the site has no outside source: the link inside it is "via" alone', a.utm_source === '' && a.utm_medium === '' && a.via === 'services' && a.referrer === '');
    await ctx.close();
  }

  // --- the printed code's short address is an outside source too, and a preview is told from a person
  {
    const before = lines('scorer-arrivals.jsonl').length;
    const { ctx, page } = await visitor({ userAgent: undefined });
    await page.goto(base + '/score/', { waitUntil: 'load' });
    await page.waitForURL(/\/tools\/website-scorer\/\?/, { timeout: 8000 });
    await page.waitForLoadState('load');
    await settle('scorer-arrivals.jsonl', before + 1);
    const a = lines('scorer-arrivals.jsonl')[before] || {};
    check('the leave-behind address still arrives as the leave-behind', a.utm_source === 'leave-behind' && a.utm_medium === 'qr' && a.via === '');
    check('a headless browser is kept as one, so previews can be told from people (' + a.ua_type + ')', a.ua_type === 'bot');
    await ctx.close();
  }

  await browser.close();
  if (fails.length) { console.log(fails.length + ' of ' + n + ' source checks failed:'); fails.forEach((f) => console.log('  FAIL ' + f)); process.exit(1); }
  console.log('all ' + n + ' source checks passed');
})().catch((e) => { console.log('the source checks could not run: ' + (e && e.stack || e)); process.exit(1); });
