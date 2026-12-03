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
    check(at + 'compared, a row is two marks and no words: his, and a circle to tick, each named for a screen reader, under a key', await page.evaluate(() => { const li = document.querySelector('#afi-tracker li[data-id="1"]'), s = li.querySelector('.fl-s'), b = li.querySelector('.fl-me'); return s.textContent === '' && s.getAttribute('aria-label') === 'Mike has seen it' && b.textContent === '' && /Citizen Kane/.test(b.getAttribute('aria-label')) && b.getBoundingClientRect().width >= 36 && !document.querySelector('#afi-tracker .fl-key').hidden; }));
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
    // the first screen's quiz: ten films, one at a time, ticking the visitor's own list
    const c2 = await browser.newContext({ viewport: { width: w, height: h } }); const q = await c2.newPage();
    const sent2 = []; q.on('request', (r) => { if (r.method() !== 'GET') sent2.push(r.url()); });
    await q.goto(base + '/films/', { waitUntil: 'load' }); await q.waitForTimeout(1600);
    const open = await q.evaluate(() => { const c = document.getElementById('fl-quiz'), r = c.getBoundingClientRect(); return { shown: !c.hidden, film: document.getElementById('fl-q-film').textContent, bottom: r.bottom, dots: document.querySelectorAll('#fl-q-dots i').length, wide: document.documentElement.scrollWidth <= innerWidth }; });
    check(at + 'the quiz is on the first screen, whole, naming a film (' + Math.round(open.bottom) + ' of ' + h + ')', open.shown && open.film.length > 1 && open.bottom <= h && open.wide);
    check(at + 'it asks about the owner\'s films and some he has not seen, ten at most', open.dots >= 6 && open.dots <= 10);
    const card = await q.evaluate(() => { const p = document.getElementById('fl-q-poster'), d = JSON.parse(document.getElementById('fl-data').textContent); return { poster: p.getBoundingClientRect().height > 80 && p.querySelector('.pt').textContent === document.getElementById('fl-q-film').textContent, img: document.querySelectorAll('#fl-quiz img').length, held: Object.values(d).every((l) => Object.values(l).every((f) => f[6] === '' || /^\/img\/films\/[a-z-]+\d+\.webp\?v=[0-9a-f]{8}$/.test(f[6]))), who: document.getElementById('fl-q-who').textContent, his: document.getElementById('fl-q-his').textContent, syn: document.getElementById('fl-q-syn').textContent.length, both: Object.keys(d).length === 2, winners: Object.values(d['oscar-tracker']).every((f) => f[5] === 'Best Picture winner') && Object.keys(d['oscar-tracker']).length < 167 }; });
    check(at + 'the card says what the film is: a poster (the film\'s own where the site holds one, drawn otherwise), its director and what it is about', card.poster && card.img === 0 && card.held && /^Directed by /.test(card.who) && card.syn > 20);
    check(at + 'and whether the owner has seen it (' + card.his + ')', /^Mike has (seen it|not seen it yet)$/.test(card.his));
    check(at + 'it draws on both lists, and of the Best Picture list only the winners', card.both && card.winners);
    // the compared rows are two marks, not words: his and the visitor's
    const frame = async () => q.evaluate(() => { const I = document.querySelector('.fl-q-info'), P = document.getElementById('fl-q-poster'), ir = I.getBoundingClientRect(), pr = P.getBoundingClientRect(), m = document.getElementById('fl-q-meta'); return Math.abs(ir.top - pr.top) < 1 && Math.abs(ir.bottom - pr.bottom) < 1 && [...I.children].every((e) => !e.getBoundingClientRect().height || e.getBoundingClientRect().bottom <= ir.bottom + 0.5) && m.scrollWidth <= m.clientWidth + 1 && document.getElementById('fl-quiz').getBoundingClientRect().bottom <= innerHeight; });
    let framed = await frame();
    let yes = 0; for (let i = 0; i < open.dots; i++) { const y = i % 3 !== 2; if (y) yes++; if (i) framed = framed && await frame(); await q.click('#fl-q-btns button[data-a="' + (y ? 1 : 0) + '"]'); }
    check(at + 'on every card the words keep to the poster\'s frame: as tall as it, nothing past its foot, and the card on the first screen', framed);
    const end = await q.evaluate(() => ({ head: document.getElementById('fl-q-film').textContent, meta: document.getElementById('fl-q-meta').textContent, more: !document.getElementById('fl-q-more').hidden, btns: document.getElementById('fl-q-btns').hidden, kept: ['afi-tracker-local-v1', 'best-picture-oscar-tracker-v4'].reduce((n, k) => n + Object.values(JSON.parse(localStorage.getItem(k) || '{}')).filter((x) => x.watched).length, 0), lists: [...document.querySelectorAll('.fl-list')].every((l) => l.classList.contains('cmp')), cmp: !document.querySelector('#afi-tracker .fl-cmp').hidden, n: document.querySelector('#afi-tracker .fl-cmp b').textContent, bottom: document.getElementById('fl-quiz').getBoundingClientRect().bottom }));
    check(at + 'answered, it gives the score and the way to the whole list (' + end.head + ' ' + end.meta + ')', end.head === 'You have seen ' + yes + ' of ' + open.dots + '.' && /^Mike has seen \d+ of them\. You share \d+ films?\.$/.test(end.meta) && end.more && end.btns && end.bottom <= h);
    check(at + 'each Seen it is a tick on the visitor\'s own list, the lists below compare, and nothing was sent', end.kept >= yes && end.cmp && end.lists && sent2.length === 0);
    // the walkthroughs: a list in its own order, a place kept, a way out, and the pitch at the end
    const pick = async (id) => { await q.click('#fl-q-modes button[data-m="' + id + '"]'); return q.evaluate(() => ({ film: document.getElementById('fl-q-film').textContent, meta: document.getElementById('fl-q-meta').textContent, count: document.getElementById('fl-q-count').textContent, stop: !document.getElementById('fl-q-stop').hidden, bottom: document.getElementById('fl-quiz').getBoundingClientRect().bottom, modes: (() => { const m = document.getElementById('fl-q-modes'); return m.scrollWidth <= m.clientWidth && [...m.children].every((b) => b.getBoundingClientRect().height <= m.children[0].getBoundingClientRect().height + 1); })(), on: document.querySelector('#fl-q-modes button.on').getAttribute('data-m') })); };
    const afi = await pick('afi-tracker');
    check(at + 'the AFI walkthrough starts on its first film, counted, with a way to stop, on the first screen (' + afi.film + ', ' + afi.count + ')', / · AFI #1( |$)/.test(afi.meta) && afi.count === '1 of 100' && afi.stop && afi.on === 'afi-tracker' && afi.modes && afi.bottom <= h);
    for (let i = 0; i < 3; i++) await q.click('#fl-q-btns button[data-a="1"]');
    await q.click('#fl-q-stop');
    const halt = await q.evaluate(() => ({ head: document.getElementById('fl-q-film').textContent, note: document.getElementById('fl-q-score').textContent, }));
    const pitch = await q.evaluate(() => { const p = document.getElementById('fl-q-pitch'); return { shown: !p.hidden && p.getBoundingClientRect().height > 10, link: p.querySelector('a').getAttribute('href'), bottom: document.getElementById('fl-quiz').getBoundingClientRect().bottom, form: !!document.querySelector('#fl-quiz input, #fl-quiz form') }; });
    check(at + 'stopped, it gives the score, keeps the place and says a firm could have tools like it, with no form (' + halt.note + ')', halt.head === 'You have seen 3 of 3.' && halt.note === 'Your place is kept: 3 of 100.' && pitch.shown && pitch.link === '/contact/' && !pitch.form && pitch.bottom <= h);
    await q.reload({ waitUntil: 'networkidle' });
    const back = await pick('afi-tracker');
    check(at + 'chosen again, on a later visit too, it picks up where it stopped (' + back.count + ')', back.count === '4 of 100' && / · AFI #4( |$)/.test(back.meta));
    const osc = await pick('oscar-tracker');
    const newest = await q.evaluate(() => Math.max(...Object.values(JSON.parse(document.getElementById('fl-data').textContent)['oscar-tracker']).map((f) => +f[0])));
    check(at + 'the Best Picture walkthrough starts on the newest winner (' + osc.film + ', ' + osc.meta + ')', osc.meta.indexOf(newest + ' · Best Picture') === 0 && /^1 of \d+$/.test(osc.count) && osc.stop && osc.bottom <= h);
    const rnd = await pick('mix');
    check(at + 'ten at random is still a choice, with no count and nothing to stop', rnd.count === '' && !rnd.stop && rnd.on === 'mix');
    check(at + 'the walkthroughs sent nothing', sent2.length === 0);
    await c2.close();
  }
  await browser.close(); srv.close();
  console.log(fails ? fails + ' of ' + n + ' failed' : 'all ' + n + ' passed'); process.exit(fails ? 1 : 0);
});
