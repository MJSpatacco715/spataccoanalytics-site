# spataccoanalytics-site

This repository is the single source for spataccoanalytics.com. Read
"Where everything lives" in `README.md` before changing anything: it maps
every piece (site, scorer, `/score/`, lead endpoint, menu, relay) to where it
lives and says which pieces are not in this repo yet.

## Working rules

- The whole project has one working checklist, and it is a saved web page, not
  a file here: https://claude.ai/artifact/DzgjYrorkVyKAD4j5YJ4X8 (private to the
  owner). It manages the project and its components as one unit. Each item is a
  row in its `items` collection (`area`: site, scorer, card, search, crm or
  content; `title`; `owner`: mike, site or crm; `status`: todo, doing, waiting or
  done; `detail`; the owner's `note`; `shots`, the owner's screenshots). At the
  start of work read the items with a note or a screenshot (ArtifactData `list`):
  a note is an instruction from the owner. When something lands, set its item
  done or add one. Never overwrite `note` or `shots`. The same form (a saved page
  with a note field and screenshots on every component) is the standard for
  tracking any multi-part project.
- One branch and one open pull request at a time. Before starting, list open
  pull requests and build on or supersede what is there; do not open a
  parallel one for the same pages.
- Merging to `main` publishes (`.github/workflows/publish.yml`). Nothing is
  live until then, so say "merged" and "live" separately.
- The scheduled publish runs once a day, and no oftener. The NFL tools are a
  showcase: their live figures come through the relay, and one rebuild a day
  keeps the rest current to the day, which is all they need. Each tool page
  that runs live says so ("refreshed here once a day"). Do not add scheduled
  runs unasked.
  CI runs once per change, on its pull request: not on a branch push as well,
  and not again on `main` after the merge, where the publish builds the site
  again. It can be started by hand for any branch (`workflow_dispatch`). So a
  change is checked by opening its pull request. `tests/pages_test.sh` holds
  both.
- Site copy and pages are edited in `site/` only. Never on the host.
- The home page is short on purpose: five screens (buyers and your data,
  prospects and your website, the three pillars, how we work, contact), each
  sending a visitor on to a page of its own. Long copy goes on `/approach/`,
  `/about/` or `/services/`, not back onto the home page.
  `tests/pages_test.sh` holds the shape, a word limit, that each pillar links
  to a real service, and that every menu reaches every page.
  It is short in height too: from 1080px wide the first screen, the website
  screen, How We Work and the closing band are laid out side by side (copy on
  the left; figures, steps or the button on the right), and no section is padded
  more than it needs. On a phone everything is one vertical stack, section by
  section: nothing sits side by side there. A change that adds a section or a
  tall block has to take as much height out somewhere else.
  It is navy from top to bottom. A pillar is the site's panel (a faint lift off
  the navy inside a hairline), and the Insights teaser, when a `practice` post
  puts one on the page, sits on the navy too (`.in-home` in
  `site/css/insights.css`). Do not put a light section on the home page.
  `tests/hero_browser.cjs` looks for one.
- The site has a light version and a dark one, because the two suit different
  environments, and the site says that every site the firm builds comes in both.
  It opens dark, and every rule in this file about navy (navy from top to
  bottom, no light section, nothing is a light panel) is about that dark
  version, which did not change when the light one was added: before and after
  the colours moved to variables the pages were photographed and compared pixel
  for pixel. The switch is one small box fixed in the bottom right corner of the
  window, faint until the pointer or the keyboard reaches it. Do not put it in
  the menu: there it is too prominent and competes with the value proposition.
  It is drawn by `site/js/theme.js`: the sun is a quarter disc set into the top
  right corner of the box, cut off by its edges, sunglasses on, filling most of
  the box, its rays (long and short by turns) fanning down and to the left. Dark
  shows it faint with a small moon lit at the bottom left; light shows it lit
  with no moon. A press turns the page and the choice is kept (`localStorage`
  `sa_theme`); each page's first line after `<body>` sets it before anything is
  drawn, so nothing flashes. A first-time visitor sees dark.
  How it works: the pages were drawn in a handful of colours (the navy, white
  ink, four greys, cyan, blue, purple, and washes of them). Each is a variable,
  and `scripts/theme_css.py` holds both palettes, writes them into
  `site/css/shared.css` and the home page (which carries its own styles), and
  rewrites a listed colour written out as its variable; with `--check` it fails
  on one. On a page whose `<html>` carries `data-theme="light"` the ground is
  near white, the ink is the navy and the cyan is a teal dark enough to read.
  Note the names keep their first meaning only in the dark version: in light
  `--navy` is the ground (near white) and `--white` is the ink. A colour that
  must be the same in both (a white tile under a logo, the PDF's paper
  colours) is written out, not a variable. The menu, the footer and the market
  strip's own colours are drawn the same in both: inside them the variables hold
  their first values (`KEEP_DARK`).
  No page mixes the two: the dark version has no contrasting or intermittent
  light panels. A section that was light from the start (`.section-light`: the
  Services pricing, the About page's body, the Insights pages, the privacy
  policy) is navy in the dark version and light in the light one. Those sections
  were written for a white ground with the same names (`--white` for a card,
  `--navy` for ink), so in the dark version the names turn about inside them
  (`INSIDE_LIGHT_SECTION_WHEN_DARK` in `scripts/theme_css.py`): a card is a
  lifted navy, the ink is near white. Where a rule inside one really means navy
  or white whichever version (a band, the lettering on a cyan button) it reads
  `--band`, `--band-ink` or `--on-accent` with the old name as its fallback. Do
  not add a panel that stays light in the dark version.
  The scorer has its own named colours and so its own light block, and what
  its script colours (`lit()`, `wash()`) is drawn again when the switch is
  pressed (the `sa-theme` event).
  Each tool's own page is not drawn for the light version yet: it does not
  load `theme.js`, so it has no switch and stays navy whatever was chosen.
  Convert its colours, then give it the two lines after `<body>`.
  `tests/theme_browser.cjs` opens every main page in both versions on a desktop
  and a phone: the switch and its drawing, the choice kept, and the contrast of
  every piece of text against what is behind it (4.5 to 1; a short list of
  labels that were a little under before is named in the test). New text on a
  themed page has to pass in both.
  The site says so in three places, and the wording is not edited unasked:
  "Every site we build comes in a light version and a dark one. A screen in a
  bright office and a phone at night are different rooms. Try the switch at the
  top of this page." under Website Design on the Services page and in the Tools
  page's first section after the strip, and its first sentence in the switch's
  hover text.
- The pages grow with the window, so that a reader at 100% on a big screen does
  not have to squint: a 1920px screen at 100% shows what a 1255px window shows
  at 150%. Every size on the main pages, the scorer and the Insights pages is in
  `rem`, and on a page whose `<html>` carries `class="sa-scale"` the root font
  size follows the window: 16px up to a window 1255px wide (the owner's own
  window at 150%, the size the pages were laid out for, so nothing there
  changed), then in step with the window. It stops at 175%, and follows the
  window's height too. `scripts/scale_css.py` holds the rule and the list of
  files, rewrites a px size as rem, and with `--check` fails on one. Write sizes
  in rem (px / 16), or write px and run it. What stays px: 1px and under, and the
  widths in `@media` conditions. A size a script sets has to be in rem too
  (`site/js/ticker.js` does this for its columns and its speed).
  A page not in that list (each tool's own page) does not carry the mark and is
  drawn as it always was, so it is never left with a big menu over small text.
  Convert its styles, then mark it.
  On a phone no text is under 13px: a font size under 13px is written
  `max(size, var(--tfloor))`, which the script does. The one size let under it
  is the menu's five links on a phone narrower than 350px, set smaller so they
  stay on one row. On the Tools page the taller text was paid for out of the
  gaps, so the strip still closes the first screen.
  `tests/scale_browser.cjs` opens every page at the owner's window and the
  owner's screen and holds that it is the same page enlarged, with nothing left
  at its old size, and on three phones that nothing is under 13px.
  Known and accepted: on a big screen the browser's own zoom between 100% and
  150% changes little, because the page already fills the window.
- A card that opens on hover waits for the pointer to rest, so a pointer passing
  over one opens nothing. The market strip's cards open after 300ms on a figure
  (`LINGER` in `site/js/ticker.js`), the statistics' source cards after the same
  (`transition-delay` in `site/css/cite.css`). A click, a tap and the keyboard
  open one at once, and it closes as it always did. `tests/ticker_browser.cjs`
  and `tests/hero_browser.cjs` pass a pointer over one (nothing opens) and rest
  on one (it opens).
- The menu reads Services, Approach, Tools, About, Contact, in that order, on
  every page, in the posts' shell (`scripts/build_insights.py`) and so on every
  tool page. `tests/pages_test.sh` holds it.
- Headlines. The blue part of a headline is the last thing in it and sits on a
  line of its own, on every page. The shared stylesheet does it for the inner
  pages (`.page-hero h1 em`), the home page for its own two. There are two
  exceptions: the scorer's headline on a phone (below), and the Insights page's
  headline from 561px wide, which is one row (below). The Tools page's headline puts
  the question: "Your website can do more than describe you." in white and "What
  should it do for you?" in blue on its own line.
- Every inner page opens on at least one supporting figure with its source, in
  the same form on each (`.hero-stat` in the shared stylesheet, with a source
  card): Services 62% (Broadridge), Approach 56% (Morningstar), Contact 3%
  (Orion), Tools 72% (Wealthtender). They are the home page's own figures and
  must say what the home page says of them. The About page is the exception: it
  carries no figure, and the DeVoe deal count is not on it. On the Services and
  Tools pages a phone shows the figure after the services and the tiles, which
  keep the first screen.
  The line that closes How We Work, on the home page and on the Approach page,
  reads: "Adoption shouldn't be a battle. It should be a non-event."
  A claim with a number or a "most" in it needs a source or it goes: a reader
  must be able to check it. The Approach page and the Salesforce page carry the
  same two sentences and must match: "A cleanup built on someone else's template
  workflow does not stick. We build on top of the way your team already works."
- The About page is the founder's. Its copy is final and used verbatim: the
  wording is the owner's and is not edited here; no "team" language. Its parts:
  the opening, The Founder (name, title, the bio, and the line "When I recommend
  something, it is because I have built it or worked with it."), Who We Are, Who
  We Serve (nine, in a set order), What to Expect (six cards, three across,
  stacked on a phone) and the closing band.
  Its order is hook, the man, then the firm. So the opening is the headline and,
  under it, the seats (`.ab-seats`: trader, retirement plans, founding principal,
  M&A, registered, each with where; drawn from the bio; the labels are a draft
  and their wording is the owner's, except the Bancroft Capital seat, which is
  settled: "Founding principal", never "Founding partner", the same title the
  firm prints everywhere else; `tests/pages_test.sh` fails if the older one
  returns. The label column is as wide as the longest label on one line,
  10.5rem and 11rem under 761px: a longer label has to be measured, or it
  wraps and the opening grows), The Founder comes next, and Who We Are
  follows it, opening on the firm's paragraph about CRM and websites. The bio
  has no career paragraph: the seats above it say the same, and the section
  stays under a screen long.
  The founder's picture is a drawing on white
  (`site/img/mike-spatacco-founder.webp`, `-2x.webp`, `.jpg`, each tag with
  `?v=`), shown whole, never cropped to a circle, on a white card inside a cyan
  line set off from it. From 1000px it stands in the page's opening, at the
  right of the headline with the name and title under it, so the first screen is
  not a headline alone on the navy; the line quoted above stands beside the bio
  lower down. On a phone the picture is above the bio. The card is white in both
  versions: it is the picture's paper. The source file was 1000px wide, so the
  sharper version is 1000, not 1200. The page's structured data names the
  founder (a Person inside the AboutPage) with that picture, which is also its
  share picture. The line about movie nights ends on a link, "See what's on
  Mike's list", to `/films/`.
  Photography is among the interests there: the sentence reads "on the tennis
  court, on the golf course or behind a camera." The gallery and its link, "See
  some of Mike's pictures", wait on the photos. The mountain photographs are not
  on the site, as a background or otherwise, until the owner says.
  What to Expect is headed "How an engagement works."
  `tests/pages_test.sh`.
- The Tools page opens on its tools: tiles that fit the site's scheme, visible
  at first glance. Its first section holds three kinds (Business, Sports,
  Movies) and the tiles of the kind chosen only, Business to begin with. Every
  tool is of exactly one kind; a platform that runs privately is filed with what
  it is for (the CRM under Business, the league platform and the golf pick'em
  under Sports). Do not add a fourth kind or an "All": more categories and all
  thirteen tools at once were too many for a phone's first screen.
  A tile goes to its tool, or, for a platform that runs privately, opens what
  it is (its address is still its card lower down, `#built-...`, which is where
  it goes without the script). A tool added to the page needs a tile, and a
  tile needs its tool: `tests/pages_test.sh` fails until they match.
  A tile says what it is. A tool a visitor can use now (`tl-live`) has a filled
  badge and says "Interactive: try it now", and a platform described lower down
  (`tl-see`) is quieter and stands under "Built to order". Which one a tile is
  follows from where it leads (`#built-...` is described), and in each kind the
  tools to use come first. Where the kind chosen has four tools or fewer
  (Business, Movies) the tiles are large and the words show, the tools to use
  the larger; a longer list (Sports) keeps the small tiles, told apart by the
  badge. On a phone too short for the large tiles they fall back to the small
  ones.
  The three are named as categories and the tiles as what they are. The chips
  stand under the words "Browse by category" and each says how many tools it
  holds; the tiles stand in two named groups, the tools to use under
  "Interactive" and the platforms under "Built to order", whose tiles are in a
  dashed line.
  The platforms are a level down, and each is a press with a caret, the common
  sign that text opens on a click. "Built to order" is one slim row under the
  tools, its name at its left, and a platform's tile ends in a caret
  (`.tl-caret`). Pressed, what it is opens under the row (`#tl-more`): its
  card's heading, two sentences and three figures, "Ask for a walkthrough", and
  "What it does", which goes to the card with its list open. The words are read
  from the card when the tile is pressed, so there is one copy of them. One is
  open at a time; pressed again, or another kind chosen, it closes. Opening one
  may push the strip off the first screen (the visitor asked for the text);
  closed, the strip still closes the first screen with every kind chosen, and
  the row for it was paid for on a short window by lowering the small tiles
  (`min-height` in the two short-window rules, one by `max-height` and one by
  `min-aspect-ratio` for the same window enlarged). "What it does" on a card
  lower down wears the same caret, not a plus sign.
  On a phone, which has no height to spare, the chips fill the row unlabelled,
  the tools to use lead without a heading and one named line parts them from
  the platforms, which share a row; the same height came out of the gaps. A
  kind with no platform (Movies) shows no second group.
  The scorer is named Advisor Presence Index wherever a visitor reads its name:
  its own page (hero tag, structured data), its tile and card on the Tools page
  (no second name under it), the free audit level and the plan lines on the
  Services page, the FAQ, the privacy policy, `/score/` and `llms.txt`. Its
  search title keeps the words people type: "Advisor Presence Index: Free
  Website Score for Financial Advisors". "Digital Presence Scorecard" is the
  name of the PDF it produces, and stays on the PDF. The tool's address, its
  file names and the owner's notices ("Website Scorer run", "Website Scorer
  lead") are unchanged. `tests/pages_test.sh` holds the name.
  Its card on the Tools page says what it scores: seven website categories,
  named in the scorer's own order, and LinkedIn presence as the optional
  eighth. `tests/pages_test.sh` reads the card's count and list against the
  scorer's `WEBSITE_CATS`, and holds `llms.txt`, the scorer's own description
  and the FAQ to a list of as many. Change a category on the scorer and those
  four change with it.
  Icons are drawn, not emoji: thirteen symbols at the top of
  `site/tools/index.html`, one a tool, used by its tile and by its card lower
  down. A card the build adds takes its icon from `CARD_ICONS` in
  `scripts/build_site.py`. No emoji stands in for an icon on that page.
  That section is as tall as the first screen less the market strip, which comes
  next in the page, so the strip lies along the bottom of the first screen, all
  of it showing (`min-height` in `svh`, the screen as a phone shows it with its
  own bars up; the 2.125rem and 2rem there are the strip's heights, 34px and 32px
  as drawn, and change with them). What the section holds is centred in it, and
  held where it stands once a visitor touches it, so choosing a kind does not
  move the row just pressed. `tests/hero_browser.cjs` opens it at the owner's
  window (1255 by 607), the owner's phone (430 by 744) and the commonest phone
  (390 by 664); a phone that shows less height gets the same screen set tighter
  (two rules by `max-height`), and on the smallest the eight Sports tiles push
  the strip just under. The rules for that section are scoped to it
  (`.tl-hero`), because each tool's own page is built with the same head.
  The figure's source card on that first screen opens up and to the right of
  the figure, over the empty side of the headline, and covers no category and no
  tool. On a phone it opens in place, as on every page.
  Lower down, a platform's card is short: its name, two sentences, three
  figures and "Ask for a walkthrough". What it does, point by point, is behind
  "What it does", closed until pressed. No section of the Tools page is light.
  The Sports and Movies section is one grid on the navy, every card the site's
  panel with the same parts in the same order (drawn icon, name, two sentences,
  "Interactive", "Open"), under the two kinds the top of the page names, Sports
  and Movies, the card evaluator filed with Sports. Do not bring back themed
  panels there (a stadium, a cinema, a trading card): they are out of keeping
  with the site's style. Those rules are scoped to that section (`.fun-band`),
  because each tool's own page is built with the same head and still shows the
  old Sports Desk panel, which is that page's own look.
- The Services page opens on its services, not on talk. The four sit in the
  first section, beside the headline from 1000px wide and under it on a phone,
  each going to its own part of the page, and all four are on the first screen
  at the owner's own window (1255 by 607: a 1880px screen at 150%) and on a
  phone. Nothing goes between the menu and them, and the headline there stays
  the size it is. Its blue line is "Pick where to start." What each option says
  beside its name (free, weeks, the hosting price) is read off the page's own
  parts by `tests/pages_test.sh`; `tests/hero_browser.cjs` opens it in a
  browser. A block of links inside a page is a `div`, never a `nav`: the
  shared stylesheet pins every `nav` to the top of the window.
  The audit's free level, Advisor Presence Index, is the website scorer, and it is not a
  level to choose. Anything on the site that offers the free score goes to the
  scorer. Its card has two ways: "Score my site" is a link whose own edge is
  laid over the whole card, so a tap anywhere opens the scorer, and "Bundle with
  other services" is a button above that edge which puts the score in the plan,
  or takes it out. A button is never put inside a link: that is why the card is
  a `div` and the link is stretched.
  With a project level picked (an audit, a design or a CRM level) it is in the
  plan by itself, as it comes with every paid engagement: the card shows ticked,
  the plan lists it first as included and free, and its button only says
  "Included in your plan". A hosting plan alone does not bring it in: project
  work only. Its card says it comes with every project.
- The logo. The menu on every page shows the wordmark alone, cut out of its
  square, lettering white (`site/img/wordmark-on-dark.png`, made by
  `scripts/logo_cutout.py`), 48px tall on a desktop as drawn (3rem: it grows
  with the page) and never under 36px. The whole logo file
  (`site/img/logo.jpg`: the wordmark small in the middle of a white square) is
  never shown directly on a dark page: at 36px tall it left the name about 8px
  tall and near invisible. Both logos go where there is room for both, which is
  the footer. The two are not put side by side in the menu.
  In the footer they are apart, so the SA mark is a reference and does not
  compete with the wordmark. The wordmark signs off at the left; the mark is the
  last thing at the right, after the line of text. Up to 900px wide the wordmark
  and the mark share the first row, left and right, and the line of text is
  under them. The SA mark (`site/img/logo-square.png`) stays the picture for
  search and profiles. `tests/pages_test.sh` and `tests/logo_browser.cjs` hold
  all of it.
  The wordmark's tags and the `shared.css` link carry `?v=` and the first eight
  characters of the file's SHA-1, because the host keeps both for a year: change
  `site/css/shared.css` and the link on every page (and in
  `scripts/build_insights.py`) must change with it. `scripts/asset_versions.py`
  writes the current version into every tag for the shared files
  (`shared.css`, `cite.css`, `insights.css`, `ticker.css`, `ticker.js`, and
  `theme.js` and `source.js`): run it after changing one. `tests/pages_test.sh` runs its
  `--check`.
  Off the site the wordmark leads too (LinkedIn, Google search): the share
  picture every page names (`site/img/social-card.png`, with a `?v=`), and the
  LinkedIn banner and Google cover in `brand/profile/`, all drawn by
  `scripts/brand_images.cjs`. The browser-tab icon is its own drawing: SA in
  white on a navy tile over the cyan-to-purple line (`scripts/favicon.cjs`),
  every icon tag carrying `?v=`. The SA mark on white is not used there: at tab
  size it is a pale smudge. Three places stay the SA mark because they are small
  squares where the wordmark cannot be read: the browser-tab icon (as that
  drawing), the logo search engines are given in the home page's structured data
  (Google asks that it look right on white, where white lettering would vanish),
  and a profile picture unless the owner chooses the wordmark square. The
  profiles are the owner's accounts: the files are made here, the owner uploads
  them.
- Pages are never kept by the host's page cache (`site/.htaccess` marks
  every `.html` file `private, no-cache`), so a publish shows without anyone
  clearing a cache. Scripts, styles and images are kept for a year: when one
  changes, its address must change (a `?v=`), or returning visitors never get
  it.
  That holds for a page reached by its folder (`/tools/`, `/services/`) and
  not for one asked for by file name. Measured on the live host 2026-11-27:
  `/tools/` answers `private, no-cache`, while `/tools/index.html` and every
  other `.html` address answer `max-age=15552000` (180 days) with
  `x-proxy-cache-info: DT:1`. The host (SiteGround's NGINX Direct Delivery)
  hands such a file out itself, and none of `site/.htaccess` is applied to
  it: not "check before reuse", and not www to the bare domain either. The
  effect when the scorer was `/tools/website-scorer.html`: a browser could go on
  running a copy from before the recorder existed, so scores were missing from
  the record, and on `www` the page opened but its calls to `score/run.php` and
  `score/lead.php` were redirected and dropped. So a page people are sent to has
  a folder address. The scorer is `/tools/website-scorer/`
  (`site/tools/website-scorer/index.html`); its old address forwards from
  `site/.htaccess`, which works because the old file is gone and the request
  reaches Apache. `tests/pages_test.sh` holds that no sitemap address ends in
  `.html` and that nothing published points at the old one.
  Every tool's own page has a folder address as well (five in `/tools/` and
  the three NFL tools). Each is
  `<name>/index.html`, the build writes each NFL tool's page to
  `tools/football/<id>/index.html`, and the old addresses forward from
  `site/.htaccess`. `tests/pages_test.sh` holds that no page in the build is
  addressed by file name, and the publish checks on the host that the old
  files are gone.
  Nothing is under `/unleash/`. The two unlisted pages that were there (a
  gate and the page behind it) were removed on 2026-12-16 and do not come
  back. Every address there answers 410 Gone from `site/.htaccess`, the old
  file names included. That line is also what answers for the folders
  themselves: a publish removes files from the host and leaves their folders
  (`scripts/remote_deploy.sh`), and an empty folder would otherwise answer
  as forbidden. `tests/pages_test.sh` fails if the folder returns, if
  anything published links there, or if the line is gone, and every publish
  looks on the host and fails if a file is under that folder there.
  What is still a file asked for by name: the live NFL tools a page frames
  (`/tools/football/live/*.html`) and the scripts and data beside them, which
  the football folder's own `.htaccess` marks "ask before reuse" and the host
  hands out for months all the same. The page that frames one names it by its
  whole address with the file's version (`?v=`, `scripts/build_site.py`), so
  a tool that changes is fetched afresh. Its scripts are named by version too
  (`live/build.mjs`, `?v=` on every script tag a page carries): on 2026-11-28
  a changed `shim.js` was still the day-old copy at its bare address, kept for
  a year by the host and Cloudflare. A script another script loads later by
  itself (the player card) is still asked for by its bare name.
  Turning NGINX Direct Delivery off for the site (Site Tools > Speed >
  Caching) would put every address under the site's rules; that is the
  owner's setting, and before it is turned off the long life of scripts,
  styles and images has to be written into `site/.htaccess`, since the host's
  own layer is what gives it to them today. To check a page's cache life, read
  its headers at the address a visitor uses, not at its folder.
  The site is behind Cloudflare, which keeps a script, style or image for that
  year under its full address, `?v=` included, at each of its locations. So a
  new address must never be asked for before the publish that brings the file
  has finished: asked early, Cloudflare is handed the old file and serves it
  under the new address from then on. On 2026-11-26 a check of
  `ticker.css?v=...` made a minute before the publish landed left the Newark
  location serving the old stylesheet, and the strip showed unpinned. To check a
  publish: read the page, which is never kept, until it names the new address,
  and only then fetch the file and compare its SHA-1 with the tag, several times
  so that more than one location answers. A count of some word in the file
  proves nothing. If a wrong copy is kept anyway, change the file so its address
  changes; the owner can also purge that address in Cloudflare.
  A visitor cannot cause it either: the publish unpacks everything a page
  loads first and the pages last (`scripts/remote_deploy.sh`,
  `tests/remote_deploy_test.sh`), so no page names an address before its file
  is there. Keep that order.
- Every www address is forwarded at Cloudflare, before the host sees it (the
  redirect rule "www to bare" in the owner's Cloudflare account: wildcard
  `http*://www.spataccoanalytics.com/*` to `https://spataccoanalytics.com/${2}`,
  301, query kept). The site's own rule forwards pages, but the host hands out a
  file asked for by name itself, so without the rule www `/index.html`,
  `/sitemap.xml` and `/robots.txt` answer as live pages, and Google chose www as
  the home page's canonical. Checked the day it went in (2026-12-10): all three,
  a page with a query and plain http each answer 301 to the bare address. Do not
  remove the rule. `.github/workflows/www-forward.yml` and `worker/www-forward`
  were a first try with the deploy token and were refused (that token may not
  edit the zone's rules or routes): they are not what forwards, and a Worker
  named `www-forward` sits in the account bound to no route. To check from a
  session, ask as plain curl or a real browser: the host answers 520 to a script
  that claims to be a browser.
- An NFL tool's page opens on the tool: no button or "open full screen" step
  stands between a visitor and it. Where a tool runs live
  (`scripts/build_site.py`, `.nfl-top`) there is no hero: under the menu come
  one slim line (the tool's name, how to use it, a quiet "Own tab" link), the
  Sports Desk tabs, and the frame, edge to edge, filling the rest of the first
  screen (its height is the screen less where it starts, `--nfl-at`, measured by
  the page). What it does and how it is built follow below. Nothing goes between
  the tabs and the frame. A build with no live tools still draws the old page
  with a screenshot. `tests/pages_test.sh` holds the order.
  Inside the frame the tool wears the site's colours and leads with its table,
  so the games are not a screen of scrolling down. The source names its colours
  as variables, so `live/shim.js` gives them the site's navy, cyan and greys
  (and its light palette for a full-screen reader who picks light; inside a tool
  page it is always navy, like the page round it), sets DM Sans, and, framed,
  reorders the page: the tabs, the week strip, the filters and the games first,
  the season's summary, the "as of" bar and the opening words under them.
  `live/build.mjs` turns the white lettering on an accent fill into
  `--on-accent`, navy on the cyan. Nothing in the source is edited; a new block
  in the source lands after the table until it is placed.
  On a phone the Lines Tracker's filter chips are one row to swipe: wrapped,
  they took four rows and pushed the first game under the first screen. The team
  picker is fixed to the window there, since a row that scrolls cuts off what
  hangs out of it.
- No em dashes in anything written to the site, the docs or commit messages.
- Pull request titles, pull request descriptions and commit messages describe
  the change in neutral technical terms only. The repository is public and its
  pull requests appear in search results for the firm's name. Do not quote or
  paraphrase the owner's requests there, and do not include a "What the owner
  asked for" section, personal notes, client names or business plans. Say what
  changed in which files and how it was checked. Existing pull requests and
  history are left as they are: do not edit or delete them.
- Private names stay private: the denylist in `config/hosting.json` applies
  to every built file.
- Project prices never go in this repository: not in a page, a test, a
  commit message or a pull request. The repository is public. They live in
  the `SERVICE_PRICING` secret only. Hosting prices are public and are in
  `site/services/index.html`.
- How much of the project pricing is locked: some, but a visitor gets one price
  free. Each project price on `/services/` is a "Click to unveil" button. The
  first click shows that one price, with no email, and puts its level in the
  plan; `site/services/pricing.php` remembers it in an HttpOnly cookie for 30
  days and gives an address at most two different prices a day. That is a
  soft limit, said so in the code: it stops a script, not a person on a second
  connection. Any later click opens the pricing form with the price seen and
  the one clicked ticked, every other priced item under "Add other services",
  then name, email and firm. The email brings every project price onto the
  page, and the notice lists each service ticked by name and the one seen
  first. `tests/pricing_test.sh` and `tests/notice_test.sh` hold it.
- Every statistic on the site carries its source: the publisher and year in
  view, and a source card (`site/css/cite.css`, `site/js/cite.js`) with the
  finding, who was surveyed and a link. A number with no checkable source
  does not go on the site.
- A post is a file in `content/posts/` (format at the top of
  `scripts/build_insights.py`). The site is where a piece is published;
  LinkedIn gets its words from `build_insights.py --linkedin SLUG` and a
  link back. Only the `practice` category appears on the homepage.
- The Insights page (`/insights/`) opens on the newest piece, never on a
  headline alone. Under a slim top (`.page-hero.in-top`: the headline is the
  line that closes the firm's posts, "Making advisor technology" in white and
  "fit the practice." in blue, with no line under it) the first
  screen holds the newest piece whole (`.in-lead`): its picture at the left,
  its title, its opening lines, "Read the post" and "View on LinkedIn". On a
  phone its title comes first and its picture under it. Every other piece is a
  card (`.in-tile`), newest first, three across on a desktop and fewer where
  there is not the width: a square picture on top, then its tag, title, opening
  lines and date. A piece with no picture has its title drawn where the picture
  would be, on the navy of the pictures (`.in-tile-cover`, the same in both
  versions). No piece is printed in full on the Insights page.
  Its headline is one row from 561px wide, the white part and then the blue;
  on a phone the blue part keeps a line of its own. The top is short on
  purpose, so that the first row of cards reaches the first screen: at the
  owner's window at 100% (1920 by 1080) about half of each card's picture
  shows there, which is where a picture carries its title, and a visitor sees
  what else there is before scrolling. A change that adds height above the
  cards (the top, the gap under it, the newest piece, the gap under that) has
  to take as much out. The same slim top is on every article and post page.
  A piece is an article (`content/posts/`) or one of the firm's LinkedIn posts,
  word for word: `site/data/posts.json`, newest first, each
  `{date, slug, title, body, image, linkedin_url}` and, where it applies,
  `article`; the body's paragraphs parted by a blank line; pictures in
  `site/img/posts/`. Each LinkedIn post has a page of its own,
  `/insights/<slug>/`: its title, its date, its words in full, "View on
  LinkedIn", its picture beside the words (above them on a phone), and under it
  "Keep reading" (three other pieces) and "All insights". The `slug` is
  required and is that page's address for good: a title may be reworded, a
  published slug is never changed. A post's first line is not printed a second
  time when it repeats the title. The words are in the page source and nothing
  is fetched to draw them: the pages are built at publish, not served by PHP.
  Each such page has a description of 80 to 160 characters drawn from its
  opening, its picture as its share picture, and BlogPosting data naming the
  firm as author with the LinkedIn address as `sameAs`.
  An update whose words are also an article names that article's slug as
  `article` (the first update and the first article share words). Both keep
  their cards and their pages. While the article is published, the update's
  page gives the article's address as its canonical address, carries no
  structured data and is left out of the sitemap, so search engines are given
  those words at one address.
  An update with no `linkedin_url` shows no link. A post there with no slug, a
  slug already in use under `/insights/`, an em dash, a plain email address, a
  link that is not on linkedin.com or a picture outside `/img/posts/` does not
  build. An article's page has the same slim top and "Keep reading". The
  sitemap dates an update's page by the last commit that changed that row's own
  words, not by a later row arriving (`scripts/sitemap_finish.py`), and a
  publish names to IndexNow the update pages it changed and then `/insights/`
  (`scripts/indexnow.py`, from `BEFORE`). The RSS feed lists articles only.
  Insights is not in the menu, and the home page shows `practice` articles
  only. `tests/insights_test.sh`; `tests/hero_browser.cjs` opens the first
  screen at 1255 by 607, 1886 by 910, 1440 by 900 and 1920 by 1080 and on
  three phones.
- A press release is a file in `content/news/`, named for its address
  (`content/news/<slug>.json` is `/news/<slug>/`), built by
  `scripts/build_news.py` on the Insights post page: the same shell and slim
  top, the tag "News · Press release" (News leads back to the index), the
  headline, the day and Bala Cynwyd, PA, the summary, the blocks an Insights
  post takes, and a close with the firm's line, the media contact and two
  links, then up to three other releases under "More releases". Search engines
  are given NewsArticle data: the headline, the day published, and the firm as
  author and publisher. The site is where a release lives; copies sent
  elsewhere link back to its page.
  `/news/` is the index: the published releases newest first, the newest whole
  across the top and the others as cards, on the Insights page's own layout.
  It exists only while a release is published: with every release a draft
  there is no `/news/` folder, and the index is in no sitemap, `llms.txt` or
  IndexNow notice. The menu does not change, and no page outside `/news/`
  links to it.
  The media contact names the founder, the phone (484 278 1697, to call or
  text) and one link. No email address is written on a release page, on the
  index or in the builder: the link goes to the Contact page and carries the
  classes `sa-email-link` and `sa-email-display`, which the shared script
  (`site/js/shared.js`) fills in a visitor's browser from two parts it holds
  apart. With script it reads as the firm's address and opens a message to it;
  without, it is the way to the Contact page. The build refuses a release
  page or an index with an address spelled out or a `mailto:` in its code
  (`EMAIL` in the builder).
  `"draft": true` keeps a release out of everything: no page is built, the
  sitemap and `llms.txt` do not list it, and the publish names nothing to
  IndexNow. Taking `draft` out is the whole of publishing it: the page, its
  sitemap entry (dated by its own file, `sources()` in
  `scripts/sitemap_finish.py`), its line under News in the built `llms.txt`
  (the build writes that section; the kept file names no release) and its
  IndexNow notice follow, and so does the index, which is dated by the
  published releases and named to IndexNow after the release. Publishing a
  release changes its own file and nothing else: the checks follow the state
  that file is in (`tests/news_test.sh`, and the sitemap's count in
  `tests/pages_test.sh`), so no test is edited on the day. A draft that
  breaks a rule cannot stop a publish. The
  slug is the address for good. One release is in the repository, a draft:
  `advisor-presence-index-launch`, whose headline, summary and text are
  placeholders until the owner approves the release, and which names no day
  yet. A placeholder cannot be published by taking `draft` out alone: a
  release does not build without a `date`, or while any of it still says
  "pending owner approval" (`PENDING` in `scripts/build_news.py`). The page
  type's own words (the tags, the index's headline, title and description, the
  closing line, the media contact's wording and the link labels) are a draft
  too.
  Links from a release to the scorer carry `utm_source=press`,
  `utm_medium=newsroom` and the release's `campaign` (`TOOL_TAGS`). The page is
  on this site, so `site/js/source.js` treats them as inside links: a form
  filled in afterwards keeps the reader's first outside source and records
  `via=press`, and the medium and campaign on an inside link are not recorded.
  The printed address `/presence-index` is never linked from a release (one
  that does it does not build). A release is held to the site's rules: no em
  dash, no plain email address, a statistic only in a `stat` block with its
  full source (a plain fact about the product, such as seven categories or
  100 points, is not a statistic). `tests/news_test.sh`.
- Mike's Movie List is `/films/`: the founder's own progress through the two
  film trackers, for anyone to read and nobody to change. It shows "X of N
  watched" with a bar for each tracker, the full list with a filter All /
  Watched / Still to watch, one line of introduction, and a link to the tracker
  so visitors can start their own list. The trackers do not save to a database:
  each saves in the visitor's own browser and nowhere else, and the
  `tracker-api.php` left on the host (not in this repository) answers "Database
  connection failed". So the page is built from files in the site. Each tracker
  has an "Export my list" button that downloads which films are marked watched
  and nothing else; the two exported files are kept as
  `content/films/afi-tracker.json` and `content/films/oscar-tracker.json`, and
  `scripts/build_films.py` builds the page from them and from each tracker's
  own list of films. There is no endpoint, no email and no write path. A
  tracker with no file is left off, and with no file at all the page is not
  built. The Best Picture tracker lists 167 films, the 97 winners and beside
  them contenders and box-office films; this page lists and counts the winners
  only (`only` in `TRACKERS`), since there are not 167 Best Pictures. Its one
  line of introduction reads "Mike's running tally of the films he and his
  family have watched." As of 2026-12-03 the lists hold 44 of the AFI 100 and 20
  of the Best Picture winners. A tracker's whole backup also carries ratings,
  reviews and the names of other people: only the numbers of the films watched
  are taken from one, and a backup itself is never put in this repository.
  `tests/films_test.sh`.
  A visitor can put a list of their own beside it, with no login. "How many have
  you seen?" puts a Seen it button on every film; the page then says how many
  both have seen, how many only the founder has and how many only the visitor
  has, with three more filters, and a line beside it says the tool was built
  in-house and a firm could have its own (`PITCH` in `scripts/build_films.py`: a
  draft; its wording is the owner's). The ticks are kept in the visitor's
  browser under the tracker's own key, so the tracker opens on the same list and
  a list begun there is compared here without a press; a rating or a note
  written in the tracker is never touched. Nothing is sent anywhere.
  The words "Just for fun" are not used anywhere on the site. The Tools page's
  section is labelled Sports and Movies and this page's tag is Movies.
  Its first screen invites and is interactive, never a headline alone on the
  navy. A card beside the headline (under it on a phone) puts up to ten films of
  the first list one at a time, six the founder has seen and four not, shuffled,
  with Seen it and Not yet, a running score against the founder's and a dot a
  film; at the end it says how many the visitor has seen, how many the founder
  has, how many they share, and "See the whole list". Seen it is a tick on the
  visitor's own list, so the lists below are already compared. The card is one
  of two choices on the first screen, so a visitor can look around or engage:
  under the headline two tiles, one a list with its count, go to that list. Both
  are whole on the first screen at 1255 by 607 and 390 by 664 (a phone leaves
  out the line of introduction to fit it).
  The card is also a guided walkthrough, which shows what a free tool can do and
  how it can lead to a conversation. The full sheet is the two tiles. The card
  opens on three choices in one row: Ten at random (chosen to begin with), "AFI,
  from #1" (the hundred in rank order) and "Best Picture, newest first" (the
  winners, the latest back; `TOUR` in `scripts/build_films.py`, with a shorter
  label each for a phone). A walkthrough shows "7 of 100" and Stop here in place
  of the ten dots and a line along the card's foot for how far in; its place is
  kept in the visitor's browser (`fl-tour-<list>`), so the same choice on a
  later visit picks up where it stopped, and a list finished starts again.
  Stopped or finished, the card gives the score, See both lists, and the pitch
  with "Start a conversation" to the Contact page: that link is the whole of the
  lead capture, and the card holds no form and sends nothing (saving by email
  still waits, below). The row cost height, so the label came out and the card's
  padding came down: it ends on the first screen at 1255 by 607, 1886 by 910 and
  390 by 664 on every one of the 197 cards. Its labels and lines are approved:
  do not reword them unasked.
  The card draws on both lists, and of the Best Picture list the winners only. A
  film on both lists is asked once and ticked on both. Each film is shown as
  what the tracker knows of it (`fl-data`, built from the trackers' own lists:
  year, director, three stars, genre, synopsis): a poster DRAWN from those
  details, coloured off the title, beside who made it, who is in it and what it
  is about. The card is there to show competence, so its detail matters. The
  drawn poster is paper: the same in both versions.
  A film's own poster is shown in its place where the site holds one
  (`site/img/films/<tracker>-<id>.webp`, 330px wide, named with its version by
  the build; the drawn one stands until it loads and for a film with none). The
  posters are the studios' artwork; TMDB's free key does not cover a firm's
  site; their use here rests on fair use (small, to identify the film, with a
  credit line at the foot of the lists: "Posters belong to their studios and are
  shown to identify each film."), which the owner accepted. They were taken from
  Wikipedia's film articles, once each, naming the site as the requester as its
  rules ask; a file its servers refuse to a script is left drawn, and so is a
  poster that is wider than tall. A poster is shown whole in its frame, never
  cropped to fill it. If a studio or anyone else asks for one to come down,
  delete its file: the drawn poster returns. A film on both lists shares one
  poster, and the ones never matched were fetched by their article's own name:
  141 of 197 in all. The rest keep the drawn poster: no more are fetched unless
  the owner sends the files.
  The card is spare, not crowded: the poster carries the year and the title
  only; beside it the title, one line of year and list, the synopsis, then the
  director and the stars on a line each. Each card also says whether the founder
  has seen the film, under its year, with the list's own cyan tick.
  The words keep to the poster's frame: the block beside the poster is exactly
  as tall as the poster, the title at its head and the credits at its foot (the
  director, and two of the stars on a desktop), the synopsis clamped to what
  fits, a long title set a size smaller. A change to what the card says has to
  be measured on every film: no line may pass the frame's foot.
  Compared, a row of a list is the film and two marks, the founder's (a cyan
  tick) and the visitor's (a purple circle to tick), under a key that names
  them. Do not use words and a Seen it button on every row there: it reads busy.
  Still to build, when the owner says: saving a list by email (a sign-in link,
  no password) so it follows a visitor to another device and arrives as a lead.
  That waits on the mail records, the wording of the email and a line in the
  privacy policy, which is the owner's. `tests/films_browser.cjs`.
- The weekly statistic follows `docs/stat-bank.md`: the next item from the
  private stat bank (`/bank/`), traced to its real source, drawn as a card
  (`scripts/stat_card.cjs`) and written as a post. Nothing from the bank is
  published, on the site or anywhere else, until the owner says so. What is
  in the bank is private: never copy an item, a file or the bank's password
  or token into this repository, a commit or a pull request.
- The market strip is on the tools page, not the home page. The opening copy
  comes first, the strip sits between it and the Financial Services section, and
  once the page is scrolled past it the strip stays pinned under the menu
  (`position: sticky`, its top set to the menu's height by `site/js/ticker.js`).
  In `site/tools/index.html` it is the page's own child, between those two
  sections, never inside one: inside a section it would stop being pinned when
  that section scrolled away, and its cards would be cut off. Its stylesheet and
  script tags sit beside it, not in the head or after the footer, because the
  build reuses that page's head, menu and footer for each tool's own page.
  A card always shows whole. Pinned, it opens below the strip. At the start,
  where the strip lies along the bottom of the first screen, it opens above it,
  and where there is not the height for that (the owner's own window, 607px
  tall) it is laid out wide, in two halves side by side (`wide()` and `under()`
  in `site/js/ticker.js`). A change to a card's contents has to be checked at
  the start position as well as pinned.
  The strip (`site/js/ticker.js`, `site/market/feed.php`,
  `site/lib/market.php`) shows only figures the site may show: each comes
  from its publisher's own free feed and says in view who published it and
  for when. The S&P 500, the Dow and gold are licensed data. They do not go
  on the strip from a free or scraped feed: only from a source the owner has
  a licence for. The energy key is the `EIA_API_KEY` secret and is never in
  this repository.
  Brent and WTI are not the energy publisher's own figures: it buys them from
  Refinitiv and republishes them with permission. The owner knows this and has
  ruled that both stay on the strip, so do not take them off or raise it again.
  Its weekly gasoline price is its own survey.
  The RIA deal count on it is DeVoe & Company's, typed into `MARKET_DEALS`
  each quarter (`docs/stat-bank.md`). It closes the strip: the strip opens on a
  market figure, one with an up or down arrow. Every card is drawn, not written
  out. The deal count: the count, a bar toward the record, and the year beside
  the record year quarter by quarter, all from numbers in that same place. A
  market figure: its value and change, a line of its recent history, the low,
  the high and the change. The history comes from the same publisher's feed as
  the figure and is kept with it; a chart needs five days of it. The energy
  figures are asked for hourly, because their publisher releases the daily oil
  prices once a week.
  Its hover cards name the source with a link and end on the line: "This tool
  runs entirely on free public data. Yours could too." That is as far as the
  hover sells: no link and no direct pitch. The question of why a visitor's firm
  has no tools like this is asked where the strip is referenced elsewhere on the
  site. The host keeps scripts and styles for a year, so the strip's two tags in
  `site/tools/index.html` carry `?v=` and the first eight characters of each
  file's SHA-1. `tests/market_test.sh` fails until they match.
- Search: a page's title says what the page sells or does, not its menu name
  ("Services" alone tells a search engine nothing). Every page in the sitemap
  has a description of 80 to 160 characters and is not `noindex`; a delisted or
  private page is `noindex` and not in the sitemap. After a merge, the publish
  sends the pages that merge changed to IndexNow (`scripts/indexnow.py`), for
  Bing. Its key is the 32-character `.txt` file in `site/`, public by design:
  do not treat it as a secret or delete it. Google is reached through Search
  Console and the sitemap, which only the owner's account can do.
  An audit on 2026-11-27 found no AI crawler blocked and the basics in place.
  Since then: `robots.txt` asks no crawl delay; About, Tools, Contact, Approach
  and Insights have titles that say what the page does; the Contact page, the
  scorer and the resume parser carry structured data; every tool page with a
  page of its own has a title, a description, its own canonical address and
  share tags (the hobby tools left the sitemap on 2026-12-11, below).
  The phone number, 484 278 1697, is on the Contact page, in the home page's
  structured data and in `llms.txt`.
  Structured data is not put in the Tools page's head: each NFL tool's page is
  built with that head and would claim it.
  Cloudflare keeps `robots.txt`, `sitemap.xml` and `llms.txt` for months unless
  the owner's cache rule bypasses them.
- Being named by AI assistants is a goal of its own. A baseline was measured;
  its figures stay off the site and out of this repository until the owner says.
  What is in place:
  The sitemap is finished by `scripts/sitemap_finish.py`, last in the build:
  the firm's pages, each with `<lastmod>` from the last commit that changed its
  own source by more than a `?v=`. The film lists, the sports tools, the two
  explainers and the card evaluator (`UNLISTED`) are off it and nothing else:
  still built, linked, with breadcrumbs, and NOT noindex (sitemap removal only).
  IndexNow names only what the sitemap lists, so they are no longer sent to Bing
  either. A shallow checkout writes no dates; the publish fetches the whole
  history and stops if a listed page has none, so a page built from a new kind
  of source needs its source named in `sources()` there.
  The founder is one person on every page that names him:
  `https://spataccoanalytics.com/about/#founder`, "Michael J. Spatacco", Founder
  & CEO. The firm's record names him as `founder`, the About page's Person
  carries that id, and an Insights article is his (its `author`, and a byline
  under its date). No "Jr.", and Gladstone only as a past seat in the About
  page's words, never in structured data.
  No plain email address in structured data or in `llms.txt`: the firm's record
  has the phone and a `contactPoint` to the Contact page.
  The home page says who founded the firm, in view: "Spatacco Analytics was
  founded in 2026 by Michael J. Spatacco, Founder & CEO, after nearly 20 years
  in financial services.", the name linked to `/about/`, as a second paragraph
  of Let's Talk (`.contact-founded`). The band's padding came down to pay for
  part of it; it is still 16px taller at 1255 wide and about 85px on a phone.
  No page, script or text file a visitor is sent spells the email address out;
  the Services page's error message reads "or call or text 484 278 1697".
  `site/lib/leads.php` keeps the address, on the server, as where notices go.
  Answer pages are `content/answers/*.json`, built by `scripts/build_answers.py`
  on the Insights shell: one address each, the question as the headline, a two
  or three sentence answer first, "Updated <date> · By Michael J. Spatacco", the
  body, its questions (on the page and as FAQPage data), and a close on the
  Contact page. Published: CRM data before selling an RIA, linked from the CRM
  card on Services, and Philadelphia and the Main Line, linked as "Philadelphia"
  in every footer. The first names the founder's past seat, Director of
  Corporate Development at Gladstone Group, in the About page's own words and in
  the page's text only. The AI visibility audit page is published too, linked
  from the audit card on Services. It says the firm ran the audit on itself
  first and what kind of question named it, with no figures from the baseline.
  The Salesforce page (`salesforce-consultant-for-rias.json`) is published too,
  linked beside the first from the CRM card: no licences sold and no vendor pay,
  a new firm said plainly, a retainer for a firm that wants one, and "open
  architecture" as the term for having no stake in which CRM a firm chooses. The
  page names no certification. The retainer is on the Services page too, as a
  line of its terms, with no price. One is still a DRAFT (`"draft": true`): the
  whitepaper's findings. The sitemap lists the firm's sixteen pages and a page
  for each LinkedIn update (a published press release adds itself and `/news/`:
  `tests/pages_test.sh` counts them). A draft is not
  built, linked or listed; nothing is published until the owner approves its
  words, and a published page still needs a way in from Services or the footer,
  since the home page and the menu do not change unasked.
  `site/llms.txt` is kept by hand. It lists every published answer page and the
  Insights page, each by its own title and summary, under Questions answered
  and Insights, and never a draft. `tests/pages_test.sh` reads it against
  `content/answers` and the built Insights page and fails when it is out of
  step, so publishing an answer page, or rewording its title or summary, means
  changing its line there too. Every address in the file has to be a page the
  build makes.
  `tests/answers_test.sh`. A page for a CRM only where the firm has done paid
  work on it, which is Salesforce alone: no Wealthbox or Redtail page. The SEC
  Marketing Rule page waits and must keep the scorer's line: flags for the
  firm's compliance officer, never a violation. The scorer's own answer page is
  parked until its lead capture is finished. The whitepaper's findings go up as
  a page, and the PDF stays gated: "Who Does AI Recommend? The evidence.
  Whitepaper Volume 1", now v1.1 (Q1 2027, 19 pages, 57 sources; same paper id,
  `who-does-ai-recommend-v1`, and the same cover geometry as v1.0). Its findings are a
  draft, `content/answers/who-does-ai-recommend.json`, in the paper's own words
  with each figure in a `stat` block and its source card. The PDF itself is NOT
  in this repository (the repository is public; the paper is to stay on
  request). It is handed out by a gate, which must feel familiar to a visitor
  while being technically ahead. What a visitor meets is the form they know
  (name, work email, firm, on the findings page: a `paper` block, `paper()` in
  `scripts/build_answers.py`); what is new is round it. The paper's cover stands
  beside the form and is made out to them as they type ("Prepared for", their
  name, firm and the date); the copy arrives on the page at once, not by email,
  and carries the same line on its cover, written in the visitor's browser by
  the vendored pdf-lib (`site/js/paper.js`, `stamp`; the library is fetched when
  first needed, and if the line cannot be written the paper is handed over as it
  is); a reader who comes back is known and not asked twice. On a computer it
  downloads by itself and the page stays; a phone is not sent a file unasked, so
  one button hands the ready copy to its share sheet. `site/papers/get.php`
  keeps the lead in `sa-leads/papers.jsonl`, mails the owner the notice, marks
  the browser with a cookie signed by a key it makes for itself
  (`sa-leads/paper-key`; the cookie holds the name and firm, never the email),
  and gives the PDF only to a marked browser, from `sa-papers/<id>.pdf` one
  level above the web root. With no PDF there the request is still kept, the
  notice tells the owner to send it, and the page says it is on its way. The
  stamp's places (`AT` in `paper.js`) and the cover's (`.an-for`) are measured
  off that cover: a new edition's cover needs both checked. The cover picture is
  `site/img/papers/<id>.webp`. A new paper is a line in `PAPERS` in `get.php`,
  its cover and its PDF on the host. `tests/paper_test.sh`; no test opens a
  browser on it: after a change, fill the form in a real one and look at the
  copy's cover. Settled: the BCG citation stays ("The Algorithm Now Makes the
  Shortlist", September 2026; its 23% was checked at the cited address, and the
  report's introduction rounds it to "nearly 25%"), and the years in the
  business read "nearly 20" everywhere. The page stays a draft until the owner
  says launch.
- The FAQ is `site/faq/index.html`: eleven questions, each with its answer in
  view (nothing to press), and the same as FAQPage data. Its answers are the
  owner's, each one approved. "What do you do?" names the four services and then
  going independent, and getting more from the subscriptions and setup a firm
  already pays for; that last point must not be lost. There is no cost question
  on the FAQ. Do not reword an answer unasked. It is not in the menu, which
  stays five: every page's footer links it (`scripts/build_insights.py`), and
  the Contact and Services pages point to it. The Contact form's prompt is three
  questions: "Is there anything pressing? What brought you here? What
  reservations or concerns?" Each paid audit level on the Services page says,
  prominently, that its fee is credited toward a project signed within 30 days.
  Breadcrumbs are data for search engines, not a row on the page: the build
  (`breadcrumbs` in `scripts/build_site.py`) gives every sitemap page but the
  home page a BreadcrumbList (Home, its section, itself) at the end of its
  body, never in a head. `tests/pages_test.sh`.
- The privacy policy is `site/privacy/index.html`, published 2026-11-27; its
  wording is the owner's and is not edited here. Every page's footer links to
  it: `scripts/build_insights.py` adds "Privacy" after LinkedIn to each page
  that signs off with the copyright line, and the six tool pages with footers of
  their own carry it in their markup. Its email address is put together by
  script and never written as a plain `mailto:`. In visible text the site is
  SpataccoAnalytics.com; in an address it stays lowercase.
  The policy describes site analytics, the LinkedIn Insight Tag and a /C QR
  redirect. Site analytics is Cloudflare Web Analytics, switched on in the
  owner's Cloudflare account: Cloudflare adds its beacon
  (`static.cloudflareinsights.com`) to a page it sends to a browser, and not
  to a plain fetch, so curl never shows it (seen 2026-12-16). Nothing in this
  repository loads it, and the policy names Cloudflare for site analytics. The
  /C page is live. The Insight Tag is not installed. When it is installed it
  must be loaded only inside `if (!navigator.globalPrivacyControl) { ... }`,
  because the policy says a browser sending Global Privacy Control does not
  get it; or that line comes out of the policy.
- The business card's QR code reads `HTTPS://SPATACCOANALYTICS.COM/C`, in
  capitals on purpose (a smaller code), and is in print: that address is for
  good. The page is `site/C/index.php`: one white screen on a phone with no site
  menu, the founder's name and title, and its buttons in a set order: Connect on
  LinkedIn (the founder's own profile), Text a Question, Save Contact
  (`/C/mike.vcf`, drawn by `C/vcard.php`, with a picture inside it:
  `C/contact-photo.jpg`, the tab icon's SA on navy, so a phone that saves the
  card shows it beside the name and the texts and not the grey building an
  iPhone draws for a contact with none), Email Me, and Score Your Firm's
  Website (the scorer's folder address with `?src=qr-<source>`). Text a Question
  stands second, under LinkedIn, because texting is how people communicate now.
  It opens the visitor's texting app to 484 278 1697 with "Hi Mike, I have a
  question: " begun (`sms:` with `?&body=`, the form both iPhones and Androids
  read), and is counted as `text`. The number takes and sends texts.
  The Contact page offers the same: on a phone a Text a Question box stands
  in the opening, under the first paragraph (`.text-first`, shown to 700px only,
  since texting has priority on a phone), and the note under the form reads Call
  or text. Last, Other Tools, opens under itself to the NFL Lines Tracker, the
  Resume Parser and All Tools; opening it and each choice is counted (`tools`,
  `lines`, `resume`, `alltools`). `/c` forwards to `/C/`. `?s=<slug>` says which
  printing a scan came from: none is the card, and anything that is not
  lower-case letters, digits and hyphens is kept as "unknown" and never drawn.
  Each scan and each press is one line in `sa-leads/qr-events.jsonl`, off the
  web (`site/lib/qr.php`): when, the source, what happened, the kind of device,
  the site it came from, and a salted hash of the address. The address itself
  is never kept. The page and the recorder are sent `no-store`, and the owner's
  Cloudflare rule bypasses `/C`: a scan that does not reach the page is not
  counted. The record is files like the scorer's, not MySQL, and there is no
  stats page on this site: the counts are read inside the owner's CRM
  (TaccoBox), so `score/feed.php` hands the lines to the CRM with its token
  (`qr` in its answer).
  The third button opens to Book a Call and Email Me: `QR_BOOKING_URL` in
  `C/index.php` is the owner's Microsoft Bookings page (Bookings with me, which
  a visitor opens as a guest with no sign-in), its `@` written `%40` so no
  address is written in the page. The Contact page books at the same address
  in three places: the Book a Call button in the opening (`.talk-first` from
  701px wide, `.text-first` on a phone) and the note under the form. An empty
  `QR_BOOKING_URL` puts Email Me back on its own; change the Contact page with
  it. The email address is put together by script; no plain
  `mailto:` and no tracker of anyone else is on the page. `tests/qr_test.sh`.
- Printed material points at `/score/`, never at the scorer's own address.
  If the scorer moves, change `site/score/index.html`, not the print.
- The scorer wears the site's own look, so it reads as built in house and not
  imported. `site/tools/website-scorer/index.html` uses the shared stylesheet,
  the site's menu (Tools lit) and footer, its navy ground, its two typefaces and
  its cyan-to-purple buttons, and opens on the site's page hero with the blue
  line of the headline on a line of its own. Its own styles are only what no
  other page has (the form, the matches, the results), drawn as the site draws a
  panel: a faint lift off the navy inside a hairline. Nothing on it is a light
  panel, and nothing is dark words on the dark ground:
  `tests/scorer_browser.cjs` looks, in each state (as it opens, the matches, the
  score, the full breakdown), on a desktop and a phone.
  Its opening says how the hundred points are made up, the hundred first and
  the three under it (50 / 30 / 20), drawn in the manner of the logo. The
  figures hang off traces drawn the way the logo draws its own: a hexagon at the
  hundred, 45 degree elbows, round ends, cyan to blue to purple. There are two
  drawings of the one thing, both inline SVG with every measure in rem: from
  1000px the three stand one under another beside the headline (`.sc-trace.v`),
  and under it they stand side by side beneath the hundred (`.sc-trace.h`),
  which keeps the opening short on a phone. Change a row's height or a column's
  width and the drawing's paths must change with it: `tests/scorer_browser.cjs`
  holds that each trace ends at its figure.
  Each of the three is a button, and what it is made of opens on a card: the
  category names and their points, filled by the script from `WEBSITE_CATS` and
  `LINKEDIN_CAT`, so the card and the scoring cannot differ. Names and points
  only: how each is judged is not said on the card, so the method is not given
  away. From 1000px the card stands to the left of the breakdown once the
  pointer has rested 300ms, and a click or a key opens it at once; under 1000px
  it opens in place on a tap. The opening clips what leaves it, so the card is
  placed inside it.
  Its five ratings are: Excellent (85 and up), Strong (70), Adequate (55), Needs
  Work (40), Red Flags (under 40). `getTier`, the legend over the
  form and the PDF say the same five, and the servers keep forty characters of a
  rating so the longest is whole on the record, in the notice and in the CRM.
  The fifth is named once, in the page's `LOWEST_RATING`: `getTier` gives the
  constant, and `scripts/relay_rubric.py` copies its name into the page's two
  legends (between the `lowest-rating` markers), the relay and the ratings line
  of `worker/README.md`. To rename it, change the constant and run that script;
  do not edit a copy. No rating is named a violation (the script refuses one).
  The fifth rating's name is not the Compliance Red Flags category: a site is
  rated Red Flags on points alone, and can be with no flag found, so nothing on
  the page may tie that rating to a compliance finding. The relay has to deploy
  with the page, so a score from the CRM carries the same name as a score from
  the page.
  The website's fifty are five tens, and the fifth is Compliance Red Flags
  (Visual Design and Content & Messaging are 10 each, not 15). What it looks
  for: testimonials and endorsements shown without disclosure, Form CRS and
  disclosures, CRS and ADV II not linking correctly or at all, the year in the
  footer off, and bad, old or stale contact or firm information. Ratings and
  awards, and claims and performance, are not looked for: do not add them
  unasked. `FLAG_KINDS` in the page names the six kinds and which are serious.
  Two are, the two a rule speaks to directly: testimonials with none of the
  disclosures the SEC's marketing rule asks for, and an SEC-registered firm with
  no working Form CRS on its site (a firm that cannot be told to be
  SEC-registered gets `disclosures`, which is not serious: a state-registered
  firm files no Form CRS). A serious flag caps the overall rating at Adequate,
  and the page says so. So `ratingOf` gives a site with a serious flag Adequate
  at most, and the page says so in four places: on the Website card of the
  opening, under the ratings, beside the score before anything is unlocked
  ("Held at Adequate. On points alone this site would rate ..."), and on the
  PDF. A serious flag also brings the category's own number down to 4, the most
  the rubric gives such a site, so the number and the flags cannot disagree.
  A website score opens the site's own pages. The scoring pass brings a page
  reader (web fetch) beside the search, for the website score only: with search
  alone, the first live score after the relay was locked (2026-11-30) said it
  could not open the site's pages. The relay sets the reader's limits (six
  pages, each cut short) whatever the page asks, and the owner's door uses it
  too. The instructions say to write about the firm and its site in the third
  person and never as itself (no "I", no mention of searching or tools); where
  pages could not be read, the summary says so once and that the scores are
  conservative. A chip never ends in a comma: a phrase cut at a word loses its
  trailing punctuation.
  The scorer never calls anything a violation. A flag is a possible red flag,
  read from public pages, for the firm's compliance officer; the card and the
  PDF say so (`FLAG_CAVEAT`), and the instructions tell the search to word each
  one that way and to flag only what it saw. What it wrote about a flag is shown
  as text, never as markup.
  The record and the lead carry the rating given, the rating it was held from
  (`held_from`) and the flags by kind (`lead_held`, `lead_flags` in
  `site/lib/leads.php`), and both notices say them. The relay did not change:
  it knows a score by how its instructions begin and by their length, and both
  held (`tests/worker_test.mjs`, and `tests/scorer_browser.cjs` holds the
  length).
  The results open on the firm: its logo, its website as a link, and a little
  about what it is known for. The scoring pass is asked for them (the firm's
  place, the year it was founded, up to four phrases for what it is known for,
  its logo's address, and the pages it read), and the header shows the logo on a
  white tile, the site as a link, the place and the year, and the phrases as
  chips. It is all discerned from the firm's own site: this public page cannot
  read the owner's CRM, and must not show a visitor what is in it. A firm's
  assets are never shown, a phrase too long is cut at a word, and a logo that
  will not load gives way to the site's icon and then to the firm's initials
  (`showLogo`). The record and the lead keep the profile (`lead_profile`), for
  the CRM.
  Pictures of the site stand at the header's right: the home page in front, the
  same page on a phone, and up to three of the pages the score read (team,
  services, contact, disclosures, on that site only) fanned behind it. The relay
  takes them (`{ shot: { url, view } }`, Cloudflare's Browser Run through the
  Worker's `BROWSER` binding, a JPEG back, kept a week, counted on
  `SHOTS_PER_DAY` and `SHOTS_TOTAL`), one at a time from the moment the address
  is known, with a ten second pause after one really taken because a free
  account is allowed one every ten seconds. A press opens one larger. With them
  the date and the scope share a line, so the header is no taller and the score
  and the call to action stay on the first screen. The score never waits on a
  picture, and a relay with no browser bound answers "not set up": then there
  are no pictures, no empty box, and it is not asked again. They are not in the
  PDF.
  What to do about it comes straight under the score, above the executive
  summary: a prospect is not dragged to the bottom of the page to buy. The
  score's card gave up height for it (`.score-card`), the band (`#next-band`)
  shows locked or not, and at the owner's window both are on the first screen.
  The PDF scorecard is laid out by measure, so it never prints wrong characters
  for its markers, sets words over words or a bar over its own note, drops a
  page's footer or leaves a page nearly empty. In `generatePDF` every block
  knows its height and asks for room before it is drawn, every word goes through
  `pdfText` (the built-in typefaces draw Western European letters only: a curly
  quote or an arrow printed as two wrong characters), and markers are drawn,
  never typed. Its order is the page's: the site's wordmark on its navy, who it
  is for, the score, a held rating, what to do about it with a link, then the
  summary and the reasons, with a foot on every page. `tests/scorer_browser.cjs`
  reads every word, bar and link off the library as it is drawn and fails if a
  word is one the typeface cannot draw, if words are set over words, or if a bar
  runs through a line. When its layout changes, make one and look at it.
  The scorecard reaches the visitor without losing them. On a computer it
  downloads by itself when the results are unlocked, and again on the button,
  and the page stays where it is with a line saying where the file went. On a
  phone a downloaded PDF opens over the page with no way back, so there the
  button hands it to the phone's share sheet (Save to Files, Mail, Messages), or
  opens it in a tab of its own where a phone has none (`deliverPdf`). A phone is
  not sent one unasked: a share sheet needs a press.
  The PDF library is the site's own file, `site/js/vendor/jspdf-4.2.1.umd.min.js`
  (MIT, its licence beside it), fetched when the button is first pressed, not a
  script from another site's server loaded by every visitor. Its version is in
  its name, so a newer one is a new address.
  Its marks are drawn: a globe for a website and LinkedIn's own mark, in
  LinkedIn's blue with white letters, wherever LinkedIn is named with a mark,
  never a briefcase. No emoji stands in for an icon on the form.
  The PDF scorecard is paper and keeps its paper colours: `getTier` and
  `getScoreColor` give those, and `lit()` and `wash()` turn them into what is
  drawn on the page. Change a colour for the page there, not in `getTier`.
  The menu is fixed to the top of the window, so anything the page scrolls to
  carries `scroll-margin-top`.
- The scorer's first screen on a phone ends on the box to type in: one input,
  visible on the first screen, with no reading and scrolling before it. To 560px
  wide the opening paragraph, the ratings bar and the card's heading are left
  out; the three choices are one row of small tiles; and the box and its button
  are on the first screen at 390 by 664. A change that adds height above the box
  has to take as much out.
  The order on a phone is fixed: the headline, on ONE line with both its colours
  (sized to the window so it fits from 320px); "Advisor Presence Index" under it; then one row, the
  breakdown on the left on the desktop's vertical drawing (`.sc-trace.v`) and
  the five ratings (`.sc-tiers`, one a line, centred vertically in the row) to
  its right; then the three tiles; the box; the button. The breakdown is not
  crowded against the other parts. This is the one place the blue part of a
  headline is not on a line of its own, and only to 560px wide. The side-by-side
  drawing (`.sc-trace.h`) is for 561px to 999px only. What a figure is made of
  opens beside the figures, where the ratings stand, whole and inside the
  opening, so the three stay in reach. The opening still clips what leaves it:
  when it was allowed to show past its foot, the page was laid out too wide on a
  phone and cut off at the left edge. The figures do not fade in on a phone,
  because an animated box holds an absolutely placed card inside itself. The
  three tiles never run off a narrow phone (`minmax(0, 1fr)`).
  Website is the choice ticked to begin with, and the tiles run Website,
  LinkedIn, Both: Both runs two scores and costs more, so it is not the default
  and sits at the right.
  There is one box, at every width: what is typed is the website or the firm's
  name, or, with LinkedIn chosen, the LinkedIn page or the firm's name. The old
  LinkedIn field is still in the page, never shown: the script keeps what it
  works out for LinkedIn in it.
  While a firm's name is looked up a bar fills and a line under it says what
  is being done, because even five seconds of dead air loses a visitor, and a
  lookup that fails is asked once more before anyone is told it failed.
  The lookup is told to search directly and to offer a firm whose own domain
  shows in the results. On 2026-12-01 it answered "could not find" for an easy
  firm: run through the relay, the search had returned the firm's own site, but
  the lookup spent its three searches repeating itself in code and then answered
  with an empty list. It has five searches now. To see what a lookup really did,
  send one through the relay and read the blocks that come back; no test does.
  The picture viewer has a close button fixed at its top right, since on a
  phone its bar of buttons could sit under the phone's own bars and leave no way
  out.
  Before the results are unlocked only the home page's picture is clear; the
  others are blurred and do not open, so the full pictures are not given away
  before a visitor leaves any details.
- The scorer's first screen on a desktop holds the whole form and most of its
  context. From 1000px the opening is one short band (the headline and its
  paragraph; the hundred and where it goes; the five ratings beside them,
  `.sc-tiers`, in place of the ratings bar) and the form is one short card under
  it: the three choices on the left, the box and its button on the right, the
  line about a serious red flag under them. The card ends on the first screen at
  1255 by 607 and at 1886 by 910. The card of what a figure is made of is set
  wider and tighter there, since the opening clips what leaves it. A change that
  adds height above the card's foot has to take as much out. The lookup says
  "about half a minute", which is what it measures. `tests/scorer_browser.cjs`.
- A field for a web address takes what people type: `www.` or a bare domain with
  no `https://` is never turned away. `tidyAddress` in
  `site/tools/website-scorer/index.html` makes a typed address whole, and
  `lead_url` in `site/lib/leads.php` reads it the same way. No field asks for
  `https://`, in its hint or in its message.
- A firm's name typed into the scorer is looked up, not turned away. What is
  typed and is not an address goes to the relay as a fifth request (`find`: five
  searches at most, counted against its own `LOOKUPS_PER_DAY`, so finding a firm
  does not use up a score), using the search the scorer already runs, and the
  page shows up to three firms, each with its own site, its place, how sure the
  search is (a word, a number and a bar) and why, with "Yes, score this site"
  and a way out. Nothing is scored until one is chosen, one match is still asked
  about and never assumed, and a directory or a social page is never offered as
  a firm's site. What the search wrote is shown as text, never as markup. When
  the lookup cannot run (the relay not pasted in yet, a daily limit) the visitor
  is asked for the address instead.
  The whole of it works from the keyboard: nobody is made to confirm with a
  mouse. Enter in the website or the LinkedIn field does what the Analyze button
  does, and when the matches come the likeliest one's button has the keyboard,
  so Enter again scores it. While it looks, the line says that choices come
  next, so nobody waits thinking a score has started on a guess.
  `tests/scorer_browser.cjs` opens it with the relay stood in for: no test runs
  a real lookup or a real score.
- How a visitor arrived is kept with what they do. The press address is
  `/presence-index`: it is in print and for good, and forwards (302, marked
  `no-store`, in `site/.htaccess`; `site/presence-index/index.html` forwards
  the same way if the rule is not applied) to
  `/tools/website-scorer/?utm_source=press&utm_medium=release&utm_campaign=presence-index-launch`.
  It is `noindex`, in no sitemap and no menu, and no page links to it. Tag
  values are lower-case letters, digits and hyphens only. The scorer's own
  address does not change.
  `site/js/source.js` (loaded beside `theme.js`, versioned with it) keeps the
  first outside source of a browser session in `sessionStorage`: the tags, the
  referring site's host and the first page. `window.saSource()` answers what a
  form sends: `utm_source`, `utm_medium`, `utm_campaign` (this address's own
  outside tags, else the session's first), `via` (the `utm_source` of a link
  inside this site, never in the tags' place), `referrer` (host only, blank for
  this site) and `landing`. Tags are outside unless the page was reached from
  this site; `/score/` and `/presence-index/` count as outside. The scorer, the
  contact form, the pricing form and the paper form send it (`lead_source` in
  `site/lib/leads.php`), and each notice's "Arrived" line says it.
  Every load of the scorer's page is told once to `site/score/run.php` as kind
  `arrive`, with the run id the first lookup, choice, score and lead of that
  load share, the source, and `ua_type` as `site/lib/qr.php` judges it. It
  mails nobody. Arrivals are kept apart from runs, in
  `sa-leads/scorer-arrivals.jsonl`, with their own count and ceiling
  (`ARRIVE_PER_HOUR`, `ARRIVE_MAX_BYTES`), so page loads cannot use up a
  visitor's run allowance or fill the run record. `site/score/feed.php` hands
  them over as `arrivals`, each line as kept. A second score in one load has a
  new run id that no arrival carries. `tests/arrive_test.sh` and
  `tests/source_browser.cjs` hold all of it.
- The scorer keeps the owner a record of what goes into it, private to the
  owner, which feeds the CRM (the main place for leads); the owner is also
  emailed. The page tells `site/score/run.php` each step (a firm's name looked
  up and the firms offered, the one chosen or none of them, a score that
  finished or did not), and each is a line in `sa-leads/scorer-runs.jsonl`, off
  the web, beside the leads. Steps that share a `run` are one visit to the form,
  and the lead left afterwards carries the same run. No address of the visitor's
  is written down. The record never holds a visitor up and never shows: if it
  cannot be kept, the scorer does everything it did.
  Which presses mail the owner: each score and each unlock. A finished score
  mails a notice with what was typed, the site scored and the score, and the
  lead's own notice follows when a name and email are left. A score from a
  visitor already known sends only the lead's notice, which says both. Score
  notices stop at sixty a day, everyone together; the record is still kept.
  It reaches the CRM through `site/score/feed.php`, which answers only to the
  token in the `SCORER_FEED_TOKEN` secret (written beside the web root by the
  publish, never in this repository) and is not there at all until the secret
  is set. In the CRM it lands in an inbox to approve from: nothing becomes a
  firm or a person there until the owner accepts it. The CRM is another
  repository with rules of its own. `tests/run_test.sh` holds the record, the
  notice and the feed; `tests/scorer_browser.cjs` holds what the page tells it.
- The owner's CRM can score firms through the relay, for example every site in
  a campaign or a segment of one. The scoring runs on this site's relay through
  a door only the CRM can open; a firm is scored once, not once a member; the
  website's 80 points only; batches of 25 to 200; and these scores stay in the
  CRM, apart from the public scorer's record, inbox and notices. So the relay
  has an owner's door (`worker/ria-scorer.js`): the CRM's server sends the
  `OWNER_TOKEN` secret in `X-Owner-Token` and
  `{ "owner": { "score": "https://..." } }`, and the relay does the whole of a
  website score itself and answers with the finished reading (scores, notes,
  flags, total, rating, what it was held from). It is counted on its own
  ceiling (`OWNER_PER_DAY`), never on a visitor's. The relay's rubric is a
  copy of the scorer page's, written by `scripts/relay_rubric.py`: change the
  rubric on the page, run it, and merge: the relay deploys with the new one. The
  button, the queue and where the scores show are the CRM's, in its own
  repository; what it sends and gets back is in `worker/README.md`. The token
  is never in this repository, a pull request or a chat.
- The relay can look at a scored site's pictures. Image and logo quality count
  toward Visual Design: a site must look polished, professional and current,
  and real photographs on the home page do not matter. So Visual Design is read
  from the pictures, not guessed: `{ "look": { "url", "about" } }`
  (`worker/ria-scorer.js`, `lookAsk`, `LOOK_CHECKS`) sends the kept pictures of
  the home page (computer and phone) and, when it was pictured, the same
  firm's About page, with six questions that are the relay's own, and answers
  each (yes, no, full, partly, unseen) with a few words on what showed it. It
  takes no picture and scores nothing: the points are the scorer page's. A
  site not pictured both ways answers `not_ready`. Its own allowance
  (`LOOKS_PER_DAY`). The scorer page asks for it once the reading is back and
  the pictures are in (`lookAt`), and waits a bounded time: with no pictures,
  Visual Design is queued for a hand review and never guessed. The three
  judgment checks (polished, current, the logo's quality) count in three steps,
  kept as long as they are steady; on two firms, four runs each, all six answers
  were the same every run.
- A score is added up from checks, by the page, so that the same firm scored
  twice gets the same name and the same score. Judgment bands ("polished",
  "generic") gave one site 51, 58 and 56 of 80 in three runs, and one firm 49
  and then 64 half an hour apart. So each category is a few things that are on
  the site or are not (`CHECKS` in `site/tools/website-scorer/index.html`: id,
  points, steps, the words a visitor reads), the reading only answers them (yes
  or no; full, partly or no where a check has a middle step), and the page does
  the arithmetic (`tallySite`, `tallyLinkedin`, `flagPoints`). The categories,
  their points and the 50 / 30 / 20 are fixed. The checks are the owner's: no
  points for "real photos", logo quality counted, no penalty for having no
  designations (a designation, an affiliation or the custodian is one check),
  branch offices and a map, LinkedIn followers at 250 and 1,000, a page that
  could be another firm's marked down, generic corporate posts marked down.
  Change a check's meaning in two places: its words in the instructions (or, for
  Visual Design, in the relay's `LOOK_CHECKS`) and its label in `CHECKS`.
  The reading opens the same pages every time (home, team, one advisor's own
  profile where bios live on profile pages, contact, disclosures, writing),
  each once, called directly, never from code (which saw slices of pages and
  opened some twice). It takes the firm's name from the footer's copyright line,
  never from a site builder's credit, and the page drops Inc and LLC from its
  end.
  What could not be seen is never called missing and costs nothing: it goes to a
  hand review with no points lost, and the page never says "could not confirm".
  A category is scored on what was seen; what was not is listed in its note as
  "Queued for a hand review", and a line under the call to action says how many.
  Under half of a site's pages seen is no score at all: the visitor is told the
  pages would not open. LinkedIn hides its posts from a visitor who is not
  signed in, and scaled up that made a page nobody could read 20 of 20. So
  LinkedIn is what was seen out of what was seen (`li_max`), and the whole is
  then out of less than 100 (`/88`). With Both chosen the LinkedIn page read is
  the one the firm's own site links to.
  Measured on six firms, five runs each, 2026-12-01: the website's checks came
  out within 0 to 3 points of 70 on every firm, and the red flags the same in
  every run but one. To measure again, send the page's own requests through the
  relay and compare the answers check by check; no test does, and each run
  spends credits.
  Measured again on the live scorer, 2026-12-03, pictures and LinkedIn
  included: five of the six within 3 points of 80, the rating the same in
  every run for five of six, the name the same in every run. Two things were
  tightened after it: a category stands on its own answers only when at least
  half of its points could be seen, and otherwise takes the rate of the
  categories that do (one firm's pictures were mostly covered, and the one check
  seen had been scaled up to 10 of 10); and the scheduling check and the
  stale-information and disclosures flags say exactly what counts. Still moving:
  checks a site leaves truly unclear (a "schedule a consult" button whose
  destination cannot be told, a slogan in place of a statement of what the firm
  does), and LinkedIn pages that a signed-out reader is shown in some runs and
  not others.
  Every reading in such a measure is counted on the relay's day ceiling
  (`DAILY_TOTAL`, a day by UTC). It is 300, in the relay's defaults and in
  `worker/wrangler.jsonc`: at 150, ninety readings of a measure left visitors
  sixty. A website reading costs about 18 cents and a LinkedIn one about 10
  (measured on 58 readings).
  The owner's door scores with the same checks and the same arithmetic
  (`scripts/relay_rubric.py` copies both into the relay); it looks at no
  pictures, so there Visual Design takes the rate of the rest.
  Still to build: a private master document of each score in the CRM (each
  check's answer, where it was seen, the pictures, what is queued for review).
- The scorer scores a person too (Individual mode). The form opens on a switch,
  A firm or A person's LinkedIn; `?mode=individual` opens it on the person (the
  Tools page's card links so). LinkedIn shows a profile only to a reader who is
  signed in, so nothing is fetched: the visitor gives the PDF LinkedIn makes of
  the profile (Save to PDF), and may add a screenshot of its top and paste its
  recent posts and recommendations. It is scored as a firm is: fixed checks the
  reading only answers (`IND_CHECKS`, the owner's and approved; their wording is
  in `indPrompt`: change one and change the other), added up by the page
  (`tallyIndividual`). Profile 40, Credibility 35, Presence 25. What was not
  given comes off the maximum and is said ("Scored out of 87. Adding ... would
  score 13 more of the 100."), never scaled up. A profile has three serious red
  flags (testimonials, performance claims, promissory language): one holds the
  rating at Adequate, as for a firm, and none is called a violation. The
  capacity chosen (RIA, broker-dealer, dual) is set beside the one the profile
  reads as when they differ; it changes no points. The relay takes it as a sixth
  request (`profile` in `worker/ria-scorer.js`: one PDF, first, up to two
  pictures, no search, the answer in the page's own shape), counted on
  `PROFILES_PER_DAY` (8), and keeps none of it. The owner's record and the lead
  keep the score, the name and address on the profile, the capacity, what was
  given, and the flags BY KIND ALONE: never the profile's words (`lead_flags`,
  `lead_profile` in `site/lib/leads.php`; scope `individual`). The privacy page
  says so, in the owner's words. On a phone the switch is one slim row and what
  it added above the box came out of the gaps: the firm's box and button still
  end on the first screen at 390 by 664. In the light version the browser's own
  list of capacities is dark on white, written out. `tests/scorer_browser.cjs`
  (the relay stood in for), `tests/worker_test.mjs`, `tests/run_test.sh`.
  The answers come back as a LIST, one entry a check (`IND_SCHEMA`), and the
  page turns it into the map it adds up. Asking for a property a check was
  refused by the reading service on the first real run through the live relay
  ("The compiled grammar is too large"): no stubbed test could have seen it.
  After any change to what the reading is asked for, send one made-up profile
  through the real relay. One was, 2026-12-04: read in 15 seconds, all
  thirty-one checks answered, a planted return figure flagged. Measured on one
  real profile PDF the same day (no screenshot, no posts, so out of 68): five
  runs gave 34 to 40 and two ratings. What moved: h_niche, h_contact (a website
  in the About text), a 2003 sales figure flagged as a performance claim, and
  other flags invented from past licences. Their wording was tightened (only the
  Contact block counts; the headline or the About's first two sentences; a
  person's own career results are no performance claim; a past role or licence
  is no flag) and nine more runs gave 42 to 43, the last four identical. One
  profile only: the screenshot and posts checks are still unmeasured on a real
  one.
- The owner's CRM reads resumes through the relay with a token. The CRM's server
  sends the `READER_TOKEN` secret in `X-Reader-Token` (`worker/ria-scorer.js`,
  `admitReader`), and with it a resume read may ask for 16000 tokens and may be
  a scanned PDF; without it the CRM's read is a visitor's and is refused. It is
  the resume read and nothing else, counted on `READER_PER_DAY`. The CRM's side
  (sending the header) is in its own repository; what it sends is in
  `worker/README.md`. The token is never in this repository, a pull request or a
  chat.
- The scorer and the resume parser talk to the `ria-scorer` Cloudflare
  Worker. Its source is `worker/ria-scorer.js`, and it refuses any request
  it does not recognise. Change a tool's instructions, reader, tools or
  sizes and the relay must change with it: `tests/worker_test.mjs` fails
  until it does. The Worker deploys itself when its source changes on `main`,
  so nobody pastes anything into Cloudflare by hand:
  `.github/workflows/relay.yml` runs wrangler with `worker/wrangler.jsonc`,
  which declares the `BROWSER` and `LIMITS` bindings and the compatibility date
  the pictures need, and then asks the running relay a question only the new one
  answers. It needs the `CLOUDFLARE_API_TOKEN` secret and does nothing without
  it. Secrets and limits typed into Cloudflare are left alone. Say "merged" and
  "deployed" separately, and check the relay itself.

## Checks before a push

```
python3 scripts/validate_showcase.py showcase/tools.json
python3 scripts/scale_css.py --check
python3 scripts/theme_css.py --check
python3 scripts/relay_rubric.py --check
python3 scripts/asset_versions.py --check
python3 scripts/build_site.py --site site --out dist
bash tests/remote_deploy_test.sh
bash tests/feed_test.sh
bash tests/lead_test.sh
bash tests/run_test.sh
bash tests/arrive_test.sh
bash tests/qr_test.sh
bash tests/contact_test.sh
bash tests/notice_test.sh
bash tests/bank_test.sh
bash tests/card_test.sh
bash tests/market_test.sh
bash tests/pages_test.sh
bash tests/pricing_test.sh
node tests/worker_test.mjs
bash tests/insights_test.sh
bash tests/films_test.sh
bash tests/answers_test.sh
bash tests/news_test.sh
bash tests/paper_test.sh
for f in site/score/lead.php site/score/run.php site/score/feed.php site/contact/submit.php site/papers/get.php site/lib/leads.php site/services/pricing.php site/C/index.php site/C/log.php site/C/vcard.php site/lib/qr.php site/bank/api.php site/lib/bank.php site/market/feed.php site/lib/market.php; do php -l "$f"; done
```
