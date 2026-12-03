#!/usr/bin/env python3
"""Mike's Movie List: the owner's own progress through the two film trackers, as a page anyone can read.

The owner's brief, 2026-12-03: a public, read-only "Mike's Movie List" the About page can link to: for each tracker
"X of N watched" with a bar, the full list with a filter (All / Watched / Still to watch), one line of introduction
and a link to the tracker so a visitor can start a list of their own.

The brief assumed the trackers saved to a database by email. They do not: each saves in the visitor's own browser
and nowhere else, and the old `tracker-api.php` left on the host cannot reach a database. Told so and asked, the
owner chose "File in the site": each tracker has an "Export my list" button, he presses it in the browser that holds
his progress, and the file it gives is kept here as `content/films/<tracker>.json`:

  {"tracker": "afi-tracker", "exported": "YYYY-MM-DD", "watched": [1, 2, 5]}

This builds `/films/` from those files and from each tracker's own list of films, so there is no endpoint, no
address of anyone's and nothing a visitor can change. A tracker with no file is left off the page, and with no file
at all the page is not built. Nothing but which films were watched is kept: ratings, reviews and notes stay in his
browser.

A visitor can put a list of their own beside his (the owner, 2026-12-03: "Can we make it so people could compare
their afi/oscar lists? Add a button on there that says try my list or something like it", and of what it is for: "a
hook on the back end of my founder bio that gets people thinking 'hey why don't i have cool tools like this working
for myself'"). No login: "How many have you seen?" puts a "Seen it" button on every film, and what is ticked is kept
in the visitor's own browser under the tracker's own key, so a list begun here is the list the tracker opens with,
and one begun there is compared here without a press. Nothing is sent anywhere. Saving a list by email, so it
follows a visitor to another device and the owner learns who it is, waits on his word about mail and the privacy
policy.
"""
from __future__ import annotations

import html
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASE = "https://spataccoanalytics.com"
INTRO = "Mike's running tally of the films he and his family have watched."
# beside a visitor's result (the owner: "hey why don't i have cool tools like this working for myself")
PITCH = "This is a small tool, built in-house. Your firm could have tools like this working for it too."
# each tracker: its page, the name of its list, what a film's number means there, and how the list is ordered
TRACKERS = [
    {"id": "afi-tracker", "name": "AFI's 100 Greatest American Films", "short": "AFI 100", "lead": "rank", "key": "afi-tracker-local-v1"},
    {"id": "oscar-tracker", "name": "Best Picture winners and essential films", "short": "Best Picture", "lead": "year", "key": "best-picture-oscar-tracker-v4"},
]
FILM = re.compile(r'\{id:(\d+),(?:rank:(\d+),)?(?:year:(\d+),)?title:"((?:[^"\\]|\\.)*)"(?:,year:(\d+))?')


def esc(v) -> str:
    return html.escape(str(v if v is not None else ""), quote=True)


def fail(msg: str) -> None:
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def films_of(page: Path) -> list[dict]:
    """A tracker's films, read from the list its own page carries, in the page's order."""
    src = page.read_text(encoding="utf-8")
    m = re.search(r"const films = \[(.*?)\n\];", src, re.S)
    if not m:
        fail(f"{page}: its list of films was not found")
    out = []
    for fid, rank, y1, title, y2 in FILM.findall(m.group(1)):
        out.append({"id": int(fid), "rank": int(rank) if rank else None, "year": int(y1 or y2), "title": json.loads('"' + title + '"')})
    if len(out) < 50 or len({f["id"] for f in out}) != len(out):
        fail(f"{page}: its list of films could not be read whole")
    return out


def load(films_dir: Path, site: Path) -> list[dict]:
    lists = []
    for t in TRACKERS:
        f = films_dir / f"{t['id']}.json"
        if not f.is_file():
            continue
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except ValueError as e:
            fail(f"{f}: not valid JSON: {e}")
        if not isinstance(d, dict) or d.get("tracker") != t["id"] or not isinstance(d.get("watched"), list) or set(d) - {"tracker", "exported", "watched"}:
            fail(f"{f}: must be the tracker's own export: tracker, exported and watched, and nothing else")
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(d.get("exported") or "")):
            fail(f"{f}: exported must be a date, YYYY-MM-DD")
        films = films_of(site / "tools" / t["id"] / "index.html")
        if f"const STORAGE_KEY = '{t['key']}';" not in (site / "tools" / t["id"] / "index.html").read_text(encoding="utf-8"):
            fail(f"{t['id']}: its page no longer saves under {t['key']}, so a visitor's list would not be found")
        ids = {x["id"] for x in films}
        watched = {w for w in d["watched"] if isinstance(w, int) and not isinstance(w, bool)}
        if len(watched) != len(d["watched"]) or watched - ids:
            fail(f"{f}: names a film that is not on the tracker's list")
        lists.append({**t, "films": films, "watched": watched, "exported": d["exported"]})
    return lists


STYLE = """<style>
.fl-wrap{max-width:68.75rem;margin:0 auto}
.fl-intro{font-size:1.125rem;line-height:1.6;color:var(--text);margin-bottom:2.5rem;max-width:45rem}
.fl-list+.fl-list{margin-top:3.5rem}
.fl-list h2{font-family:'Cormorant Garamond',serif;font-weight:600;font-size:clamp(1.75rem,3.5vw,2.375rem);line-height:1.2;color:var(--navy);margin-bottom:0.75rem}
.fl-count{font-size:1.125rem;color:var(--text);margin-bottom:0.625rem}
.fl-count b{font-family:'Cormorant Garamond',serif;font-size:2.25rem;font-weight:600;color:var(--navy);margin-right:0.25rem}
.fl-bar{height:0.75rem;border-radius:0.375rem;background:rgba(var(--nv),.14);overflow:hidden;max-width:45rem}
.fl-bar span{display:block;height:100%;border-radius:0.375rem;background:linear-gradient(90deg,#3DD8D8,#7B5CFF)}
.fl-tools{display:flex;flex-wrap:wrap;gap:0.5rem;align-items:center;margin:1.5rem 0 1.25rem}
.fl-tools button{font-family:'DM Sans',sans-serif;font-size:0.875rem;font-weight:600;letter-spacing:1px;padding:0.625rem 1rem;min-height:2.75rem;background:var(--white);color:var(--navy);border:1px solid var(--navy);cursor:pointer}
.fl-tools button[aria-pressed="true"]{background:var(--navy);color:var(--white)}
.fl-tools a{margin-left:auto;color:var(--navy);font-weight:600;text-underline-offset:0.1875rem}
.fl-films{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:1fr;gap:0.375rem 1.5rem}
.fl-films li{display:flex;align-items:baseline;gap:0.625rem;padding:0.5rem 0.75rem;background:var(--white);border:1px solid rgba(var(--nv),.25);font-size:1rem;line-height:1.4;color:var(--text)}
.fl-films li[hidden]{display:none}
.fl-n{flex:none;min-width:2.5rem;font-size:max(0.8125rem,var(--tfloor,0px));color:var(--slate);font-variant-numeric:tabular-nums}
.fl-t{flex:1;min-width:0;color:var(--navy);font-weight:500}
.fl-y{flex:none;font-size:max(0.8125rem,var(--tfloor,0px));color:var(--slate)}
.fl-s{flex:none;font-size:max(0.75rem,var(--tfloor,0px));font-weight:600;letter-spacing:1px;text-transform:uppercase;color:var(--slate)}
.fl-films li.w{border-left:0.1875rem solid #3DD8D8}
.fl-films li.w .fl-s{color:var(--tag,#007482)}
.fl-as{margin-top:2.5rem;font-size:max(0.8125rem,var(--tfloor,0px));color:var(--slate)}
/* The opening invites a go. It was a headline alone on the navy, and it is where the About page's link lands (the
   owner, 2026-12-03: "that main landing page needs to be more inviting and interactive"). At its right a card asks
   about one film at a time; ten answers and the visitor has a score against his list. */
.page-hero .fl-top{max-width:68.75rem}
.fl-quiz{margin-top:2rem;padding:1.5rem;border:1px solid rgba(var(--cy),.28);background:rgba(var(--cy),.05);max-width:30rem;opacity:0;animation:fadeUp .9s .5s forwards}
.fl-q-tag{font-size:max(0.75rem,var(--tfloor,0px));letter-spacing:0.1875rem;text-transform:uppercase;font-weight:600;color:var(--cyan)}
.fl-q-film{font-family:'Cormorant Garamond',serif;font-weight:400;font-size:2rem;line-height:1.15;color:var(--white);margin:0.625rem 0 0.25rem;min-height:2.3em}
.fl-q-meta{font-size:0.9375rem;color:var(--text-light);min-height:1.5em}
.fl-q-btns{display:flex;gap:0.75rem;margin-top:1.125rem}
.fl-q-btns button,.fl-q-more{flex:1;font-family:'DM Sans',sans-serif;font-size:max(0.8125rem,var(--tfloor,0px));font-weight:600;letter-spacing:0.09375rem;text-transform:uppercase;min-height:3rem;padding:0.75rem 1rem;cursor:pointer;border:1px solid var(--cyan);background:transparent;color:var(--white);text-decoration:none;text-align:center}
.fl-q-btns button.yes,.fl-q-more{background:linear-gradient(135deg,var(--cyan) 0%,var(--blue) 50%,var(--purple) 100%);border-color:transparent;color:var(--on-accent,var(--navy))}
.fl-q-more{display:block;margin-top:1.125rem}
.fl-q-foot{display:flex;justify-content:space-between;gap:1rem;margin-top:1rem;font-size:max(0.8125rem,var(--tfloor,0px));color:var(--text-light)}
.fl-q-dots{display:flex;gap:0.3125rem;align-items:center}
.fl-q-dots i{width:0.5rem;height:0.5rem;border-radius:50%;background:rgba(var(--cy),.22)}
.fl-q-dots i.hit{background:var(--cyan)}
.fl-q-dots i.miss{background:var(--purple)}
.fl-quiz [hidden]{display:none}
.fl-look{margin-top:28px;opacity:0;animation:fadeUp .9s .4s forwards}
.fl-look-tag{font-size:max(12px,var(--tfloor,0px));letter-spacing:3px;text-transform:uppercase;font-weight:600;color:var(--text-light);margin-bottom:10px}
.fl-look-row{display:flex;gap:12px;flex-wrap:wrap}
.fl-look-row a{flex:1 1 0;min-width:0;max-width:240px;display:block;padding:12px 16px;border:1px solid rgba(var(--cy),.28);text-decoration:none;color:var(--white)}
.fl-look-row a:hover,.fl-look-row a:focus-visible{border-color:var(--cyan);background:rgba(var(--cy),.06)}
.fl-look-row b{display:block;font-weight:600;font-size:16px}
.fl-look-row span{display:block;font-size:max(13px,var(--tfloor,0px));color:var(--text-light);margin-top:2px}
.fl-look-row b::after{content:" \\2193";color:var(--cyan)}
@media(min-width:1000px){
  .page-hero .fl-top{display:grid;grid-template-columns:minmax(0,1fr) 27rem;gap:4rem;align-items:center}
  .fl-quiz{margin-top:0;max-width:none}
  .page-hero{padding-top:8.5rem;padding-bottom:3.5rem}
}
@media(max-width:560px){.page-hero{padding-top:6.75rem;padding-bottom:2rem}.page-hero .page-hero-sub{display:none}.fl-quiz{margin-top:1rem;padding:1rem}.fl-q-film{font-size:1.5rem;min-height:0}.fl-look{margin-top:0.875rem}.fl-look-tag{display:none}.fl-look-row a{padding:0.5rem 0.75rem;max-width:none}.fl-q-btns{margin-top:0.75rem}.fl-q-foot{margin-top:0.75rem}}
/* a visitor's own list beside his: nothing of it shows until "How many have you seen?" is pressed, or a list is found */
.fl-go{margin:0 0 2.5rem;padding:1.5rem;background:var(--white);border:1px solid rgba(var(--nv),.25);max-width:45rem}
.fl-go button{font-family:'DM Sans',sans-serif;font-size:0.9375rem;font-weight:600;letter-spacing:1px;padding:0.875rem 1.5rem;min-height:2.75rem;background:var(--navy);color:var(--white);border:1px solid var(--navy);cursor:pointer}
.fl-go p{margin-top:0.75rem;font-size:1rem;line-height:1.6;color:var(--text)}
.fl-go button[hidden]+p{margin-top:0}
.fl-go a{color:var(--navy);font-weight:600;text-underline-offset:0.1875rem}
.fl-cmp{margin:1.25rem 0 0;max-width:45rem}
.fl-cmp .fl-bar span{background:#7B5CFF}
.fl-cmp p{margin-top:0.75rem;font-size:1rem;line-height:1.6;color:var(--text)}
.fl-me{flex:none;font-family:'DM Sans',sans-serif;font-size:max(0.8125rem,var(--tfloor,0px));font-weight:600;padding:0.375rem 0.75rem;min-height:2.25rem;background:var(--white);color:var(--navy);border:1px solid var(--navy);cursor:pointer}
.fl-me[aria-pressed="true"]{background:var(--navy);color:var(--white)}
.fl-go[hidden],.fl-cmp[hidden],.fl-me[hidden],.fl-tools button[hidden],.fl-pitch[hidden]{display:none}
@media (min-width:760px){.fl-films{grid-template-columns:1fr 1fr}}
@media (max-width:560px){.fl-tools a{margin-left:0;flex-basis:100%}.fl-list.cmp .fl-y{display:none}.fl-list.cmp .fl-films li{padding-right:0.5rem;gap:0.5rem}.fl-list.cmp .fl-n{min-width:2rem}}
</style>
"""

SCRIPT = """<script>
(function () {
  var lists = [].slice.call(document.querySelectorAll('.fl-list'));
  var go = document.getElementById('fl-go'), pitch = document.getElementById('fl-pitch');
  var ON = 'sa-films-compare';
  function read(key) { try { var d = JSON.parse(localStorage.getItem(key) || '{}'); return d && typeof d === 'object' ? d : {}; } catch (e) { return {}; } }
  function seen(d, id) { return !!(d[id] && d[id].watched); }
  function show(list, what) {
    list.querySelectorAll('.fl-tools button').forEach(function (x) { x.setAttribute('aria-pressed', x.getAttribute('data-show') === what ? 'true' : 'false'); });
    list.querySelectorAll('.fl-films li').forEach(function (li) {
      var w = li.classList.contains('w'), m = li.classList.contains('me');
      li.hidden = !(what === 'a' || (what === 'w' && w) || (what === 'u' && !w) || (what === 'b' && w && m) || (what === 'h' && w && !m) || (what === 'y' && m && !w));
    });
  }
  function plural(n) { return n === 1 ? '1 film' : n + ' films'; }
  // one list: the visitor's ticks, the count, the bar and the sentence
  function draw(list) {
    var d = read(list.getAttribute('data-key')), both = 0, his = 0, mine = 0, n = 0;
    list.querySelectorAll('.fl-films li').forEach(function (li) {
      var m = seen(d, li.getAttribute('data-id')), w = li.classList.contains('w'), b = li.querySelector('.fl-me');
      n++; li.classList.toggle('me', m); b.hidden = false; b.setAttribute('aria-pressed', m ? 'true' : 'false');
      if (m && w) both++; else if (w) his++; else if (m) mine++;
    });
    // with two lists on the page each one is named: his count, and his word on every film
    if (!list.classList.contains('cmp')) {
      list.classList.add('cmp');
      list.querySelector('.fl-count').insertBefore(document.createTextNode('Mike: '), list.querySelector('.fl-count').firstChild);
      list.querySelectorAll('.fl-films li .fl-s').forEach(function (x) { x.textContent = x.parentNode.classList.contains('w') ? 'Mike: seen' : 'Mike: not yet'; });
      list.querySelector('.fl-tools a').textContent = 'Rate and review in the tracker \u2192';
    }
    var c = list.querySelector('.fl-cmp'), you = both + mine;
    c.hidden = false;
    c.querySelector('b').textContent = you + ' of ' + n;
    c.querySelector('.fl-bar').setAttribute('aria-valuenow', you);
    c.querySelector('.fl-bar').setAttribute('aria-label', 'You: ' + you + ' of ' + n + ' watched');
    c.querySelector('.fl-bar span').style.width = (you / n * 100).toFixed(1) + '%';
    c.querySelector('.fl-say').textContent = you ? 'You and Mike have both seen ' + plural(both) + '. Mike has seen ' + his + ' you have not. You have seen ' + mine + ' he has not.' : 'Press Seen it on a film below to begin.';
    list.querySelectorAll('.fl-tools button[data-cmp]').forEach(function (x) { x.hidden = false; });
    var now = list.querySelector('.fl-tools button[aria-pressed="true"]');
    show(list, now ? now.getAttribute('data-show') : 'a');
  }
  function start() { try { localStorage.setItem(ON, '1'); } catch (e) {} go.querySelector('button').hidden = true; go.querySelector('p').textContent = 'Press Seen it on each film you have watched. No sign-up. Your list stays in this browser, and opens in the tracker too.'; pitch.hidden = false; lists.forEach(draw); }
  lists.forEach(function (list) {
    list.querySelectorAll('.fl-tools button').forEach(function (b) { b.addEventListener('click', function () { show(list, b.getAttribute('data-show')); }); });
    list.querySelectorAll('.fl-me').forEach(function (b) {
      b.addEventListener('click', function () {
        // the tracker's own record of a film, with only "watched" changed: a rating or a note written there is kept
        var key = list.getAttribute('data-key'), d = read(key), id = b.parentNode.getAttribute('data-id');
        if (!d[id] || typeof d[id] !== 'object') d[id] = {};
        d[id].watched = !d[id].watched;
        try { localStorage.setItem(key, JSON.stringify(d)); } catch (e) {}
        draw(list);
      });
    });
  });
  // The opening's card: ten films from the first list, one at a time. "Seen it" ticks the film in the visitor's own
  // list, exactly as the button on its row does; "Not yet" writes nothing. Six are films he has seen and four are
  // not, in a new order each visit, so the score at the end says something.
  var quiz = document.getElementById('fl-quiz');
  if (quiz && lists.length) {
    var L = lists[0], key = L.getAttribute('data-key'), rows = [].slice.call(L.querySelectorAll('.fl-films li'));
    var el = function (id) { return document.getElementById(id); };
    var mix = function (a) { for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = a[i]; a[i] = a[j]; a[j] = t; } return a; };
    var mine = read(key);
    var open = rows.filter(function (li) { return !seen(mine, li.getAttribute('data-id')); });
    var his = mix(open.filter(function (li) { return li.classList.contains('w'); })).slice(0, 6);
    var not = mix(open.filter(function (li) { return !li.classList.contains('w'); })).slice(0, 10 - his.length);
    var deck = mix(his.concat(not)), at = 0, both = 0, you = 0, dots = el('fl-q-dots');
    deck.forEach(function () { dots.appendChild(document.createElement('i')); });
    var done = function () {
      el('fl-q-tag').textContent = 'Your score';
      el('fl-q-film').textContent = deck.length ? 'You have seen ' + you + ' of ' + deck.length + '.' : 'You have ticked every film.';
      el('fl-q-meta').textContent = deck.length ? 'Mike has seen ' + his.length + ' of them. You share ' + plural(both) + '.' : '';
      el('fl-q-btns').hidden = true; el('fl-q-more').hidden = false;
      el('fl-q-score').textContent = 'Your ticks are saved in this browser.';
    };
    var ask = function () {
      if (at >= deck.length) { done(); return; }
      var li = deck[at];
      el('fl-q-film').textContent = li.querySelector('.fl-t').textContent;
      el('fl-q-meta').textContent = (li.querySelector('.fl-y') || li.querySelector('.fl-n')).textContent + (at ? '' : '. Have you seen it?');
    };
    el('fl-q-btns').addEventListener('click', function (e) {
      var b = e.target.closest('button'); if (!b || at >= deck.length) return;
      var li = deck[at], yes = b.getAttribute('data-a') === '1', w = li.classList.contains('w');
      if (yes) {
        var d = read(key), id = li.getAttribute('data-id');
        if (!d[id] || typeof d[id] !== 'object') d[id] = {};
        d[id].watched = true;
        try { localStorage.setItem(key, JSON.stringify(d)); } catch (err) {}
        you++; if (w) both++;
      }
      dots.children[at].className = yes ? 'hit' : 'miss';
      at++;
      el('fl-q-score').textContent = 'You ' + you + ' \u00b7 Mike ' + deck.slice(0, at).filter(function (x) { return x.classList.contains('w'); }).length + ' of ' + at;
      if (go && !go.querySelector('button').hidden) start(); else lists.forEach(draw);
      ask();
    });
    quiz.hidden = false; ask();
  }
  if (go) {
    go.hidden = false;
    go.querySelector('button').addEventListener('click', start);
    var any = false; try { any = localStorage.getItem(ON) === '1'; } catch (e) {}
    lists.forEach(function (list) { var d = read(list.getAttribute('data-key')); for (var k in d) if (seen(d, k)) any = true; });
    if (any) start();
  }
})();
</script>"""


def section(t: dict) -> str:
    n, w = len(t["films"]), len(t["watched"])
    rows = []
    for f in t["films"]:
        seen = f["id"] in t["watched"]
        lead = f"#{f['rank']}" if t["lead"] == "rank" else str(f["year"])
        year = f'<span class="fl-y">{f["year"]}</span>' if t["lead"] == "rank" else ""
        rows.append(f'<li{" class=\"w\"" if seen else ""} data-id="{f["id"]}"><span class="fl-n">{lead}</span><span class="fl-t">{esc(f["title"])}</span>{year}'
                    f'<span class="fl-s">{"Watched" if seen else "To watch"}</span><button type="button" class="fl-me" aria-pressed="false" hidden>Seen it</button></li>')
    return (f'<div class="fl-list" id="{t["id"]}" data-key="{t["key"]}"><div class="section-tag">{esc(t["short"])}</div><h2>{esc(t["name"])}</h2>'
            f'<p class="fl-count"><b>{w} of {n}</b> watched</p>'
            f'<div class="fl-bar" role="progressbar" aria-valuemin="0" aria-valuemax="{n}" aria-valuenow="{w}" aria-label="{w} of {n} watched"><span style="width:{w / n * 100:.1f}%"></span></div>'
            f'<div class="fl-cmp" hidden><p class="fl-count">You: <b>0 of {n}</b> watched</p>'
            f'<div class="fl-bar" role="progressbar" aria-valuemin="0" aria-valuemax="{n}" aria-valuenow="0" aria-label="You: 0 of {n} watched"><span style="width:0%"></span></div>'
            '<p class="fl-say" aria-live="polite"></p></div>'
            '<div class="fl-tools" role="group" aria-label="Show"><button type="button" data-show="a" aria-pressed="true">All</button>'
            '<button type="button" data-show="w" aria-pressed="false">Watched</button><button type="button" data-show="u" aria-pressed="false">Still to watch</button>'
            '<button type="button" data-show="b" data-cmp aria-pressed="false" hidden>Both seen</button><button type="button" data-show="h" data-cmp aria-pressed="false" hidden>Only Mike</button>'
            '<button type="button" data-show="y" data-cmp aria-pressed="false" hidden>Only you</button>'
            f'<a href="/tools/{t["id"]}/">Start your own list &rarr;</a></div>'
            f'<ul class="fl-films">{"".join(rows)}</ul></div>')


def build(out: Path, site: Path, films_dir: Path | None = None) -> int:
    films_dir = films_dir or ROOT / "content" / "films"
    lists = load(films_dir, site) if films_dir.is_dir() else []
    if not lists:
        return 0
    import build_insights
    cfg_file = ROOT / "content" / "site.json"
    linkedin = (json.loads(cfg_file.read_text()) if cfg_file.is_file() else {}).get("linkedin_url") or ""
    asof = max(t["exported"] for t in lists)
    body = f"""<section class="page-hero">
  <div class="page-hero-inner fl-top">
    <div>
    <div class="page-hero-tag">Just for fun</div>
    <h1>Mike's movie list. <em>One film at a time.</em></h1>
    <p class="page-hero-sub">{esc(INTRO)}</p>
    <div class="fl-look"><div class="fl-look-tag">See Mike's lists</div><div class="fl-look-row">{"".join(f'<a href="#{t["id"]}"><b>{esc(t["short"])}</b><span>{len(t["watched"])} of {len(t["films"])} watched</span></a>' for t in lists)}</div></div>
    </div>
    <div class="fl-quiz" id="fl-quiz" hidden>
      <div class="fl-q-tag" id="fl-q-tag">Or try ten at random</div>
      <div class="fl-q-film" id="fl-q-film"></div>
      <div class="fl-q-meta" id="fl-q-meta" aria-live="polite"></div>
      <div class="fl-q-btns" id="fl-q-btns"><button type="button" class="yes" data-a="1">Seen it</button><button type="button" data-a="0">Not yet</button></div>
      <a class="fl-q-more" id="fl-q-more" href="#{lists[0]["id"]}" hidden>See the whole list</a>
      <div class="fl-q-foot"><span id="fl-q-score">Ten films. No sign-up.</span><span class="fl-q-dots" id="fl-q-dots" aria-hidden="true"></span></div>
    </div>
  </div>
</section>
<section class="section-light">
  <div class="fl-wrap">
    <div class="fl-go" id="fl-go" hidden><button type="button">How many have you seen?</button>
      <p>Put your own list beside Mike&rsquo;s. No sign-up.</p>
      <p class="fl-pitch" id="fl-pitch" hidden>{PITCH} <a href="/tools/">See what we build &rarr;</a></p></div>
    {''.join(section(t) for t in lists)}
    <p class="fl-as">As of {build_insights.long_date(asof)}.</p>
  </div>
</section>
{SCRIPT}"""
    d = out / "films"
    d.mkdir(parents=True, exist_ok=True)
    total = " and ".join(f"{len(t['watched'])} of {len(t['films'])} on the {t['short']} list" for t in lists)
    desc = f"{INTRO} So far: {total}."
    if not 80 <= len(desc) <= 160:
        desc = (INTRO + " Two lists, checked off one film at a time: the AFI 100 and the Best Picture winners.")[:160]
    (d / "index.html").write_text(build_insights.shell("Mike's Movie List: AFI 100 and Best Picture Progress", desc, "/films/", body, linkedin, STYLE), encoding="utf-8")
    sm = out / "sitemap.xml"
    if sm.is_file():
        s = sm.read_text(encoding="utf-8")
        loc = f"<loc>{BASE}/films/</loc>"
        if loc not in s:
            sm.write_text(s.replace("</urlset>", f"  <url>{loc}</url>\n</urlset>"), encoding="utf-8")
    return len(lists)
