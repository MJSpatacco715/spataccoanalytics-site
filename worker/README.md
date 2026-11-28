# The scoring relay

`ria-scorer.js` is the Cloudflare Worker behind the Website Scorer and the
Resume Parser. This file is the source. Cloudflare runs whatever was last
pasted into the Worker's editor, so after any change here it has to be
deployed again by hand.

## Deploy

1. Cloudflare > Workers & Pages > `ria-scorer` > Edit code.
2. Replace everything in the editor with the contents of `ria-scorer.js`.
3. Deploy.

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

## Settings

Workers & Pages > `ria-scorer` > Settings > Variables and Secrets.

| Name | What it does | Default |
|---|---|---|
| `ANTHROPIC_API_KEY` | Secret. The key for the reading service. | required |
| `SCORES_PER_DAY` | Per visitor: website scores, and LinkedIn scores, each. | 8 |
| `LOOKUPS_PER_DAY` | Per visitor: a firm's name looked up for its website (the scorer's "Is this the right one?"). | 8 |
| `RESUMES_PER_DAY` | Per visitor: resume reads. | 4 |
| `DAILY_TOTAL` | All visitors together, every kind. | 150 |
| `SHOTS_PER_DAY` | Per visitor: pictures taken of scored sites (a kept one is not counted). | 16 |
| `SHOTS_TOTAL` | All visitors together: pictures taken. | 120 |
| `TRUSTED_IPS` | Comma-separated addresses that are not held to the per-visitor allowance. | none |

A visitor is a network address. Everyone on one office or conference
network shares an allowance, which is why the defaults are generous.

## What it refuses

A picture is one more request it takes, and only this: `{ "shot": { "url",
"view" } }`, a public `https` page by name (no address by number, no port, no
sign-in, nothing local), at one of two fixed sizes, answered as a JPEG.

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
