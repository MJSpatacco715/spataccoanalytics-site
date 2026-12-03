// The movie list's comparison, in a browser: node tests/films_browser.cjs <built site>
// The fixture has the owner's AFI list as films 1, 2, 3, 10 and 50.
const { chromium } = require('playwright'); const http = require('http'), fs = require('fs'), path = require('path');
const root = process.argv[2]; let fails = 0, n = 0;
const check = (name, ok) => { n++; if (!ok) { fails++; console.log('FAIL ' + name); } };
const types = { '.html': 'text/html', '.css': 'text/css', '.js': 'text/javascript', '.png': 'image/png', '.jpg': 'image/jpeg', '.webp': 'image/webp' };
const srv = http.createServer((q, r) => { let p = decodeURIComponent(q.url.split('?')[0]); if (p.endsWith('/')) p += 'index.html'; fs.readFile(path.join(root, p), (e, b) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, { 'Content-Type': types[path.extname(p)] || 'application/octet-stream' }); r.end(b); }); }).listen(0, async () => {
  const base = 'http://127.0.0.1:' + srv.address().port; const browser = await chromium.launch();
  for (const [w, h] of [[1255, 607], [390, 664]]) {
    const at = w + ' wide: '; const ctx = await browser.newContext({ viewport: { width: w, height: h } }); const page = await ctx.newPage();
    const sent = []; page.on('request', (q) => { if (q.method() !== 'GET') sent.push(q.url()); });
    await page.goto(base + '/films/', { waitUntil: 'load' });
    const first = await page.evaluate(() => ({ go: !document.getElementById('fl-go').hidden, ticks: [...document.querySelectorAll('.fl-me')].filter((b) => !b.hidden).length, cmp: [...document.querySelectorAll('.fl-cmp')].filter((c) => !c.hidden).length, pitch: !document.getElementById('fl-pitch').hidden }));
    check(at + 'a first visit shows the button and nothing else of the comparison', first.go && first.ticks === 0 && first.cmp === 0 && !first.pitch);
    await page.click('#fl-go button');
    check(at + 'pressed, every film has a Seen it button and the pitch stands by', await page.evaluate(() => [...document.querySelectorAll('.fl-me')].every((b) => !b.hidden) && !document.getElementById('fl-pitch').hidden && /Your firm could have tools like this/.test(document.getElementById('fl-pitch').textContent)));
    for (const id of [1, 2, 4]) await page.click('#afi-tracker li[data-id="' + id + '"] .fl-me');
    const say = await page.evaluate(() => ({ n: document.querySelector('#afi-tracker .fl-cmp b').textContent, say: document.querySelector('#afi-tracker .fl-say').textContent, kept: JSON.parse(localStorage.getItem('afi-tracker-local-v1')) }));
    check(at + 'three ticked: the count and the sentence are right (' + say.say + ')', say.n === '3 of 100' && say.say === 'You and Mike have both seen 2 films. Mike has seen 3 you have not. You have seen 1 he has not.');
    check(at + 'the list is kept under the tracker\'s own key, in its own form', say.kept[1].watched === true && say.kept[4].watched === true && !say.kept[3]);
    const shown = async (k) => { await page.click('#afi-tracker .fl-tools button[data-show="' + k + '"]'); return page.evaluate(() => [...document.querySelectorAll('#afi-tracker .fl-films li')].filter((li) => !li.hidden).map((li) => +li.getAttribute('data-id')).sort((a, b) => a - b).join(',')); };
    check(at + 'Both seen, Only Mike and Only you show the right films', (await shown('b')) === '1,2' && (await shown('h')) === '3,10,50' && (await shown('y')) === '4');
    await page.click('#afi-tracker .fl-tools button[data-show="a"]');
    check(at + 'the page is no wider than the window, and nothing was sent anywhere', (await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth)) && sent.length === 0);
    // a rating written in the tracker survives a tick here, and the tracker opens on the same list
    await page.evaluate(() => { const d = JSON.parse(localStorage.getItem('afi-tracker-local-v1')); d[2].rating = 5; d[2].review = 'kept'; localStorage.setItem('afi-tracker-local-v1', JSON.stringify(d)); });
    await page.reload({ waitUntil: 'load' });
    check(at + 'a return visit opens on the comparison without a press', await page.evaluate(() => document.querySelector('#afi-tracker .fl-cmp b').textContent === '3 of 100' && document.querySelector('#fl-go button').hidden));
    await page.click('#afi-tracker li[data-id="2"] .fl-me');
    const after = await page.evaluate(() => JSON.parse(localStorage.getItem('afi-tracker-local-v1'))[2]);
    check(at + 'unticking a film keeps what the tracker wrote about it', after.watched === false && after.rating === 5 && after.review === 'kept');
    await page.goto(base + '/tools/afi-tracker/', { waitUntil: 'load' }); await page.waitForTimeout(500);
    check(at + 'the tracker opens on the list ticked here', (await page.evaluate(() => document.getElementById('statWatched').textContent)) === '2');
    await ctx.close();
  }
  await browser.close(); srv.close();
  console.log(fails ? fails + ' of ' + n + ' failed' : 'all ' + n + ' passed'); process.exit(fails ? 1 : 0);
});
