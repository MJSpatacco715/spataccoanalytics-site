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
# the two walkthroughs on the card: the ranked list from its first film, the other from its newest winner back
# (the label on a wide screen, the label on a phone). Drafts, the owner's to reword.
TOUR = {True: ("AFI, from #1", "AFI #1 on"), False: ("Best Picture, newest first", "Oscars, newest")}
PITCH = "This is a small tool, built in-house. Your firm could have tools like this working for it too."
# each tracker: its page, the name of its list, what a film's number means there, and how the list is ordered
TRACKERS = [
    {"id": "afi-tracker", "name": "AFI's 100 Greatest American Films", "short": "AFI 100", "lead": "rank", "key": "afi-tracker-local-v1"},
    # The tracker also lists contenders and box-office films beside the winners (167 in all). This page counted them all
    # as "Best Picture" until the owner, 2026-12-04: "there are also not 167 best pictures. maybe nominees, but surely
    # not best pic. fix". So this page lists and counts the winners only ("only": the tracker's own tag).
    {"id": "oscar-tracker", "name": "Best Picture winners", "short": "Best Picture", "lead": "year", "key": "best-picture-oscar-tracker-v4", "only": "winner"},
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
    for line in m.group(1).split("\n"):
        hit = FILM.search(line)
        if not hit:
            continue
        fid, rank, y1, title, y2 = hit.groups()
        one = lambda k: (lambda x: json.loads('"' + x.group(1) + '"') if x else "")(re.search(k + r':"((?:[^"\\]|\\.)*)"', line))
        many = lambda k: (lambda x: json.loads("[" + x.group(1) + "]") if x else [])(re.search(k + r":\[([^\]]*)\]", line))
        out.append({"id": int(fid), "rank": int(rank) if rank else None, "year": int(y1 or y2), "title": json.loads('"' + title + '"'),
                    "director": one("director"), "stars": many("stars"), "genre": one("genre"), "synopsis": one("synopsis"), "tags": many("tags")})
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
        if t.get("only"):
            films = [x for x in films if t["only"] in x["tags"]]
            watched &= {x["id"] for x in films}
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
.fl-quiz{margin-top:2rem;padding:1.75rem;border:1px solid rgba(var(--cy),.28);background:rgba(var(--cy),.05);max-width:30rem;opacity:0;animation:fadeUp .9s .5s forwards}
.fl-q-tag{font-size:max(0.75rem,var(--tfloor,0px));letter-spacing:0.1875rem;text-transform:uppercase;font-weight:600;color:var(--cyan)}
.fl-q-film{font-family:'Cormorant Garamond',serif;font-weight:400;font-size:1.75rem;line-height:1.1;color:var(--white);margin:0 0 0.375rem}
.fl-q-meta{font-size:0.9375rem;color:var(--text-light);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.fl-q-btns{display:flex;gap:0.75rem;margin-top:1.5rem}
.fl-q-btns button,.fl-q-more{flex:1;font-family:'DM Sans',sans-serif;font-size:max(0.8125rem,var(--tfloor,0px));font-weight:600;letter-spacing:0.09375rem;text-transform:uppercase;min-height:3rem;padding:0.75rem 1rem;cursor:pointer;border:1px solid var(--cyan);background:transparent;color:var(--white);text-decoration:none;text-align:center}
.fl-q-btns button.yes,.fl-q-more{background:linear-gradient(135deg,var(--cyan) 0%,var(--blue) 50%,var(--purple) 100%);border-color:transparent;color:var(--on-accent,var(--navy))}
.fl-q-more{display:block;margin-top:1.125rem}
.fl-q-foot{display:flex;justify-content:space-between;gap:1rem;margin-top:1rem;font-size:max(0.8125rem,var(--tfloor,0px));color:var(--text-light)}
.fl-q-dots{display:flex;gap:0.3125rem;align-items:center}
.fl-q-dots i{width:0.5rem;height:0.5rem;border-radius:50%;background:rgba(var(--cy),.22)}
.fl-q-dots i.hit{background:var(--cyan)}
.fl-q-dots i.miss{background:var(--purple)}
.fl-quiz [hidden]{display:none}
.fl-quiz{position:relative}
.fl-q-modes{display:flex;gap:0.375rem}
.fl-q-modes button{flex:1 1 auto;font-family:'DM Sans',sans-serif;font-size:max(0.8125rem,var(--tfloor,0px));font-weight:600;min-height:2.5rem;padding:0.25rem 0.5rem;cursor:pointer;border:1px solid rgba(var(--cy),.28);background:transparent;color:var(--text-light)}
.fl-q-modes button.on{border-color:var(--cyan);color:var(--white);background:rgba(var(--cy),.1)}
.fl-q-modes .s{display:none}
.fl-q-right{display:flex;align-items:center;gap:0.75rem;white-space:nowrap}
.fl-q-stop{font:inherit;background:none;border:0;padding:0.5rem 0;margin:-0.5rem 0;color:var(--white);text-decoration:underline;cursor:pointer}
.fl-q-bar{position:absolute;left:0;bottom:0;height:0.1875rem;width:0;background:var(--cyan);transition:width .3s}
.fl-q-pitch{margin-top:1rem;font-size:max(0.9375rem,var(--tfloor,0px));line-height:1.5;color:var(--text-light)}
.fl-q-pitch a{color:var(--cyan);font-weight:600;white-space:nowrap}
.fl-quiz.end .fl-q-info{height:auto}
.fl-quiz.end .fl-q-bar{display:none}
/* Each film is shown as a card of what the tracker knows of it: a poster drawn from its own details (no studio's
   artwork is used), who made it, who is in it and what it is about. The poster is paper: the same in both versions. */
.fl-q-body{display:flex;gap:1.5rem;margin-top:1.125rem;align-items:flex-start}
.fl-q-poster{flex:0 0 9rem;height:13.5rem;display:flex;flex-direction:column;justify-content:space-between;padding:0.875rem 0.75rem;background-color:#1B2233;color:#F4EFE6;box-shadow:0 0.375rem 1.25rem rgba(0,0,0,.35);overflow:hidden;position:relative}
.fl-q-poster::after{content:"";position:absolute;inset:0.25rem;border:1px solid rgba(244,239,230,.35);pointer-events:none}
.fl-q-poster .pt{font-family:'Cormorant Garamond',serif;font-weight:600;font-size:1.25rem;line-height:1.02;color:#F4EFE6;overflow-wrap:break-word;hyphens:auto}
.fl-q-poster .pt.long{font-size:1rem}
.fl-q-poster .py{font-size:0.625rem;letter-spacing:0.125rem;font-weight:600;color:#F4EFE6}
/* The words keep to the poster's frame: as tall as it, the title at its head and the credits at its foot, with
   nothing running past either (the owner, 2026-12-03: "text should not overrun the poster frame"). */
.fl-q-info{flex:1;min-width:0;height:13.5rem;display:flex;flex-direction:column;overflow:hidden}
.fl-q-info.long .fl-q-film{font-size:1.5rem}
.fl-q-info.long .fl-q-syn{-webkit-line-clamp:2}
.fl-q-his{display:flex;align-items:center;gap:0.5rem;margin-top:0.5rem;font-size:max(0.8125rem,var(--tfloor,0px));font-weight:600;color:var(--text-light)}
.fl-q-his::before{content:"";flex:none;width:1.125rem;height:1.125rem;border-radius:50%;border:1px solid rgba(var(--cy),.4);display:inline-flex;align-items:center;justify-content:center;font-size:0.75rem;line-height:1}
.fl-q-his.w{color:var(--cyan)}
.fl-q-his.w::before{content:"\\2713";background:#3DD8D8;border-color:#3DD8D8;color:#0B1220;font-weight:700}
.fl-q-who{font-size:max(0.8125rem,var(--tfloor,0px));color:var(--text-light);margin-top:auto;padding-top:0.5rem;line-height:1.5}
.fl-q-who b{color:var(--white);font-weight:500}
.fl-q-syn{font-size:max(0.875rem,var(--tfloor,0px));color:var(--text-light);margin-top:0.625rem;line-height:1.5;display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}
.fl-q-poster.real{background-size:contain;background-repeat:no-repeat;background-position:center;background-color:#0B1220 !important;padding:0}
.fl-q-poster.real span,.fl-q-poster.real::after{display:none}
.fl-quiz.end .fl-q-his,.fl-quiz.end .fl-q-poster,.fl-quiz.end .fl-q-who,.fl-quiz.end .fl-q-syn{display:none}
.fl-look{margin-top:1.75rem;opacity:0;animation:fadeUp .9s .4s forwards}
.fl-look-tag{font-size:max(0.75rem,var(--tfloor,0px));letter-spacing:0.1875rem;text-transform:uppercase;font-weight:600;color:var(--text-light);margin-bottom:0.625rem}
.fl-look-row{display:flex;gap:0.75rem;flex-wrap:wrap}
.fl-look-row a{flex:1 1 0;min-width:0;max-width:15rem;display:block;padding:0.75rem 1rem;border:1px solid rgba(var(--cy),.28);text-decoration:none;color:var(--white)}
.fl-look-row a:hover,.fl-look-row a:focus-visible{border-color:var(--cyan);background:rgba(var(--cy),.06)}
.fl-look-row b{display:block;font-weight:600;font-size:1rem}
.fl-look-row span{display:block;font-size:max(0.8125rem,var(--tfloor,0px));color:var(--text-light);margin-top:0.125rem}
.fl-look-row b::after{content:" \\2193";color:var(--cyan)}
@media(min-width:1000px){
  .page-hero .fl-top{display:grid;grid-template-columns:minmax(0,1fr) 28rem;gap:3.5rem;align-items:center}
  .fl-quiz{margin-top:0;max-width:none}
  .page-hero{padding-top:8.5rem;padding-bottom:3.5rem}
}
@media(max-width:560px){.fl-q-modes .l{display:none}.fl-q-modes .s{display:inline}.fl-q-modes button{min-height:2.25rem;padding:0.25rem 0.375rem;white-space:nowrap}.fl-quiz.tour .fl-q-foot{padding-right:1.75rem}.fl-q-foot{gap:0.5rem}.fl-q-right{gap:0.5rem}.page-hero{padding-top:6.25rem;padding-bottom:2rem}.page-hero .page-hero-sub{display:none}.fl-quiz{margin-top:0.375rem;padding:0.875rem 1rem}.fl-q-film{font-size:1.375rem}.fl-q-body{gap:0.75rem;margin-top:0.5rem}.fl-q-poster{flex-basis:6rem;height:9rem;padding:0.5rem}.fl-q-info{height:9rem}.fl-q-info.long .fl-q-film{font-size:1.25rem}.fl-q-info.long .fl-q-syn{-webkit-line-clamp:1}.fl-q-poster .pt{font-size:0.875rem}.fl-q-poster .pt.long{font-size:0.75rem}.fl-q-who div+div{display:none}.fl-q-ns{display:none}.fl-q-meta{font-size:0.875rem}.fl-q-foot{font-size:max(0.8125rem,var(--tfloor,0px));gap:0.5rem}.fl-q-syn{-webkit-line-clamp:2;margin-top:0.25rem}.fl-q-who{margin-top:0.125rem}.fl-q-his{margin-top:0.25rem}.fl-look{margin-top:0.875rem}.fl-look-tag{display:none}.fl-look-row a{padding:0.375rem 0.75rem;max-width:none}.fl-q-btns{margin-top:0.625rem}.fl-q-foot{margin-top:0.5rem}}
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
/* Compared, a row is the film and two marks, his and the visitor's. It was "Mike: seen" in words and a Seen it
   button on every one of 267 rows, and the owner, 2026-12-03: "optically this is busy and confusing". */
.fl-list.cmp .fl-films li{align-items:center}
.fl-list.cmp .fl-films li.w{border-left:1px solid rgba(var(--nv),.25)}
.fl-list.cmp .fl-s,.fl-list.cmp .fl-me,.fl-key .k{flex:none;display:inline-flex;align-items:center;justify-content:center;border-radius:50%;box-sizing:border-box}
.fl-list.cmp .fl-s,.fl-key .k{width:1.5rem;height:1.5rem;border:1px solid rgba(var(--nv),.22)}
.fl-list.cmp li.w .fl-s,.fl-key .k.m{background:#3DD8D8;border-color:#3DD8D8}
.fl-list.cmp li.w .fl-s::before,.fl-key .k.m::before{content:"\\2713";color:#0B1220;font-size:0.875rem;font-weight:700}
.fl-list.cmp .fl-me{width:2.25rem;height:2.25rem;min-height:0;padding:0;border:2px solid #7B5CFF;background:transparent}
.fl-list.cmp .fl-me[aria-pressed="true"],.fl-key .k.y{background:#7B5CFF;border-color:#7B5CFF}
.fl-list.cmp .fl-me[aria-pressed="true"]::before,.fl-key .k.y::before{content:"\\2713";color:#FFFFFF;font-size:1rem;font-weight:700}
.fl-key{display:flex;flex-wrap:wrap;gap:0.5rem 1.5rem;align-items:center;margin:0 0 1rem;font-size:max(0.875rem,var(--tfloor,0px));color:var(--text)}
.fl-key span{display:inline-flex;align-items:center;gap:0.5rem}
.fl-key .fl-key-how{color:var(--slate)}
.fl-key[hidden]{display:none}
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
      n++; li.classList.toggle('me', m); b.hidden = false; b.setAttribute('aria-pressed', m ? 'true' : 'false'); b.textContent = ''; b.setAttribute('aria-label', (m ? 'You have seen ' : 'Tick if you have seen ') + li.querySelector('.fl-t').textContent);
      if (m && w) both++; else if (w) his++; else if (m) mine++;
    });
    // with two lists on the page each one is named: his count, and his word on every film
    if (!list.classList.contains('cmp')) {
      list.classList.add('cmp');
      list.querySelector('.fl-count').insertBefore(document.createTextNode('Mike: '), list.querySelector('.fl-count').firstChild);
      list.querySelectorAll('.fl-films li .fl-s').forEach(function (x) { var w = x.parentNode.classList.contains('w'); x.textContent = ''; x.setAttribute('role', 'img'); x.setAttribute('aria-label', w ? 'Mike has seen it' : 'Mike has not seen it'); x.title = w ? 'Mike has seen it' : 'Mike has not seen it'; });
      list.querySelector('.fl-key').hidden = false;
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
    var el = function (id) { return document.getElementById(id); };
    var mix = function (a) { for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(Math.random() * (i + 1)), t = a[i]; a[i] = a[j]; a[j] = t; } return a; };
    var DATA = {}; try { DATA = JSON.parse(el('fl-data').textContent); } catch (err) {}
    // every film the card can ask about: all of the first list, and of the others only what the data names (the
    // Best Picture winners). A film on two lists is asked once and ticked on both.
    var cards = {}, twins = {};
    lists.forEach(function (L) {
      var key = L.getAttribute('data-key'), info = DATA[L.id] || {}, all = [];
      [].forEach.call(L.querySelectorAll('.fl-films li'), function (li) {
        var id = li.getAttribute('data-id'), f = info[id]; if (!f) return;
        var c = { li: li, key: key, id: id, f: f, w: li.classList.contains('w'), title: li.querySelector('.fl-t').textContent, also: [], label: f[5] || '' };
        c.k = c.title.toLowerCase() + '|' + f[0]; (twins[c.k] = twins[c.k] || []).push(c); all.push(c);
      });
      cards[L.id] = all;
    });
    Object.keys(twins).forEach(function (k) {
      var t = twins[k]; if (t.length < 2) return;
      var w = t.some(function (c) { return c.w; });
      t.forEach(function (c) {
        c.also = t.filter(function (x) { return x !== c; }); c.w = w; c.first = c === t[0];
        c.label = c.label.indexOf('AFI') === 0 ? c.label + ' · Best Picture' : 'Best Picture · ' + (c.also[0].f[5] || '');
      });
    });
    // ten at random: of every list, what this visitor has not ticked, six he has seen to four he has not
    var random = function () {
      var pools = lists.map(function (L) {
        var mine = read(L.getAttribute('data-key'));
        return mix((cards[L.id] || []).filter(function (c) { return (!c.also.length || c.first) && !seen(mine, c.id); }));
      });
      var d = [], rest = [], per = Math.ceil(10 / Math.max(1, pools.length));
      pools.forEach(function (pool) {
        var s = pool.filter(function (c) { return c.w; }), n = pool.filter(function (c) { return !c.w; });
        var take = s.slice(0, Math.ceil(per * 0.6)).concat(n.slice(0, Math.floor(per * 0.4)));
        d = d.concat(take); rest = rest.concat(pool.filter(function (c) { return take.indexOf(c) < 0; }));
      });
      return mix(d.concat(mix(rest)).slice(0, 10));
    };
    // a walkthrough: a whole list in its own order, the ranked one from #1, the other from the newest back
    var ordered = function (m) {
      var rk = function (c) { return parseInt(c.f[5].replace('AFI #', ''), 10) || 0; };
      return (cards[m] || []).slice().sort(function (x, y) { return x.f[5].indexOf('AFI #') === 0 ? rk(x) - rk(y) : y.f[0] - x.f[0]; });
    };
    var keep = function (k, v) { try { if (v === undefined) return localStorage.getItem(k); localStorage.setItem(k, v); } catch (err) {} return null; };
    var deck = [], at = 0, from = 0, both = 0, you = 0, seq = 0, mode = 'mix', tour = false;
    var dots = el('fl-q-dots'), modes = el('fl-q-modes'), stop = el('fl-q-stop'), bar = el('fl-q-bar'), count = el('fl-q-count');
    var hisOf = function () { return deck.slice(from, at).filter(function (c) { return c.w; }).length; };
    var done = function () {
      var n = at - from, left = tour && at < deck.length;
      seq++; quiz.classList.add('end');
      el('fl-q-film').textContent = n ? 'You have seen ' + you + ' of ' + n + '.' : (deck.length ? 'Nothing ticked yet.' : 'You have ticked every film.');
      el('fl-q-meta').textContent = n ? 'Mike has seen ' + hisOf() + ' of them. You share ' + plural(both) + '.' : '';
      el('fl-q-btns').hidden = true; el('fl-q-more').hidden = false; el('fl-q-pitch').hidden = false; stop.hidden = true;
      if (tour && !left) keep('fl-tour-' + mode, '0');
      el('fl-q-score').textContent = left ? 'Your place is kept: ' + at + ' of ' + deck.length + '.' : 'Your ticks are saved in this browser.';
      count.textContent = '';
    };
    var ask = function () {
      if (at >= deck.length) { done(); return; }
      var c = deck[at], f = c.f, P = el('fl-q-poster'), hue = 0, i;
      for (i = 0; i < c.title.length; i++) hue = (hue * 31 + c.title.charCodeAt(i)) % 360;
      P.style.backgroundColor = 'hsl(' + hue + ',38%,20%)';
      P.style.backgroundImage = 'linear-gradient(160deg,hsl(' + hue + ',42%,26%),hsl(' + ((hue + 40) % 360) + ',48%,11%))';
      P.querySelector('.py').textContent = f[0];
      // the film's own poster where the site holds one, shown once it has loaded: until then, and if it does
      // not load, the drawn one stands
      P.classList.remove('real');
      var n = ++seq;
      if (f[6]) { var im = new Image(), src = f[6]; im.onload = function () { if (n !== seq) return; P.style.backgroundImage = 'url("' + src + '")'; P.classList.add('real'); }; im.src = src; }
      var pt = P.querySelector('.pt'); pt.textContent = c.title; pt.className = 'pt' + (c.title.length > 22 ? ' long' : '');
      el('fl-q-film').textContent = c.title;
      el('fl-q-meta').textContent = [f[0], c.label].filter(Boolean).join(' · ');
      var hs = el('fl-q-his'); hs.textContent = c.w ? 'Mike has seen it' : 'Mike has not seen it yet'; hs.className = 'fl-q-his' + (c.w ? ' w' : '');
      el('fl-q-film').parentNode.classList.toggle('long', c.title.length > 18);
      var who = el('fl-q-who'); who.textContent = '';
      var line = function (lead, v) { if (!v) return; var d = document.createElement('div'), b = document.createElement('b'); d.textContent = lead + ' '; b.textContent = v; d.appendChild(b); who.appendChild(d); };
      line('Directed by', f[1]); if ((f[2] || []).length) { var st = document.createElement('div'); st.textContent = 'With ' + f[2].slice(0, 2).join(', '); who.appendChild(st); }
      el('fl-q-syn').textContent = f[4] || '';
      if (tour) { count.textContent = (at + 1) + ' of ' + deck.length; bar.style.width = (100 * at / deck.length) + '%'; }
    };
    var run = function (m) {
      mode = m; tour = m !== 'mix'; quiz.classList.remove('end'); quiz.classList.toggle('tour', tour);
      [].forEach.call(modes.querySelectorAll('button'), function (b) { var on = b.getAttribute('data-m') === m; b.classList.toggle('on', on); b.setAttribute('aria-pressed', on ? 'true' : 'false'); });
      deck = tour ? ordered(m) : random(); at = 0; you = 0; both = 0;
      if (tour) { var s = parseInt(keep('fl-tour-' + m), 10) || 0; at = s > 0 && s < deck.length ? s : 0; }
      from = at;
      dots.textContent = ''; count.textContent = ''; bar.style.width = '0';
      if (!tour) deck.forEach(function () { dots.appendChild(document.createElement('i')); });
      el('fl-q-btns').hidden = false; el('fl-q-more').hidden = true; el('fl-q-pitch').hidden = true; stop.hidden = !tour;
      el('fl-q-score').textContent = tour ? (from ? 'Picking up again.' : 'One film at a time.') : 'Ten films. No sign-up.';
      ask();
    };
    el('fl-q-btns').addEventListener('click', function (e) {
      var b = e.target.closest('button'); if (!b || at >= deck.length) return;
      var c = deck[at], yes = b.getAttribute('data-a') === '1';
      if (yes) {
        [c].concat(c.also).forEach(function (x) {
          var d = read(x.key);
          if (!d[x.id] || typeof d[x.id] !== 'object') d[x.id] = {};
          d[x.id].watched = true;
          try { localStorage.setItem(x.key, JSON.stringify(d)); } catch (err) {}
        });
        you++; if (c.w) both++;
      }
      if (!tour) dots.children[at].className = yes ? 'hit' : 'miss';
      at++;
      if (tour) keep('fl-tour-' + mode, String(at));
      el('fl-q-score').textContent = 'You ' + you + ' · Mike ' + hisOf() + ' of ' + (at - from);
      if (go && !go.querySelector('button').hidden) start(); else lists.forEach(draw);
      ask();
    });
    modes.addEventListener('click', function (e) { var b = e.target.closest('button'); if (b) run(b.getAttribute('data-m')); });
    stop.addEventListener('click', done);
    quiz.hidden = false; run('mix');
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
            '<p class="fl-key" hidden><span><i class="k m"></i>Mike has seen it</span><span><i class="k y"></i>You have seen it</span><span class="fl-key-how">Tap the circle on a film you have seen.</span></p>'
            f'<ul class="fl-films">{"".join(rows)}</ul></div>')


def poster(site: Path, tracker: str, fid: int) -> str:
    """A film's poster, where the site holds one: its address with the file's version, else nothing (drawn instead)."""
    f = site / "img" / "films" / f"{tracker}-{fid}.webp"
    if not f.is_file():
        return ""
    import hashlib
    return f"/img/films/{f.name}?v={hashlib.sha1(f.read_bytes()).hexdigest()[:8]}"


def build(out: Path, site: Path, films_dir: Path | None = None) -> int:
    films_dir = films_dir or ROOT / "content" / "films"
    lists = load(films_dir, site) if films_dir.is_dir() else []
    if not lists:
        return 0
    import build_insights
    cfg_file = ROOT / "content" / "site.json"
    linkedin = (json.loads(cfg_file.read_text()) if cfg_file.is_file() else {}).get("linkedin_url") or ""
    asof = max(t["exported"] for t in lists)
    # what the first screen's card says of a film: every film of the first list, and of the others the Best Picture
    # winners only. [year, director, stars, genre, synopsis, what it is on the list]
    data = {}
    for i, t in enumerate(lists):
        data[t["id"]] = {str(f["id"]): [f["year"], f["director"], f["stars"][:3], f["genre"], f["synopsis"],
                                        f"AFI #{f['rank']}" if f["rank"] else "Best Picture winner",
                                        poster(site, t["id"], f["id"])]
                         for f in t["films"] if f["rank"] or "winner" in f["tags"]}
    blob = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    body = f"""<section class="page-hero">
  <div class="page-hero-inner fl-top">
    <div>
    <div class="page-hero-tag">Movies</div>
    <h1>Mike's movie list. <em>One film at a time.</em></h1>
    <p class="page-hero-sub">{esc(INTRO)}</p>
    <div class="fl-look"><div class="fl-look-tag">See Mike's lists</div><div class="fl-look-row">{"".join(f'<a href="#{t["id"]}"><b>{esc(t["short"])}</b><span>{len(t["watched"])} of {len(t["films"])} watched</span></a>' for t in lists)}</div></div>
    </div>
    <div class="fl-quiz" id="fl-quiz" hidden>
      <div class="fl-q-modes" id="fl-q-modes" role="group" aria-label="Choose how to go through the films"><button type="button" class="on" data-m="mix" aria-pressed="true">Ten at random</button>{"".join(f'<button type="button" data-m="{t["id"]}" aria-pressed="false"><span class="l">{TOUR[t["lead"] == "rank"][0]}</span><span class="s">{TOUR[t["lead"] == "rank"][1]}</span></button>' for t in lists)}</div>
      <div class="fl-q-body"><div class="fl-q-poster" id="fl-q-poster" aria-hidden="true"><span class="py"></span><span class="pt"></span></div>
      <div class="fl-q-info"><div class="fl-q-film" id="fl-q-film" aria-live="polite"></div>
      <div class="fl-q-meta" id="fl-q-meta"></div>
      <div class="fl-q-his" id="fl-q-his"></div>
      <p class="fl-q-syn" id="fl-q-syn"></p>
      <div class="fl-q-who" id="fl-q-who"></div></div></div>
      <div class="fl-q-btns" id="fl-q-btns"><button type="button" class="yes" data-a="1">Seen it</button><button type="button" data-a="0">Not yet</button></div>
      <a class="fl-q-more" id="fl-q-more" href="#{lists[0]["id"]}" hidden>See both lists</a>
      <p class="fl-q-pitch" id="fl-q-pitch" hidden>{PITCH} <a href="/contact/">Start a conversation &rarr;</a></p>
      <div class="fl-q-foot"><span id="fl-q-score">Ten films. No sign-up.</span><span class="fl-q-right"><span id="fl-q-count"></span><span class="fl-q-dots" id="fl-q-dots" aria-hidden="true"></span><button type="button" class="fl-q-stop" id="fl-q-stop" hidden>Stop here</button></span></div>
      <i class="fl-q-bar" id="fl-q-bar" aria-hidden="true"></i>
    </div>
  </div>
</section>
<section class="section-light">
  <div class="fl-wrap">
    <div class="fl-go" id="fl-go" hidden><button type="button">How many have you seen?</button>
      <p>Put your own list beside Mike&rsquo;s. No sign-up.</p>
      <p class="fl-pitch" id="fl-pitch" hidden>{PITCH} <a href="/tools/">See what we build &rarr;</a></p></div>
    {''.join(section(t) for t in lists)}
    <p class="fl-as">As of {build_insights.long_date(asof)}.{" Posters belong to their studios and are shown to identify each film." if any(f[6] for l in data.values() for f in l.values()) else ""}</p>
  </div>
</section>
<script type="application/json" id="fl-data">{blob}</script>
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
