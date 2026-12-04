# The scoring relay

`ria-scorer.js` is the Cloudflare Worker behind the Website Scorer and the
Resume Parser. This file is the source. Cloudflare runs whatever was last
pasted into the Worker's editor, so after any change here it has to be
deployed again by hand.

## Deploy

It deploys itself. When `ria-scorer.js` changes on `main`,
`.github/workflows/relay.yml` runs the relay's tests and deploys it with
wrangler (`worker/wrangler.jsonc`), with the `BROWSER` and `LIMITS` bindings,
then asks the running relay a question only the new one answers. It needs one
repository secret, `CLOUDFLARE_API_TOKEN`: in Cloudflare, My Profile > API
Tokens > Create Token > the "Edit Cloudflare Workers" template, for this
account. Without the secret the workflow does nothing and says so. The
Worker's own secrets and limits are set in Cloudflare and a deploy leaves
them alone.

By hand, if ever needed: Workers & Pages > `ria-scorer` > Edit code, replace
everything with `ria-scorer.js`, Deploy. A paste does not set the bindings or
the compatibility date (2026-03-24 or later, which the pictures need).

## Turn on the counting (once)

Without this the request rules apply but no one is counted.

1. Cloudflare > Storage & Databases > KV > Create a namespace named
   `ria-scorer-limits`.
2. Workers & Pages > `ria-scorer` > Settings > Bindings > Add > KV namespace.
   Variable name `LIMITS`, namespace `ria-scorer-limits`. Deploy.

## Turn on the pictures (once)

The scorer shows pictures of the site it scored: its home page, the same
page on a phone, and up to three of the pages it read. The relay takes them
with Cloudflare's Browser Run. Without this step the scorer works exactly as
before and shows no pictures.

1. Deploy the current `ria-scorer.js` (above).
2. Workers & Pages > `ria-scorer` > Settings > Bindings > Add > Browser Run
   (it may be listed as Browser Rendering). Variable name `BROWSER`. Deploy.

If the account has no such binding to add, the relay can use Cloudflare's
API instead: set `CF_ACCOUNT_ID` (a plain variable, the account's id) and
`BROWSER_TOKEN` (a secret: an API token with the one permission
"Browser Run - Edit"). The token is never put in this repository or a chat.

A free Workers account gets ten minutes of browser time a day and one
picture every ten seconds (Cloudflare's limits, read 2026-11-27). The scorer
asks for them one at a time and waits between them. A picture taken is kept
for a week in the `LIMITS` namespace, so the same page is not taken twice.

## The owner's door (once)

The owner's CRM scores the sites of a campaign for him. It asks this relay,
which does the whole website score itself with the scorer page's own rubric
and answers with the finished reading. Without this step the door is shut.

1. Make a long random secret (40 characters or more). Do not put it in this
   repository, a pull request or a chat.
2. Workers & Pages > `ria-scorer` > Settings > Variables and Secrets > Add >
   Secret. Name `OWNER_TOKEN`, value the secret. Deploy.
3. Type the same secret into the CRM where it asks for it.

What the CRM sends, from its server (never from a page):

```
POST https://ria-scorer.spatacco-analytics.workers.dev
Content-Type: application/json
X-Owner-Token: <the secret>

{ "owner": { "score": "https://firm.example" } }
```

What comes back (200), about a minute later. Allow two minutes before giving
up, and ask for one site at a time:

```
{ "ok": true, "url": "...", "scored_at": "2026-11-28T21:00:00.000Z", "scope": "website",
  "firm_name": "...", "summary": "...", "pros": ["..."], "cons": ["..."],
  "scores": { "visual_design": 0-10, "content_messaging": 0-10, "navigation_ux": 0-10,
              "credibility_signals": 0-10, "compliance_red_flags": 0-10,
              "team_leadership": 0-15, "contact_availability": 0-15 },
  "notes": { one line per category },
  "flags": [ { "kind": "testimonials", "label": "...", "text": "...", "serious": true } ],
  "total": 0-80, "max": 80, "rating": "Excellent | Strong | Adequate | Needs Work | Red Flags and Violations",
  "held_from": "" or the rating the points alone would have earned,
  "review": [ the checks that could not be seen and are queued for a hand review ],
  "profile": { "location": "", "founded": "", "specialties": [] },
  "logo_url": "", "pages": { "team": "", "contact": "", "disclosures": "", "writing": "" } }
```

Each category is added up from yes-or-no checks by the scorer page's own rules,
copied into the relay with the checks themselves. A note says what was in
place, what was not found and what is queued for a hand review. This door
looks at no pictures, so every Visual Design check is in `review` and the
category takes the rate of the rest.

Anything else is `{ "error": { "type", "message" } }`: 400 the address is not
a public https one; 403 the token is missing or wrong; 422 the reading was
declined for that site (do not ask again); 429 the day's ceiling
(`OWNER_PER_DAY`) is reached; 502 the reading could not be made or read (ask
again later); 503 the reading service is busy (ask again later).

The rubric in the relay is a copy of the page's, written by
`scripts/relay_rubric.py`. Change the rubric on the page, run the script, and
paste the relay in again: until then the CRM scores with the old one.
`tests/worker_test.mjs` fails while the two differ.

## The CRM's resume reader (once)

The owner's CRM reads resumes through this relay, from its server. It sends a
secret in `X-Reader-Token`. Without this step that door is shut, and the CRM's
reads (longer than the public tool's, and scanned PDFs) are refused.

1. Make a long random secret (40 characters or more). Do not put it in this
   repository, a pull request or a chat.
2. Workers & Pages > `ria-scorer` > Settings > Variables and Secrets > Add >
   Secret. Name `READER_TOKEN`, value the secret. Deploy.
3. Give the CRM the same secret (its own setting; the CRM's repository says
   where).

What the CRM sends is what it always sent, plus the header:

```
POST https://ria-scorer.spatacco-analytics.workers.dev
Content-Type: application/json
X-Reader-Token: <the secret>

{ "model": "claude-sonnet-5-5", "max_tokens": up to 16000,
  "messages": [ { "role": "user", "content": ... } ] }
```

`content` is the resume instructions and the resume's words (they must open
"You are a resume parser for Spatacco Analytics."), or a list: one PDF
`document` block and then the words, or the words and then up to 12 photos.
The answer is the reading service's own. Its "are you there" question
(`Reply with the word ready.`, 5 tokens) is answered by the relay and costs
nothing. 403 the token is missing or wrong; 404 the reader named is not
offered; 400 anything that is not a resume read; 429 the day's ceiling
(`READER_PER_DAY`).

## Settings

Workers & Pages > `ria-scorer` > Settings > Variables and Secrets.

| Name | What it does | Default |
|---|---|---|
| `ANTHROPIC_API_KEY` | Secret. The key for the reading service. | required |
| `SCORES_PER_DAY` | Per visitor: website scores, and LinkedIn scores, each. | 8 |
| `LOOKUPS_PER_DAY` | Per visitor: a firm's name looked up for its website (the scorer's "Is this the right one?"). | 8 |
| `RESUMES_PER_DAY` | Per visitor: resume reads. | 4 |
| `PROFILES_PER_DAY` | Per visitor: LinkedIn profiles scored in the scorer's Individual mode (one PDF, up to two pictures, no search). | 8 |
| `READER_TOKEN` | Secret. Opens the CRM's resume reader door. | door shut |
| `READER_PER_DAY` | Resumes read through the CRM's door in a day. | 60 |
| `DAILY_TOTAL` | All visitors together, every kind. Also set in `worker/wrangler.jsonc`, which wins over a value typed into Cloudflare. | 300 |
| `SHOTS_PER_DAY` | Per visitor: pictures taken of scored sites (a kept one is not counted). | 16 |
| `SHOTS_TOTAL` | All visitors together: pictures taken. | 120 |
| `OWNER_TOKEN` | Secret. Opens the owner's door for his CRM. | door shut |
| `OWNER_PER_DAY` | Sites scored through the owner's door in a day. | 250 |
| `TRUSTED_IPS` | Comma-separated addresses that are not held to the per-visitor allowance. | none |

A visitor is a network address. Everyone on one office or conference
network shares an allowance, which is why the defaults are generous.

## What it refuses

A picture is one more request it takes, and only this: `{ "shot": { "url",
"view" } }`, a public `https` page by name (no address by number, no port, no
sign-in, nothing local), at one of two fixed sizes, answered as a JPEG.

A look is one more: `{ "look": { "url", "about" } }`, the home page and,
optionally, the same firm's About or team page. It reads the Visual Design
checks (logo, headline, phone layout, polish, how current it looks, whether the
About page matches) from the pictures the relay has already taken and kept for
those addresses: it takes no picture itself, and a site not yet pictured both
ways answers `not_ready`. The questions are the relay's own (`LOOK_CHECKS`), so
a visitor sends an address and never words. It answers each check (yes, no,
full, partly, unseen) with a few words on what showed it; the points are the
scorer page's. Counted on `LOOKS_PER_DAY` (8 a visitor) and the day's ceiling.

Anything that is not one of the five requests the site's tools make (a
website score, a LinkedIn score, a firm's name looked up for its website, an
answer rewritten in its shape, a resume read): another
reader, other instructions, a system instruction, other tools, more output
than a tool needs, a request from a page on another site. `tests/worker_test.mjs`
checks this against the requests the pages in `site/` send today, so a change
to a tool's instructions that the relay would refuse fails CI.

The instructions are recognised by how they begin. Someone determined can
still start a request the same way and add their own words. The allowances
and the daily ceiling are what bound that, together with a spend limit on
the key itself.
