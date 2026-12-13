# spataccoanalytics-site

This repository is the single source for spataccoanalytics.com. Read
"Where everything lives" in `README.md` before changing anything: it maps
every piece (site, scorer, `/score/`, lead endpoint, menu, relay) to where it
lives and says which pieces are not in this repo yet.

## Working rules

- The whole project has one working checklist, and it is a saved web page, not
  a file here: https://claude.ai/artifact/DzgjYrorkVyKAD4j5YJ4X8 (private to the
  owner). The owner, 2026-11-28: "We should have a working checklist for this
  project to make sure we're managing overall projects AND their components
  most effectively as a single cohesive overall unit", and, asked where: "here/
  web component that saves and give me note fields to comment upon (share
  screenshot of) components. this is something I use enough that we should
  standardize and note my preference for its use". Each item is a row in its
  `items` collection (`area`: site, scorer, card, search, crm or content;
  `title`; `owner`: mike, site or crm; `status`: todo, doing, waiting or done;
  `detail`; the owner's `note`; `shots`, his screenshots). At the start of work
  read the items with a note or a screenshot (ArtifactData `list`): a note is
  the owner talking. When something lands, set its item done or add one. Never
  overwrite his `note` or `shots`. The same form (a saved page with a note
  field and screenshots on every component) is how he wants any multi-part
  project tracked.
- One branch and one open pull request at a time. Before starting, list open
  pull requests and build on or supersede what is there; do not open a
  parallel one for the same pages.
- Merging to `main` publishes (`.github/workflows/publish.yml`). Nothing is
  live until then, so say "merged" and "live" separately.
- Site copy and pages are edited in `site/` only. Never on the host.
- The home page is short on purpose: five screens (buyers and your data,
  prospects and your website, the three pillars, how we work, contact), each
  sending a visitor on to a page of its own. The owner asked for this after
  the page had grown to seven long sections. Long copy goes on `/approach/`,
  `/about/` or `/services/`, not back onto the home page.
  `tests/pages_test.sh` holds the shape, a word limit, that each pillar links
  to a real service, and that every menu reaches every page.
  It is short in height too (the owner again, in November 2026: "main page
  still too scrolley"): from 1080px wide the first screen, the website screen,
  How We Work and the closing band are laid out side by side (copy on the
  left; figures, steps or the button on the right), and no section is padded
  more than it needs. On a phone everything is one vertical stack, section by
  section: nothing sits side by side there. A change that adds a section or a tall block has to take as
  much height out somewhere else.
  It is navy from top to bottom. The three pillars were its one light section;
  the owner, 2026-11-27: "the one home/page scroll that's weirdly all white in a
  sea of blue", and, shown it in navy and asked: "Yes, make it navy". A pillar
  is the site's panel (a faint lift off the navy inside a hairline), and the
  Insights teaser, when a `practice` post puts one on the page, sits on the navy
  too (`.in-home` in `site/css/insights.css`). Do not put a light section on the
  home page. `tests/hero_browser.cjs` looks for one.
- The site has a light version and a dark one. The owner, 2026-11-27: "Spatacco
  analytics should have a light/dark option and should make mention somewhere of
  my tendency to create both light/dark versions of the sites because it makes a
  difference for different environments. sun/moon. I'd like the sun to have
  sunglasses on and be in the top right corner of the box (can be taking up
  majority of the box but justify top right".
  It opens dark, as it always has, and every rule in this file about navy
  ("navy from top to bottom", "no light section", "nothing is a light panel")
  is about that dark version, which did not change: before and after the
  colours moved to variables the pages were photographed and compared pixel for
  pixel. The switch is one small box fixed in the bottom right corner of the
  window, faint until the pointer or the keyboard reaches it. It stood at the
  end of the menu for an hour, until the owner: "light dark pod too prominent.
  should be hidden(ish) bottom of the screen, not confusing the value prop on
  the top main menu". Do not put it back in the menu. It is drawn by
  `site/js/theme.js`: the sun in sunglasses fills
  most of it from the top right corner, a small moon sits bottom left, and the
  one in use is lit. A press turns the page and the choice is kept
  (`localStorage` `sa_theme`); each page's first line after `<body>` sets it
  before anything is drawn, so nothing flashes. Three drawings of the switch
  were shown to the owner; he kept the first, and the same evening sent a
  pencil sketch of what he meant, which is what is drawn now: the sun is a
  quarter disc set into the top right corner of the box, cut off by its edges,
  sunglasses on, its rays (long and short by turns) fanning down and to the
  left. Dark shows it faint with a small moon lit at the bottom left; light
  shows it lit with no moon.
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
  colours) is written out, not a variable. The menu, the footer, the market
  strip's own colours and a section that was light from the start
  (`.section-light`, on Services) are drawn the same in both: inside them the
  variables hold their first values (`KEEP_DARK`).
  No page mixes the two. A section that was light from the start
  (`.section-light`: the Services pricing, the About page's body, the Insights
  pages, the privacy policy) is navy in the dark version and light in the light
  one. The owner, 2026-11-27, of the white panel on the Services page: "lets
  keep the dark theme dark ... instead of having contrasting/intermittent/random
  panels". Those sections were written for a white ground with the same names
  (`--white` for a card, `--navy` for ink), so in the dark version the names
  turn about inside them (`INSIDE_LIGHT_SECTION_WHEN_DARK` in
  `scripts/theme_css.py`): a card is a lifted navy, the ink is near white. Where
  a rule inside one really means navy or white whichever version (a band, the
  lettering on a cyan button) it reads `--band`, `--band-ink` or `--on-accent`
  with the old name as its fallback. Do not add a panel that stays light in the
  dark version.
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
  The site says so in three places, the owner's choice of where and of three
  wordings: "Every site we build comes in a light version and a dark one. A
  screen in a bright office and a phone at night are different rooms. Try the
  switch at the top of this page." under Website Design on the Services page
  and in the Tools page's first section after the strip, and its first sentence
  in the switch's hover text. Asked, he also kept the first drawing of the
  switch and dark as what a first-time visitor sees.
- The pages grow with the window. The owner, 2026-11-27, with the site at 100%
  beside the same page zoomed to 150%: "the site looks better at 150% size than
  100%, there should be some adjustment. with a target market of 50-80 year olds
  I shouldn't ask people to squint". Shown three sizes, the owner chose to match
  the 150% view. So every size on the main pages, the scorer and the Insights
  pages is in `rem`, and on a page whose `<html>` carries `class="sa-scale"` the
  root font size follows the window: 16px up to a window 1255px wide (the
  owner's own window at 150%, the size the pages were laid out for, so nothing
  there changed), then in step with the window, so a 1920px screen at 100% shows
  what the owner sees at 150%. It stops at 175%, and follows the window's height
  too. `scripts/scale_css.py` holds the rule and the list of files, rewrites a
  px size as rem, and with `--check` fails on one. Write sizes in rem (px / 16),
  or write px and run it. What stays px: 1px and under, and the widths in
  `@media` conditions. A size a script sets has to be in rem too
  (`site/js/ticker.js` does this for its columns and its speed).
  A page not in that list (each tool's own page) does not carry the mark and is
  drawn as it always was, so it is never left with a big menu over small text.
  Convert its styles, then mark it.
  On a phone no text is under 13px (the owner, asked: "Yes, 13px floor"): a font
  size under 13px is written `max(size, var(--tfloor))`, which the script does.
  The one size let under it is the menu's five links on a phone narrower than
  350px, set smaller so they stay on one row. On the Tools page the taller text
  was paid for out of the gaps, so the strip still closes the first screen.
  `tests/scale_browser.cjs` opens every page at the owner's window and the
  owner's screen and holds that it is the same page enlarged, with nothing left
  at its old size, and on three phones that nothing is under 13px.
  Known and accepted: on a big screen the browser's own zoom between 100% and
  150% changes little, because the page already fills the window.
- A card that opens on hover waits for the pointer to rest. The owner,
  2026-11-27: "the hover cards are very sensitive. if i even glance over it (and
  people are likely to) it is BOOM taking up screen space. Someone should have
  to linger on the link for just a split second for it to pop." The market
  strip's cards open after 300ms on a figure (`LINGER` in `site/js/ticker.js`),
  the statistics' source cards after the same (`transition-delay` in
  `site/css/cite.css`). A click, a tap and the keyboard open one at once, and
  it closes as it always did. `tests/ticker_browser.cjs` and
  `tests/hero_browser.cjs` pass a pointer over one (nothing opens) and rest on
  one (it opens).
- The menu reads Services, Approach, Tools, About, Contact, on every page, in
  the posts' shell (`scripts/build_insights.py`) and so on every tool page. The
  owner set that order on 2026-11-26. `tests/pages_test.sh` holds it.
- Headlines. The blue part of a headline is the last thing in it and sits on a
  line of its own, on every page (the owner, 2026-11-26: "as a standard I'd
  like the blue response hero text to be on its own line"). The shared
  stylesheet does it for the inner pages (`.page-hero h1 em`), the home page
  for its own two. There is no exception now. The Tools page's headline was one
  sentence kept on one line ("this one is okay to stay") until the owner asked,
  the same day, for it to put the question ("frame it more of your website can
  do more..... what can/should your website do for you?") and chose, of four:
  "Your website can do more than describe you." in white and "What should it do
  for you?" in blue on its own line.
- Every inner page opens on at least one supporting figure with its source
  (the owner, 2026-11-26: "They should all have at least one supporting
  statistic"), in the same form on each (`.hero-stat` in the shared stylesheet,
  with a source card): Services 62% (Broadridge), Approach 56% (Morningstar),
  Contact 3% (Orion), Tools 72% (Wealthtender). They are the home page's own
  figures and must say what the home page says of them. The About page opened
  on the market strip's deal count until the owner's brief of 2026-12-03
  ("Remove all old About copy, including the DeVoe deal-count stat"): it
  carries no figure now. On the Services and Tools pages a phone shows the
  figure after the services and the tiles, which keep the first screen.
  The line that closes How We Work, on the home page and on the Approach page,
  is the owner's (2026-11-27): "Adoption shouldn't be a battle. It should be a
  non-event." It had read "Adoption isn't a fight. It's a non-event."
  A claim with a number or a "most" in it needs a source or it goes. The
  Approach page said "Adoption dies in week three", which came over with the
  first site's copy and had no source (the owner: "how do i know that? how do
  they know that's true?"). It now reads "A cleanup built on someone else's
  workflow does not stick. We build on the way your team already works.", the
  owner's choice of three, and since 2026-12-13, by his edit on the Salesforce page ("change both to match"): "A cleanup
  built on someone else's template workflow does not stick. We build on top of the way your team already works."
- The About page is the founder's (the owner's brief, 2026-12-03, copy "final.
  Use it verbatim"): the opening, Who We Are, The Founder (his name, title, the
  bio, his line "When I recommend something, it is because I have built it or
  worked with it.", which he changed the same night from "or run it"), Who We
  Serve (nine, in his order), What to Expect (six cards, three
  across, stacked on a phone) and the closing band. The bio's career
  paragraph is the short one: he found the section "a bit verbose. more than a
  page/scroll" (2026-12-04) and, of four ways to shorten it, chose the
  condensed paragraph (Boenning & Scattergood, CFG, Bancroft, Gladstone; the
  step-by-step and two firms left out). Its wording is his and is
  not edited here; no "team" language. His picture is a drawing on white
  (`site/img/mike-spatacco-founder.webp`, `-2x.webp`, `.jpg`, each tag with
  `?v=`), shown whole, never cropped to a circle, on a white card inside a cyan
  line set off from it, in the page's opening from 1000px, at the right of the headline with his name
  and title under it (the owner, of the opening as a headline alone on the
  navy: "first screen of bio on desktop is lifeless", then "move my headshot up
  to occupy space on the right"), where his line stands beside the bio lower
  down; on a phone it is above the bio. The
  card is white in both versions: it is the picture's paper. The file he sent
  was 1000px wide, so the sharper version is 1000, not 1200. The page's
  structured data names him (a Person inside the AboutPage) with that picture,
  which is also its share picture. The line about movie nights ends on a link,
  "See what's on Mike's list", to `/films/`, added the day that page was
  published (2026-12-03).
  Photography is among his interests there (the owner, 2026-12-03: "add
  photography to my personal interests and I will provide a bunch of photos to
  add to a gallery for (see some of mike's pictures) hold off on adding the
  mountains yet, but keep it in case i want to add it"): the sentence reads "on
  the tennis court, on the golf course or behind a camera." The gallery and its
  link, "See some of Mike's pictures", wait on his photos. His mountain
  photographs are not on the site, as a background or otherwise, until he says.
  Its order is hook, the man, then the firm (the owner, 2026-12-04, of the firm's paragraph about CRM and websites
  standing under the headline: "this feels misplaced and wedged in. set the hook, then show them who i am / built by
  someone who has been in your seat... show me...the seats i've been in... THEN transition to the products/offerings").
  So the opening is the headline and, under it, the seats (`.ab-seats`: trader, retirement plans, founding partner,
  M&A, registered, each with where; drawn from his bio, the labels a draft of his to reword), The Founder comes next,
  and Who We Are follows it, opening on the paragraph that stood under the headline.
  The bio's career paragraph came out the same day, since the seats above it say the same (the owner: "cut the
  career paragraph from the bio").
  What to Expect is headed "How an engagement works." (it read "How every engagement works."; the owner, 2026-12-04:
  "remove every").
  `tests/pages_test.sh`.
- The Tools page opens on its tools (the owner, 2026-11-26: "on the tools page
  the meat is too buried. I need tiles or chips that fit with the overall
  scheme to pull to the top (visible on first glance) the tools that meet the
  criteria. Sports Movies Business, etc"). The first cut had five kinds and all
  thirteen tools on the first screen; the owner, the same afternoon, of that on
  a phone: "This is too many categories/tiles/chips And I want the scroll to
  show bottom of first visible screen". So its first section holds three kinds
  (Business, Sports, Movies) and the tiles of the kind chosen only, Business to
  begin with. Every tool is of exactly one kind; a platform that runs privately
  is filed with what it is for (the CRM under Business, the league platform and
  the golf pick'em under Sports). Do not add a fourth kind or an "All".
  A tile goes to its tool, or, for a platform that runs privately, opens what
  it is (its address is still its card lower down, `#built-...`, which is where
  it goes without the script). A tool added to the page needs a tile, and a
  tile needs its tool: `tests/pages_test.sh` fails until they match.
  A tile says what it is. The owner, 2026-11-27, of the Business tools on a
  phone: "RIA digital presence scorecard and Resume parser should be
  bigger/stand alone there as interactive tools or named as interactive versus
  merely descriptive". So a tool a visitor can use now (`tl-live`) has a filled
  badge and says "Interactive: try it now", and a platform described lower down
  (`tl-see`) is quieter and stands under "Built to order". Which one a tile is follows
  from where it leads (`#built-...` is described), and in each kind the tools to
  use come first. Where the kind chosen has four tools or fewer (Business,
  Movies) the tiles are large and the words show, the tools to use the larger;
  a longer list (Sports) keeps the small tiles, told apart by the badge. On a
  phone too short for the large tiles they fall back to the small ones.
  The three are named as categories and the tiles as what they are (the owner,
  2026-11-27, of the first screen: "this needs better / greater definition of
  the three up top are categories and some sort of greater interactive/non
  delineation beyond just the blue logo/icon"). The chips stand under the words
  "Browse by category" and each says how many tools it holds; the tiles stand
  in two named groups, the tools to use under "Interactive" and the platforms
  under "Built to order", whose tiles are in a dashed line.
  The platforms are a level down, and each is a press with a caret. The two
  groups stood side by side from 761px, the platforms' tiles saying "Details"
  with a down arrow and jumping to their cards, until the owner, 2026-11-27, of
  that group: "this ... should be down a level and should have the commonly
  understood (theres text if you click here) carrot". So "Built to order" is
  one slim row under the tools, its name at its left, and a platform's tile
  ends in a caret (`.tl-caret`). Pressed, what it is opens under the row
  (`#tl-more`): its card's heading, two sentences and three figures, "Ask for a
  walkthrough", and "What it does", which goes to the card with its list open.
  The words are read from the card when the tile is pressed, so there is one
  copy of them. One is open at a time; pressed again, or another kind chosen,
  it closes. Opening one may push the strip off the first screen (the visitor
  asked for the text); closed, the strip still closes the first screen with
  every kind chosen, and the row for it was paid for on a short window by
  lowering the small tiles (`min-height` in the two short-window rules, one by
  `max-height` and one by `min-aspect-ratio` for the same window enlarged).
  "What it does" on a card lower down wears the same caret: it was a plus sign.
  On a phone, which has no height to spare, the chips fill the row unlabelled,
  the tools to use lead without a heading and one named line parts them from
  the platforms, which share a row; the same height came out of the gaps. A
  kind with no platform (Movies) shows no second group.
  The scorecard's tile and its card are named as the rest of the site names it,
  Free Website Score, with "The RIA Digital Presence Scorecard" under the name
  (the owner: "RIA digital scorecard should also be clear that this is THE same
  free (and genuinely useful) tool that you see other parts of the site").
  Icons are drawn, not emoji (the owner, the same message: "Icons could be MUCH
  better"): thirteen symbols at the top of `site/tools/index.html`, one a tool,
  used by its tile and by its card lower down. A card the build adds takes its
  icon from `CARD_ICONS` in `scripts/build_site.py`. No emoji stands in for an
  icon on that page.
  That section is as tall as the first screen less the market strip, which comes
  next in the page, so the strip lies along the bottom of the first screen, all
  of it showing (`min-height` in `svh`, the screen as a phone shows it with its
  own bars up; the 2.125rem and 2rem there are the strip's heights, 34px and 32px
  as drawn, and change with them). What the section holds is centred in it, and held where it stands once
  a visitor touches it, so choosing a kind does not move the row just pressed.
  `tests/hero_browser.cjs` opens it at the owner's window (1255 by 607), the
  owner's phone (430 by 744) and the commonest phone (390 by 664); a phone that
  shows less height gets the same screen set tighter (two rules by
  `max-height`), and on the smallest the eight Sports tiles push the strip just
  under. The rules for that section are scoped to it
  (`.tl-hero`), because each tool's own page is built with the same head.
  The figure's source card on that first screen opens up and to the right of
  the figure, over the empty side of the headline, and covers no category and no
  tool (the owner, 2026-11-27, of it opening downward over them: "i'd prefer
  this popup to utilize the dead space rather than cover the tools links"). On a
  phone it opens in place, as on every page.
  Lower down, a platform's card is short (the owner, 2026-11-27: "these cards
  are too verbose and vertically long"): its name, two sentences, three
  figures and "Ask for a walkthrough". What it does, point by point, is behind
  "What it does", closed until pressed. And no section of the Tools page is
  light: Just for fun was a light section of three themed panels (a stadium, a
  cinema, a trading card), and the owner called it "out of keeping with the
  style" and asked that it be "better organized and displayed". It is one grid
  on the navy now, every card the site's panel with the same parts in the same
  order (drawn icon, name, two sentences, "Interactive", "Open"), under the two
  kinds the top of the page names, Sports and Movies, the card evaluator filed
  with Sports. Those rules are scoped to that section (`.fun-band`), because
  each tool's own page is built with the same head and still shows the old
  Sports Desk panel, which is that page's own look.
- The Services page opens on its services (the owner, the same day: "services
  page is all talk and no service options on first screen"). The four sit in
  the first section, beside the headline from 1000px wide and under it on a
  phone, each going to its own part of the page, and all four are on the first
  screen at the owner's own window (1255 by 607: a 1880px screen at 150%) and
  on a phone. Nothing goes between the menu and them, and the headline there
  stays the size it is. Its blue line is "Pick where to start.": the owner did
  not love "Scoped before you commit." and chose this one. What each option
  says beside its name (free, weeks, the hosting price) is read off the page's
  own parts by `tests/pages_test.sh`; `tests/hero_browser.cjs` opens it in a
  browser. A block of links inside a page is a `div`, never a `nav`: the
  shared stylesheet pins every `nav` to the top of the window.
  The audit's free level, Website Score, is the website scorer, and it is not a
  level to choose. It was a radio like the levels beside it, and a tap only
  ticked it; the owner, 2026-11-26: "This should (obviously) link to the web
  scorer". Anything on the site that offers the free score goes to the scorer.
  Its card has two ways, the owner's choice of three ("Maybe an option to
  add/bundle with other services or other option to go to the scorer"): "Score
  my site" is a link whose own edge is laid over the whole card, so a tap
  anywhere opens the scorer, and "Bundle with other services" is a button above
  that edge which puts the score in the plan, or takes it out. A button is
  never put inside a link: that is why the card is a `div` and the link is
  stretched.
  With a project level picked (an audit, a design or a CRM level) it is in the
  plan by itself (the owner: "Add it to the builder. Essentially will be
  auto-checked on all paid engagements"): the card shows ticked, the plan lists
  it first as included and free, and its button only says "Included in your
  plan". A hosting plan alone does not bring it in: asked whether hosting
  counts, the owner answered "Project work only". Its card says it comes with
  every project.
- The logo. The owner, 2026-11-26: "the logo is small and near invisible on the
  site". The menu had shown the logo file whole (`site/img/logo.jpg`: the
  wordmark small in the middle of a white square), 36px tall, which left the
  name about 8px tall. Shown four fixes and asked which, the owner answered "A
  with C where appropriate". So: the menu on every page shows the wordmark
  alone, cut out of its square, lettering white (`site/img/wordmark-on-dark.png`,
  made by `scripts/logo_cutout.py`), 48px tall on a desktop as drawn (3rem: it
  grows with the page) and never under 36px; and both logos go where there is room for both, which is the footer. The two are
  not put side by side in the menu, and `logo.jpg` is never shown directly on a
  dark page.
  In the footer they are apart. They stood together at the left, the SA mark on
  its white tile and then the wordmark, until the owner, 2026-11-27: "take the
  SA mark that's running at the bottom of the page and move it to the right side
  so it's more of a reference rather than competing". The wordmark signs off at
  the left; the mark is the last thing at the right, after the line of text. Up
  to 900px wide the wordmark and the mark share the first row, left and right,
  and the line of text is under them. The SA mark (`site/img/logo-square.png`) stays the picture for the
  browser tab, search and profiles. `tests/pages_test.sh` and
  `tests/logo_browser.cjs` hold all of it.
  The wordmark's tags and the `shared.css` link carry `?v=` and the first eight
  characters of the file's SHA-1, because the host keeps both for a year: change
  `site/css/shared.css` and the link on every page (and in
  `scripts/build_insights.py`) must change with it. `scripts/asset_versions.py`
  writes the current version into every tag for the five shared files
  (`shared.css`, `cite.css`, `insights.css`, `ticker.css`, `ticker.js`, and `theme.js`): run it
  after changing one. `cite.css` and `insights.css` had no version at all until
  November 2026. `tests/pages_test.sh` runs its `--check`.
  Off the site the wordmark leads too (the owner, the same day: "can i make
  sure the new logo is front and center for linkedin / google search, etc?"):
  the share picture every page names (`site/img/social-card.png`, with a `?v=`),
  and the LinkedIn banner and Google cover in `brand/profile/`, all drawn by
  `scripts/brand_images.cjs`. The browser-tab icon is its own drawing: SA in white on a navy tile over the
  cyan-to-purple line (`scripts/favicon.cjs`), every icon tag carrying `?v=`.
  It was the SA mark on white, which at tab size was a pale smudge (the owner,
  2026-11-27: "icon in tab not good either"). Three places stay the SA mark because they are
  small squares where the wordmark cannot be read: the browser-tab icon (as that drawing), the
  logo search engines are given in the home page's structured data (Google
  asks that it look right on white, where white lettering would vanish), and a profile
  picture unless the owner chooses the wordmark square. The profiles are the
  owner's accounts: the files are made here, the owner uploads them.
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
  it: not "check before reuse", and not www to the bare domain either. It was
  found when the owner's own scores were missing from his record ("i only see
  the tests though, not the ones I've tested"): the scorer was
  `/tools/website-scorer.html`, so a browser could go on running a copy from
  before the recorder existed, and on `www` the page opened but its calls to
  `score/run.php` and `score/lead.php` were redirected and dropped. So a page
  people are sent to has a folder address. The scorer is
  `/tools/website-scorer/` (`site/tools/website-scorer/index.html`); its old
  address forwards from `site/.htaccess`, which works because the old file is
  gone and the request reaches Apache. `tests/pages_test.sh` holds that no
  sitemap address ends in `.html` and that nothing published points at the old
  one.
  Every tool's own page has a folder address as well. Nine were still asked
  for by file name (five in `/tools/`, the three NFL tools, and the delisted
  `/unleash/kraken.html`); shown three ways to deal with them (move them, a
  host setting, leave them), the owner, 2026-11-27: "re the decision: A". Each
  is `<name>/index.html` now, the build writes each NFL tool's page to
  `tools/football/<id>/index.html`, and the old addresses forward from
  `site/.htaccess`. `tests/pages_test.sh` holds that no page in the build is
  addressed by file name, and the publish checks on the host that the old
  files are gone.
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
  location serving the old stylesheet, and the owner saw the strip unpinned
  ("ticker not sticking to the right place"). To check a publish: read the
  page, which is never kept, until it names the new address, and only then
  fetch the file and compare its SHA-1 with the tag, several times so that more
  than one location answers. A count of some word in the file proves nothing.
  If a wrong copy is kept anyway, change the file so its address changes; the
  owner can also purge that address in Cloudflare.
  A visitor cannot cause it either: the publish unpacks everything a page
  loads first and the pages last (`scripts/remote_deploy.sh`,
  `tests/remote_deploy_test.sh`), so no page names an address before its file
  is there. Keep that order.
- Every www address is forwarded at Cloudflare, before the host sees it (the owner's redirect rule "www to bare",
  2026-12-10: wildcard `http*://www.spataccoanalytics.com/*` to `https://spataccoanalytics.com/${2}`, 301, query
  kept). The site's own rule forwards pages, but the host hands out a file asked for by name itself, so until then
  www `/index.html`, `/sitemap.xml` and `/robots.txt` answered as live pages, and Google chose www as the home
  page's canonical (the owner's Search Console, 2026-12-08). Checked the day it went in: all three, a page with a
  query and plain http each answer 301 to the bare address. Do not remove the rule. `.github/workflows/www-forward.yml`
  and `worker/www-forward` were the first try with the deploy token and were refused (that token may not edit the
  zone's rules or routes): they are not what forwards, and a Worker named `www-forward` sits in the account bound to
  no route. To check from a session, ask as plain curl or a real browser: the host answers 520 to a script that
  claims to be a browser.
- An NFL tool's page opens on the tool. The owner, 2026-11-28, of the Lines
  Tracker's page, which put a tall headline, the Sports Desk tabs and a bar
  with "Open full screen" above a frame that began below the first screen:
  "the NFL lines tracker is a marquis accomplishment ... the 'click here to
  fullscreen' kinda thing is me dead in the water before i even get the boat
  floating". So where a tool runs live (`scripts/build_site.py`, `.nfl-top`)
  there is no hero: under the menu come one slim line (the tool's name, how to
  use it, a quiet "Own tab" link), the Sports Desk tabs, and the frame, edge to
  edge, filling the rest of the first screen (its height is the screen less
  where it starts, `--nfl-at`, measured by the page). What it does and how it
  is built follow below. Nothing goes between the tabs and the frame, and no
  button stands between a visitor and the tool. A build with no live tools
  still draws the old page with a screenshot. `tests/pages_test.sh` holds the
  order.
  Inside the frame the tool wears the site's colours and leads with its table.
  The owner, the same day, of the Lines Tracker on his phone, light grey and
  green with a summary, an "as of" bar and tiles above the games: "the meat is
  almost a full screen of scrolls down and it could still feel more on-brand".
  The source names its colours as variables, so `live/shim.js` gives them the
  site's navy, cyan and greys (and its light palette for a full-screen reader
  who picks light; inside a tool page it is always navy, like the page round
  it), sets DM Sans, and, framed, reorders the page: the tabs, the week strip,
  the filters and the games first, the season's summary, the "as of" bar and
  the opening words under them. `live/build.mjs` turns the white lettering on
  an accent fill into `--on-accent`, navy on the cyan. Nothing in the source
  is edited; a new block in the source lands after the table until it is
  placed.
  On a phone the Lines Tracker's filter chips are one row to swipe (the owner,
  asked: "put the filter chips on one swipeable row"): wrapped, they took four
  rows and pushed the first game under the first screen. The team picker is
  fixed to the window there, since a row that scrolls cuts off what hangs out
  of it.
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
- How much of the project pricing is locked. The owner, 2026-11-26: "i want
  some lock on pricing but it does currently seem/feel too locked / not
  informative enough. Maybe each visitor gets one unveil (click to unveil) and
  then the second click brings about a contact form (with the two things
  they've checked (and an option to add others)) and they input email there".
  So each project price on `/services/` is a "Click to unveil" button. The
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
- The Insights page opens on the firm's LinkedIn posts, word for word (the
  owner's brief, 2026-12-01: a LinkedIn "Updates" feed, each entry with its
  date, its picture if it has one, the full text and "View on LinkedIn"). They
  are `site/data/posts.json`, newest first, each `{date, title, body, image,
  linkedin_url}`, the body's paragraphs parted by a blank line; pictures go in
  `site/img/posts/`. `scripts/build_insights.py` builds them into the page
  under "Updates", above the articles, so the words are in the page source and
  nothing is fetched to draw them. The brief asked for PHP; asked, the owner
  chose the build ("Built at publish"), and to keep the first article beside
  the first update though they share words ("Keep both"). An update with no
  `linkedin_url` shows no link. A post there with an em dash, a plain email
  address, a link that is not on linkedin.com or a picture outside
  `/img/posts/` does not build. The feed is not in the menu and not on the
  home page. `tests/insights_test.sh`.
- Mike's Movie List is `/films/`: the owner's own progress through the two
  film trackers, for anyone to read and nobody to change (his brief,
  2026-12-03: "X of N watched" with a bar for each tracker, the full list with
  a filter All / Watched / Still to watch, one line of introduction, and a
  link to the tracker "so visitors can start their own list"). The brief
  assumed the trackers saved to a database by email. They do not: each saves
  in the visitor's own browser and nowhere else, and the `tracker-api.php`
  left on the host (not in this repository) answers "Database connection
  failed". Told so and asked, of three, the owner chose "File in the site". So
  each tracker has an "Export my list" button that downloads which films are
  marked watched and nothing else; his two files are kept as
  `content/films/afi-tracker.json` and `content/films/oscar-tracker.json`, and
  `scripts/build_films.py` builds the page from them and from each tracker's
  own list of films. There is no endpoint, no email and no write path. A
  tracker with no file is left off, and with no file at all the page is not
  built. The Best Picture tracker lists 167 films, the 97 winners and beside them contenders and box-office films;
  this page lists and counts the winners only (the owner, 2026-12-04, of "20 of 167": "there are also not 167 best
  pictures. maybe nominees, but surely not best pic. fix"; `only` in `TRACKERS`). Its one line of introduction is his ("Mike's running tally of the
  films he and his family have watched."). His lists went in on 2026-12-03: 44
  of the AFI 100 and 20 of the Best Picture list. He sent the trackers' whole
  backups, which carry his ratings, reviews and the names of people he watched
  with: only the numbers of the films watched were taken from them, and a
  backup itself is never put in this repository. `tests/films_test.sh`.
  A visitor can put a list of their own beside his, with no login (the owner,
  2026-12-03: "Can we make it so people could compare their afi/oscar lists?",
  and what it is for: "a hook on the back end of my founder bio that gets people
  thinking 'hey why don't i have cool tools like this working for myself'").
  "How many have you seen?" (his choice of wording) puts a Seen it button on
  every film; the page then says how many both have seen, how many only he has
  and how many only the visitor has, with three more filters, and a line beside
  it says the tool was built in-house and a firm could have its own (`PITCH` in
  `scripts/build_films.py`: a draft, his to reword). The ticks are kept in the
  visitor's browser under the tracker's own key, so the tracker opens on the
  same list and a list begun there is compared here without a press; a rating
  or a note written in the tracker is never touched. Nothing is sent anywhere.
  The words "Just for fun" are not used anywhere on the site (the owner,
  2026-12-03: "Get rid of the term 'just for fun' everywhere"). The Tools
  page's section is labelled Sports and Movies and this page's tag is Movies.
  Its first screen asks (the owner, 2026-12-03, of the page opening on a
  headline alone on the navy: "that main landing page needs to be more inviting
  and interactive"). A card beside the headline (under it on a phone) puts up
  to ten films of the first list one at a time, six he has seen and four he has
  not, shuffled, with Seen it and Not yet, a running score against his and a
  dot a film; at the end it says how many the visitor has seen, how many he
  has, how many they share, and "See the whole list". Seen it is a tick on the
  visitor's own list, so the lists below are already compared. The card ends on
  the first screen at 1255 by 607 and 390 by 664, and it is one of two choices
  there (the owner, the same hour: "a dual choice of see Mike's list AFI and
  Oscar and a random snapshot (the shown quiz) so user feels the option to look
  around OR engage"): under the headline two tiles, one a list with its count,
  go to that list; the card read "Or try ten at random" until the walkthroughs
  took that line's place (below). Both are whole on
  the first screen at both sizes (a phone leaves out the line of
  introduction to fit it). Its wording is a draft, his to reword.
  The card is also a guided walkthrough (the owner, 2026-12-03: "if someone
  chooses to engage with the movie thing they should have the option to see
  the full sheet or have a guided walkthrough. walkthrough would start on AFI 1
  or most recent oscar best picture (they choose?) again, would show the
  multi-faceted optionality of free tools and their potential for lead
  capture"). The full sheet is the two tiles. The card opens on three choices
  in one row where its label stood: Ten at random (as before, chosen to begin
  with), "AFI, from #1" (the hundred in rank order) and "Best Picture, newest
  first" (the winners, the latest back; `TOUR` in `scripts/build_films.py`,
  with a shorter label each for a phone). A walkthrough shows "7 of 100" and
  Stop here in place of the ten dots and a line along the card's foot for how
  far in; its place is kept in the visitor's browser (`fl-tour-<list>`), so
  the same choice on a later visit picks up where it stopped, and a list
  finished starts again. Stopped or finished, the card gives the score, See
  both lists, and the pitch with "Start a conversation" to the Contact page:
  that link is the whole of the lead capture, and the card holds no form and
  sends nothing (saving by email still waits, below). The row cost height, so
  the label came out and the card's padding came down: it ends on the first
  screen at 1255 by 607, 1886 by 910 and 390 by 664 on every one of the 197
  cards. Its labels and lines are his now: shown them, the owner, 2026-12-03:
  "wording is fine, keep it".
  The card draws on both lists, and of the Best Picture list the winners only
  (the owner, the same day: "quiz should pull from both lists, not just AFI.
  Best picture winner only. (list details about the films on the card(s), Movie
  poster, etc. we are trying to show off competency and skillset here)"). A film
  on both lists is asked once and ticked on both. Each film is shown as what the
  tracker knows of it (`fl-data`, built from the trackers' own lists: year,
  director, three stars, genre, synopsis): a poster DRAWN from those details,
  coloured off the title, beside who made it, who is in it and what it is
  about. The drawn poster is paper: the same in both versions.
  A film's own poster is shown in its place where the site holds one
  (`site/img/films/<tracker>-<id>.webp`, 330px wide, named with its version by
  the build; the drawn one stands until it loads and for a film with none). The
  owner was told the posters are the studios' artwork, that TMDB's free key
  does not cover a firm's site, and that this rests on fair use (small, to
  identify the film, a credit line at the foot of the lists: "Posters belong to their studios and are
  shown to identify each film."), and chose it, 2026-12-03 ("2"). They were
  taken from Wikipedia's film articles, once each, naming the site as the
  requester as its rules ask; a file its servers refuse to a script is left
  drawn, and so is a poster that is wider than tall. A poster is shown whole
  in its frame, never cropped to fill it (the owner, of King Kong's tall poster
  cut off at the foot: "snipped weirdly"). If a studio or anyone
  else asks for one to come down, delete its file: the drawn poster returns.
  The card is spare (the owner, the same day, of the first cut with the list's
  label, the year, the title and the director on the poster and again beside
  it: "card crowded"): the poster carries the year and the title only; beside
  it the title, one line of year and list, the synopsis, then the director and
  the stars on a line each.
  Each card also says whether he has seen the film, under its year (the owner,
  2026-12-03: "ten at random should show whether I have seen it or not"), with
  the list's own cyan tick. The films with no poster keep the drawn one, his
  word the same day ("keep the drawn posters for the rest"): no more are
  fetched unless he sends the files.
  The words keep to the poster's frame (the owner, 2026-12-03, of a card whose
  text ran below the poster and cut a line of names short: "text should not
  overrun the poster frame structure better so it stays within"): the block
  beside the poster is exactly as tall as the poster, the title at its head
  and the credits at its foot (the director, and two of the stars on a desktop),
  the synopsis clamped to what fits, a long title set a size smaller. A change
  to what the card says has to be measured on every film: no line may pass the
  frame's foot. More posters came the same day when he found 73 drawn ones too
  many ("73 is a LOT of blanks"): a film on both lists shares one poster, and
  the ones never matched were asked for by their article's own name, 141 of 197
  in all. What is still drawn is what Wikipedia's servers refuse to a script or
  a poster wider than tall.
  Compared, a row of a list is the film and two marks, his (a cyan tick) and
  the visitor's (a purple circle to tick), under a key that names them. It was
  "Mike: seen" in words and a Seen it button on every row; the owner, of that:
  "optically this is busy and confusing".
  Still to build, on his word: saving a list by email (a sign-in link, no
  password) so it follows a visitor to another device and reaches him as a
  lead. That waits on the mail records, the wording of the email and a line in
  the privacy policy, which is his. `tests/films_browser.cjs`.
- The weekly statistic follows `docs/stat-bank.md`: the next item from the
  private stat bank (`/bank/`), traced to its real source, drawn as a card
  (`scripts/stat_card.cjs`) and written as a post. Nothing from the bank is
  published, on the site or anywhere else, until the owner says so. What is
  in the bank is private: never copy an item, a file or the bank's password
  or token into this repository, a commit or a pull request.
- The market strip is on the tools page. The owner moved it there from the
  home page on 2026-11-26 ("i want the ticker to be on the tools page instead
  of the home page"), and the same day set its place: "lets have the copy lead
  and have the scroll between tools & projects and financial services section.
  when user scrolls down on the tools page the ticker should go with them and
  stay up top pinned to menu". So the opening copy comes first, the strip sits
  between it and the Financial Services section, and once the page is scrolled
  past it the strip stays pinned under the menu (`position: sticky`, its top
  set to the menu's height by `site/js/ticker.js`). The home page does not
  carry it. In `site/tools/index.html` it is the page's own child, between
  those two sections, never inside one: inside a section it would stop being
  pinned when that section scrolled away, and its cards would be cut off. Its
  stylesheet and script tags sit beside it, not in the head or after the
  footer, because the build reuses that page's head, menu and footer for each
  tool's own page.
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
  Refinitiv and republishes them with permission. The owner was told this and
  ruled on 2026-11-25 to keep both on the strip, so do not take them off or
  raise it again. Its weekly gasoline price is its own survey.
  The RIA deal count on it is DeVoe & Company's, typed into `MARKET_DEALS`
  each quarter
  (`docs/stat-bank.md`). It closes the strip: it led it until the owner,
  2026-12-03: "First stat in the markets scroll should be something with an up
  down arrow, not the devoe stat". The strip opens on a market figure. Every card is drawn, not written out. The deal
  count: the count, a bar toward the record, and the year beside the record
  year quarter by quarter, all from numbers in that same place. A market
  figure: its value and change, a line of its recent history, the low, the
  high and the change. The history comes from the same publisher's feed as
  the figure and is kept with it; a chart needs five days of it. The energy figures are asked for
  hourly, because their publisher releases the daily oil prices once a week.
  Its hover cards name the source with a link and end on the owner's line:
  "This tool runs entirely on free public data. Yours could too." That is as
  far as the hover sells: no link and no direct pitch. The owner wants the
  question ("why don't you have tools like this working for you") asked where
  the strip is referenced elsewhere on the site. The host keeps scripts
  and styles for a year, so the strip's two tags in `site/tools/index.html` carry
  `?v=` and the first eight characters of each file's SHA-1.
  `tests/market_test.sh` fails until they match.
- Search: a page's title says what the page sells or does, not its menu name
  ("Services" alone told a search engine nothing). Every page in the sitemap
  has a description of 80 to 160 characters and is not `noindex`; a delisted or
  private page is `noindex` and not in the sitemap. After a merge, the publish
  sends the pages that merge changed to IndexNow (`scripts/indexnow.py`), for
  Bing. Its key is the 32-character `.txt` file in `site/`, public by design:
  do not treat it as a secret or delete it. Google is reached through Search
  Console and the sitemap, which only the owner's account can do.
  An audit on 2026-11-27 found no AI crawler blocked and the basics in place,
  and the owner said go on what needed no decision: `robots.txt` asks no crawl
  delay; About, Tools, Contact, Approach and Insights have titles that say what
  the page does; the Contact page, the scorer and the resume parser carry
  structured data; every tool page with a page of its own has a title, a
  description, its own canonical address and share tags (the hobby tools left the sitemap on 2026-12-11, below).
  The phone number, 484 278 1697, is on the Contact page, in the home page's
  structured data and in `llms.txt` (the owner: "add phone number").
  Structured data is not put in the Tools page's head: each NFL tool's page is
  built with that head and would claim it.
  Still open from that audit: a founder page (the owner will build it), an FAQ
  (he wants one; wording is his to approve), breadcrumbs, and dates in the
  sitemap. Cloudflare keeps `robots.txt`, `sitemap.xml` and `llms.txt` for
  months unless the owner's cache rule bypasses them.
- Being named by AI assistants is a goal of its own (the owner, 2026-12-11, with a baseline: twelve questions put to
  ChatGPT, Perplexity, Copilot and Google AI Mode on Dec 9 and 10 named the firm in 4 of 48 answers, all four asked
  by its name or his; none for a category question; ChatGPT could not find the firm; Google called him "Jr." and
  still at Gladstone, citing gstoneinc.com, Spokeo, Radaris and Bizapedia, not this site). He means to prove it here
  before selling it to clients. What is in place:
  The sitemap is finished by `scripts/sitemap_finish.py`, last in the build: the firm's twelve pages, each with
  `<lastmod>` from the last commit that changed its own source by more than a `?v=`. The film lists, the sports
  tools, the two explainers and the card evaluator (`UNLISTED`) are off it and nothing else: still built, linked,
  with breadcrumbs, and NOT noindex (his ruling: "sitemap removal only. Do not noindex"). IndexNow names only what
  the sitemap lists, so they are no longer sent to Bing either. A shallow checkout writes no dates; the publish
  fetches the whole history and stops if a listed page has none, so a page built from a new kind of source needs
  its source named in `sources()` there.
  He is one person on every page that names him: `https://spataccoanalytics.com/about/#founder`, "Michael J.
  Spatacco", Founder & CEO. The firm's record names him as `founder`, the About page's Person carries that id, and
  an Insights article is his (its `author`, and a byline under its date). No "Jr.", and Gladstone only as a past
  seat in the About page's words, never in structured data.
  No plain email address in structured data or in `llms.txt` (his ruling: "Keep telephone and point to /contact/"):
  the firm's record has the phone and a `contactPoint` to the Contact page.
  The home page says who founded the firm, in view (his brief, 2026-12-12): "Spatacco Analytics was founded in
  2026 by Michael J. Spatacco, Founder & CEO, after nearly 20 years in financial services.", his name linked to
  `/about/`, as a second paragraph of Let's Talk (`.contact-founded`). The band's padding came down to pay for
  part of it; it is still 16px taller at 1255 wide and about 85px on a phone.
  The same day he had it taken out of the Services page's error message too ("or call or text 484 278 1697" now):
  no page, script or text file a visitor is sent spells the address out. `site/lib/leads.php` keeps it, on the
  server, as where notices go.
  Answer pages are `content/answers/*.json`, built by `scripts/build_answers.py` on the Insights shell: one address
  each, the question as the headline, a two or three sentence answer first, "Updated <date> · By Michael J.
  Spatacco", the body, its questions (on the page and as FAQPage data), and a close on the Contact page. Two are
  PUBLISHED (the owner, 2026-12-12, answering the questions put with the copy): CRM data before selling an RIA,
  linked from the CRM card on Services, and Philadelphia and the Main Line, linked as "Philadelphia" in every
  footer. The first names his seat ("can name Gladstone now"): Director of Corporate Development at Gladstone
  Group, the About page's own words, in the page's text only. The AI visibility audit page is published too, linked
  from the audit card on Services. It says the firm ran the audit on itself first and what kind of question named
  it, WITHOUT the 4 of 48 (his choice of three, 2026-12-12: keep the story, drop the number; it can be published
  later beside a better one). The baseline's figures stay off the site until he says. The Salesforce page (`salesforce-consultant-for-rias.json`)
  is published too (2026-12-13, his answers line by line), linked beside the first from the CRM card: no licences sold
  and no vendor pay, a new firm said plainly, a retainer for a firm that wants one ("if they want to pay me a retainer
  to hang around and fix little things I am willing"), and "open architecture" for having no stake in which CRM a firm
  chooses, his term. It names no certification: he holds none yet. The retainer is on the Services page too, as a line of its terms (his word, 2026-12-13:
  "add retainer on services"), with no price. One is still a DRAFT (`"draft": true`): the
  whitepaper's findings. The sitemap lists sixteen pages now. A draft is not built, linked or listed; nothing is published until he approves
  its words ("send me the copy for approval before publishing"), and a published page still needs a way in from
  Services or the footer, since the home page and the menu do not change unasked. `tests/answers_test.sh`. A page for a CRM
  only where he has done paid work on it, which is Salesforce alone (his answer, 2026-12-11: "only salesforce for
  paid work"): no Wealthbox or Redtail page. The SEC Marketing Rule page waits and must keep the scorer's line: flags
  for the firm's compliance officer, never a violation. The scorer's own page is parked until his lead capture is
  finished (the hold of 2026-12-04 stands). The whitepaper's findings go up as a page, the PDF may stay gated:
  "Who Does AI Recommend? The evidence. Whitepaper Volume 1" (his, December 2026, 16 pages, 51 sources) came on
  2026-12-11, and its findings are a fourth draft, `content/answers/who-does-ai-recommend.json`, in his paper's own
  words with each figure in a `stat` block and its source card. The PDF itself is NOT in this repository (it is
  public; the paper is to stay on request). It is handed out by a gate (the owner, 2026-12-11: "build gate (remember
  this all has to be mind blowingly tech-forward while still feeling and operating the same way(s) they are
  accustomed to"). What a visitor meets is the form they know (name, work email, firm, on the findings page: a `paper`
  block, `paper()` in `scripts/build_answers.py`); what is new is round it. The paper's cover stands beside the form
  and is made out to them as they type ("Prepared for", their name, firm and the date); the copy arrives on the page
  at once, not by email, and carries the same line on its cover, written in the visitor's browser by the vendored
  pdf-lib (`site/js/paper.js`, `stamp`; the library is fetched when first needed, and if the line cannot be written
  the paper is handed over as it is); a reader who comes back is known and not asked twice. On a computer it
  downloads by itself and the page stays; a phone is not sent a file unasked, so one button hands the ready copy to
  its share sheet. `site/papers/get.php` keeps the lead in `sa-leads/papers.jsonl`, mails the owner the notice, marks
  the browser with a cookie signed by a key it makes for itself (`sa-leads/paper-key`; the cookie holds the name and
  firm, never the email), and gives the PDF only to a marked browser, from `sa-papers/<id>.pdf` one level above the
  web root. With no PDF there the request is still kept, the notice tells the owner to send it, and the page says it
  is on its way. The stamp's places (`AT` in `paper.js`) and the cover's (`.an-for`) are measured off that cover:
  a new edition's cover needs both checked. The cover picture is `site/img/papers/<id>.webp`. A new paper is a line
  in `PAPERS` in `get.php`, its cover and its PDF on the host. `tests/paper_test.sh`; no test opens a browser on it:
  after a change, fill the form in a real one and look at the copy's cover. Open before it is published: the BCG citation (a search found its 23% under BCG's retail
  banking report of December 2026, not under the title the paper gives), and his years in the business, which the
  paper puts at "more than 17" and the About page at "nearly 20".
- The FAQ is `site/faq/index.html` (the owner, 2026-12-03: "finish the FAQ page
  and breadcrumbs"): eleven questions, each with its answer in view (nothing to
  press), and the same as FAQPage data. Its answers are his: he marked up a
  printed draft on 2026-12-01, approved the rewrites of seven, and chose the
  rest by multiple choice. "What do you do?" names the four services and then
  his line: going independent, and getting more from the subscriptions and
  setup a firm already pays for ("can't be lost either"). There is no cost
  question: he is reviewing what each service costs him against its price
  first. Do not reword an answer unasked. It is not in the menu, which stays
  five: every page's footer links it (`scripts/build_insights.py`), and the
  Contact and Services pages point to it. The three questions he wrote in to
  add ("Is there anything pressing? What brought you here? What reservations or
  concerns?") are the Contact form's prompt, his choice. Each paid audit level
  on the Services page says its fee is credited toward a project signed within
  30 days (he found the credit not prominent enough).
  Breadcrumbs are data for search engines, not a row on the page: the build
  (`breadcrumbs` in `scripts/build_site.py`) gives every sitemap page but the
  home page a BreadcrumbList (Home, its section, itself) at the end of its
  body, never in a head. `tests/pages_test.sh`.
- The privacy policy is `site/privacy/index.html`, published 2026-11-27 from
  the owner's draft; its wording is his and is not edited here. Every page's
  footer links to it: `scripts/build_insights.py` adds "Privacy" after LinkedIn
  to each page that signs off with the copyright line, and the six tool pages
  with footers of their own carry it in their markup. Its email address is put
  together by script and never written as a plain `mailto:`. In visible text
  the site is SpataccoAnalytics.com; in an address it stays lowercase.
  The policy describes site analytics, the LinkedIn Insight Tag and a /C QR
  redirect that are not installed yet. When the Insight Tag is installed it
  must be loaded only inside `if (!navigator.globalPrivacyControl) { ... }`,
  because the policy says a browser sending Global Privacy Control does not
  get it; or that line comes out of the policy.
- The business card's QR code reads `HTTPS://SPATACCOANALYTICS.COM/C`, in
  capitals on purpose (a smaller code), and is in print: that address is for
  good. The page is `site/C/index.php` (the owner's brief, 2026-11-27): one
  white screen on a phone with no site menu, his name and title, and its
  buttons in his order: Connect on LinkedIn (his own profile), Save Contact
  (`/C/mike.vcf`, drawn by `C/vcard.php`, with his picture inside it:
  `C/contact-photo.jpg`, the tab icon's SA on navy, so a phone that saves the
  card shows it beside his name and his texts and not the grey building an
  iPhone draws for a contact with none), Email Me, and Score Your Firm's
  Website (the scorer's folder address with `?src=qr-<source>`). Text a Question stands
  second, under LinkedIn (the owner, 2026-11-28: "a text a question option,
  where someone can hit me via text and i text them back ... that's where
  people communicate these days"; asked where: "put it second"). It opens the
  visitor's texting app to 484 278 1697 with "Hi Mike, I have a question: "
  begun (`sms:` with `?&body=`, the form both iPhones and Androids read), and
  is counted as `text`. The owner tested that the number takes and sends texts.
  The Contact page offers the same: on a phone a Text a Question box stands
  in the opening, under the first paragraph (`.text-first`, shown to 700px only, his "higher
  preference / priority for on phone"), and the note under the form reads Call
  or text. Last, Other
  Tools, opens under itself to the NFL Lines Tracker, the Resume Parser and All
  Tools (the owner, 2026-11-28, after trying the page on his phone: "it might be
  cool to have 'other tools' on there and send to the tools page or even
  clamshell open to the full tool menu"); opening it and each choice is counted
  (`tools`, `lines`, `resume`, `alltools`). `/c` forwards
  to `/C/`. `?s=<slug>` says which printing a scan came from: none is the card,
  and anything that is not lower-case letters, digits and hyphens is kept as
  "unknown" and never drawn.
  Each scan and each press is one line in `sa-leads/qr-events.jsonl`, off the
  web (`site/lib/qr.php`): when, the source, what happened, the kind of device,
  the site it came from, and a salted hash of the address. The address itself
  is never kept. The page and the recorder are sent `no-store`, and the owner's
  Cloudflare rule bypasses `/C`: a scan that does not reach the page is not
  counted. The brief asked for MySQL and a stats page behind a login; asked,
  the owner chose files like the scorer's and to see the counts inside
  TaccoBox, so `score/feed.php` hands the lines to the CRM with its token
  (`qr` in its answer) and there is no stats page on this site.
  "Book a Call" is not on the page yet: set `QR_BOOKING_URL` in `C/index.php`
  to the owner's Microsoft Bookings address and the third button opens to Book
  a Call and Email Me. The email address is put together by script; no plain
  `mailto:` and no tracker of anyone else is on the page. `tests/qr_test.sh`.
- Printed material points at `/score/`, never at the scorer's own address.
  If the scorer moves, change `site/score/index.html`, not the print.
- The scorer wears the site's own look. The owner, 2026-11-27: "scorer has a
  bland SA logo and all white screen (like the one home/page scroll that's
  weirdly all white in a sea of blue). it contrasts with the style and feel of
  the site overall and feels imported, rather than in house. match the visual
  style of the scorer to the overall site". So `site/tools/website-scorer/index.html`
  uses the shared stylesheet, the site's menu (Tools lit) and footer, its navy
  ground, its two typefaces and its cyan-to-purple buttons, and opens on the
  site's page hero with the blue line of the headline on a line of its own.
  Its own styles are only what no other page has (the form, the matches, the
  results), drawn as the site draws a panel: a faint lift off the navy inside a
  hairline. Nothing on it is a light panel, and nothing is dark words on the
  dark ground: `tests/scorer_browser.cjs` looks, in each state (as it opens, the
  matches, the score, the full breakdown), on a desktop and a phone.
  Its opening says how the hundred points are made up, the hundred first and
  the three under it (the owner, 2026-11-27: "this 100 breakdown should have 100
  at the top and trickle down to the breakdown 50 / 30 / 20 with a look more
  like the logo"). The figures hang off traces drawn the way the logo draws its
  own: a hexagon at the hundred, 45 degree elbows, round ends, cyan to blue to
  purple. There are two drawings of the one thing, both inline SVG with every
  measure in rem: from 1000px the three stand one under another beside the
  headline (`.sc-trace.v`), and under it they stand side by side beneath the
  hundred (`.sc-trace.h`), which keeps the opening short on a phone. Change a
  row's height or a column's width and the drawing's paths must change with it:
  `tests/scorer_browser.cjs` holds that each trace ends at its figure.
  Each of the three is a button, and what it is made of opens on a card (the
  owner, the same day: "if there is a more granular underpinning to the
  components I wouldn't mind them being shown on a hover (without giving the
  secret sauce away)"): the category names and their points, filled by the
  script from `WEBSITE_CATS` and `LINKEDIN_CAT`, so the card and the scoring
  cannot differ. Names and points only: how each is judged is not said on the
  card. From 1000px the card stands to the left of the breakdown once the
  pointer has rested 300ms, and a click or a key opens it at once; under 1000px
  it opens in place on a tap. The opening clips what leaves it, so the card is
  placed inside it.
  Its five ratings are the owner's names (2026-11-27: "I don't love the category
  titles Distinction ...Poor"): Excellent (85 and up), Strong (70), Adequate
  (55), Needs Work (40), Red Flags and Violations (under 40). `getTier`, the
  legend over the form and the PDF say the same five, and the servers keep forty
  characters of a rating so the longest is whole on the record, in the notice
  and in the CRM.
  The website's fifty are five tens, and the fifth is Compliance Red Flags (the
  owner, 2026-11-27, of the breakdown's card: "this should have compliance red
  flags (or something like it in the scoring rubric)"; asked how it should
  count, he chose a fifth category worth 10 under that name, so Visual Design
  and Content & Messaging came down from 15 to 10). What it looks for is his
  list: testimonials and endorsements shown without disclosure, Form CRS and
  disclosures, "CRS and ADV II not linking correctly or at all", "Year in the
  footer off", "Bad / old / stale contact or firm info". Ratings and awards, and
  claims and performance, were offered and not chosen: do not add them unasked.
  `FLAG_KINDS` in the page names the six kinds and which are serious. Two are,
  the two a rule speaks to directly: testimonials with none of the disclosures
  the SEC's marketing rule asks for, and an SEC-registered firm with no working
  Form CRS on its site (a firm that cannot be told to be SEC-registered gets
  `disclosures`, which is not serious: a state-registered firm files no Form
  CRS). Asked whether a serious flag should hold the overall rating down by
  itself, the owner: "Yes Cap at adequate, and tell as much". So `ratingOf`
  gives a site with a serious flag Adequate at most, and the page says so in
  four places: on the Website card of the opening, under the ratings, beside
  the score before anything is unlocked ("Held at Adequate. On points alone
  this site would rate ..."), and on the PDF. A serious flag also brings the
  category's own number down to 4, the most the rubric gives such a site, so
  the number and the flags cannot disagree.
  A website score opens the site's own pages. The first live score of a real
  firm after the relay was locked (2026-11-30) said in its summary "I could
  not open the site's pages directly, so on-site observations are limited":
  the scoring pass had web search and nothing to read a page with. It now
  brings a page reader (web fetch) beside the search, for the website score
  only; the relay sets its limits (six pages, each cut short) whatever the
  page asks, and the owner's door uses it too. The instructions say to write
  about the firm and its site in the third person and never as itself (no
  "I", no mention of searching or tools); where pages could not be read, the
  summary says so once and that the scores are conservative. A chip never
  ends in a comma: a phrase cut at a word loses its trailing punctuation.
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
  The results open on the firm. The owner, 2026-11-27: "assessment results
  should show firm logo, website should be a link, some small info about
  discerned (or taken from Taccobox CRM's known info about the firm) qualities
  and specialties the firm holds". The scoring pass is asked for them (the
  firm's place, the year it was founded, up to four phrases for what it is
  known for, its logo's address, and the pages it read), and the header shows
  the logo on a white tile, the site as a link, the place and the year, and the
  phrases as chips. It is all discerned from the firm's own site: this public
  page cannot read the owner's CRM, and must not show a visitor what is in it.
  A firm's assets are never shown, a phrase too long is cut at a word, and a
  logo that will not load gives way to the site's icon and then to the firm's
  initials (`showLogo`). The record and the lead keep the profile
  (`lead_profile`), for the CRM.
  Pictures of the site stand at the header's right (the owner, 2026-11-28: "I
  am not seeing the (desired) screenshot of main page and the cards around
  it"): the home page in front, the same page on a phone, and up to three of
  the pages the score read (team, services, contact, disclosures, on that
  site only) fanned behind it. The relay takes them (`{ shot: { url, view } }`,
  Cloudflare's Browser Run through the Worker's `BROWSER` binding, a JPEG
  back, kept a week, counted on `SHOTS_PER_DAY` and `SHOTS_TOTAL`), one at a
  time from the moment the address is known, with a ten second pause after one
  really taken because a free account is allowed one every ten seconds. A
  press opens one larger. With them the date and the scope share a line, so
  the header is no taller and the score and the call to action stay on the
  first screen. The score never waits on a picture, and a relay with no
  browser bound answers "not set up": then there are no pictures, no empty
  box, and it is not asked again. They are not in the PDF.
  What to do about it comes straight under the score. It was the last thing on
  the page; the owner: "the what to do about it and call to action are too low.
  prospect shouldn't be dragged to the bottom of the page to buy if they like
  what they see ... put it above exec summary and beneath scorer". The score's
  card gave up height for it (`.score-card`), the band (`#next-band`) shows
  locked or not, and at the owner's window both are on the first screen.
  The PDF scorecard is laid out by measure. The owner, of the first one: "the
  PDF output from the scorer SUCKS" (it printed wrong characters for its
  markers, set its label over the firm's name and each bar over its own note,
  had no footer on its first page and left a second page nearly empty). In
  `generatePDF` every block knows its height and asks for room before it is
  drawn, every word goes through `pdfText` (the built-in typefaces draw Western
  European letters only: a curly quote or an arrow printed as two wrong
  characters), and markers are drawn, never typed. Its order is the page's: the
  site's wordmark on its navy, who it is for, the score, a held rating, what to
  do about it with a link, then the summary and the reasons, with a foot on
  every page. `tests/scorer_browser.cjs` reads every word, bar and link off the
  library as it is drawn and fails if a word is one the typeface cannot draw,
  if words are set over words, or if a bar runs through a line. When its layout
  changes, make one and look at it.
  The scorecard reaches the visitor without losing them (the owner, 2026-11-28:
  "it should auto download the pdf and offer them chance to save. return to
  site ... currently lost"). On a computer it downloads by itself when the
  results are unlocked, and again on the button, and the page stays where it
  is with a line saying where the file went. On a phone a downloaded PDF used
  to open over the page with no way back, so there the button hands it to the
  phone's share sheet (Save to Files, Mail, Messages), or opens it in a tab of
  its own where a phone has none (`deliverPdf`). A phone is not sent one
  unasked: a share sheet needs a press.
  The PDF library is the site's own file, `site/js/vendor/jspdf-4.2.1.umd.min.js`
  (MIT, its licence beside it), fetched when the button is first pressed. It was
  a script from another site's server in the page's head, loaded by every
  visitor. Its version is in its name, so a newer one is a new address.
  Its marks are drawn: a globe for a website and LinkedIn's own mark, in
  LinkedIn's blue with white letters, wherever LinkedIn is named with a mark
  (the owner: "use the Linkedin Logo on the page where appropriate instead of a
  briefcase"). No emoji stands in for an icon on the form.
  The PDF scorecard is paper and keeps its paper colours: `getTier` and
  `getScoreColor` give those, and `lit()` and `wash()` turn them into what is
  drawn on the page. Change a colour for the page there, not in `getTier`.
  The menu is fixed to the top of the window, so anything the page scrolls to
  carries `scroll-margin-top`.
- The scorer's first screen on a phone ends on the box to type in. The owner,
  2026-12-01, of the scorer on his phone: "it needs to be truncated
  vertically. score tiers are taking up WAY too much space and could be snuck
  in on the right of the 100 score and breakdown. web / linkedin / both should
  be three smaller tiles in a single row. bottom of first screen should be the
  input line inviting people to type, currently it's read scroll, read scroll,
  confusing double input. Single input. VISIBLE on first screen". So to 560px
  wide the opening paragraph, the ratings bar and the card's heading are left
  out; the three choices are one row of small tiles; and the box and its
  button are on the first screen at 390 by 664. A change that adds height
  above the box has to take as much out.
  The ratings first stood in three lines beside the hundred, over the traces.
  The owner, the same day: "single page mobile is MUCH better, but the score
  breakdown is too tight to the left components. can tighten the hero text up
  a bit and steal vertical space that way. and then use the right side for
  the breakdown rather than crowding the other parts". The first cut put the
  breakdown down the right and the ratings under the headline; the owner sent
  it back marked up ("I had envisioned it differently than you"): the
  headline across the top, and under it the breakdown on the left with the
  ratings to its right. That is how it stands on a phone: the headline, then
  one row, the breakdown on the desktop's vertical drawing (`.sc-trace.v`)
  and the five ratings (`.sc-tiers`, one a line) beside it. The side-by-side
  drawing (`.sc-trace.h`) is for 561px to 999px only now. What a figure is
  made of opens beside the figures, where the ratings stand, whole and inside
  the opening, so the three stay in reach. The opening still clips what
  leaves it: the first cut let it show past its foot, and on the owner's
  phone the page was laid out too wide and cut off at the left edge. The
  figures do not fade in on a phone, because an animated box holds an
  absolutely placed card inside itself.
  The order was then set by the owner line by line (2026-12-01): "see how
  your digital presence actually stacks up (keep colors but make it one
  line!) / Free Website Score / 100/breakdown left, 85+ on right (centered
  vertically in their row) / 3 tiles as is / entry / button". So on a phone
  the headline leads, on ONE line with both its colours (sized to the window
  so it fits from 320px), "Free Website Score" stands under it, and the rest
  follows. This is the one place the blue part of a headline is not on a
  line of its own, by his word, and only to 560px wide. The three tiles never
  run off a narrow phone (`minmax(0, 1fr)`).
  Website is the choice ticked to begin with, and the tiles run Website,
  LinkedIn, Both ("if a site and linkedin cost more than we should just
  default to site and put the both tile out on the right"): Both runs two
  scores.
  There is one box, at every width ("there doesn't need to be two input bars,
  just apply the text to whatever option has been selected"): what is typed is
  the website or the firm's name, or, with LinkedIn chosen, the LinkedIn page
  or the firm's name. The old LinkedIn field is still in the page, never
  shown: the script keeps what it works out for LinkedIn in it.
  While a firm's name is looked up a bar fills and a line under it says what
  is being done ("15 seconds (hell 5 seconds) of dead air is game over"), and
  a lookup that fails is asked once more before anyone is told it failed.
  The lookup is told to search directly and to offer a firm whose own domain
  shows in the results. On 2026-12-01 it answered "could not find" for a firm
  the owner called an easy one: run through the relay, the search had
  returned the firm's own site, but the lookup spent its three searches
  repeating itself in code and then answered with an empty list. It has five
  searches now. To see what a lookup really did, send one through the relay
  and read the blocks that come back; no test does.
  The picture viewer has a close button fixed at its top right, since on a
  phone its bar of buttons could sit under the phone's own bars ("has no exit
  path and gets stuck").
  Before the results are unlocked only the home page's picture is clear; the
  others are blurred and do not open (a test user "was able to see full
  pictures in deck without divulging ANY info").
- The scorer's first screen on a desktop holds the whole form. The owner,
  2026-12-03, of the scorer on his own wide screen, where the opening and the
  ratings bar filled the window: "wider screen needs some sort of similar
  visual reboot where the input form (and most/all of its context) are visible
  on the first screen". So from 1000px the opening is one short band (the
  headline and its paragraph; the hundred and where it goes; the five ratings
  beside them, `.sc-tiers`, in place of the ratings bar) and the form is one
  short card under it: the three choices on the left, the box and its button
  on the right, the line about a serious red flag under them. The card ends on
  the first screen at 1255 by 607 and at his 1886 by 910. The card of what a
  figure is made of is set wider and tighter there, since the opening clips
  what leaves it. A change that adds height above the card's foot has to take
  as much out. The lookup says "about half a minute" (it said 15 seconds; he
  timed it nearer 30). `tests/scorer_browser.cjs`.
- A field for a web address takes what people type. The owner, after the scorer
  turned away `www.` and a domain with no `https://`: "This cannot require https
  etc. too rigid". `tidyAddress` in `site/tools/website-scorer/index.html` makes a
  typed address whole, and `lead_url` in `site/lib/leads.php` reads it the same
  way. No field asks for `https://`, in its hint or in its message.
- A firm's name typed into the scorer is looked up, not turned away. The owner,
  2026-11-26: "Can we soften the website score input matching a bit? If i type
  a firm name (and not website (not https not even www)) could it offer user
  option of 'is this the right one?' With logic (and shown/listed confidence
  per card shown)". Asked where the matches should come from, the owner chose
  the search the scorer already runs. So what is typed and is not an address
  goes to the relay as a fifth request (`find`: five searches at most, counted
  against its own `LOOKUPS_PER_DAY`, so finding a firm does not use up a
  score), and the page shows up to three firms, each with its own site, its
  place, how sure the search is (a word, a number and a bar) and why, with
  "Yes, score this site" and a way out. Nothing is scored until one is chosen,
  one match is still asked about and never assumed, and a directory or a social
  page is never offered as a firm's site. What the search wrote is shown as
  text, never as markup. When the lookup cannot run (the relay not pasted in
  yet, a daily limit) the visitor is asked for the address instead.
  The whole of it works from the keyboard. The owner, 2026-11-27: "when i type
  a firm in and hit enter nothing happens. I shouldn't ask people to click
  confirm with mouse if they prefer keyboard entry". Enter in the website or
  the LinkedIn field does what the Analyze button does, and when the matches
  come the likeliest one's button has the keyboard, so Enter again scores it.
  While it looks, the line says that choices come next (the owner, the same
  day: "looking for ... and will give you options to choose from"), so nobody
  waits thinking a score has started on a guess.
  `tests/scorer_browser.cjs` opens it with the relay stood in for: no test runs
  a real lookup or a real score.
- The scorer keeps the owner a record of what goes into it. The owner,
  2026-11-27: "the scorer should also keep a record for me and only me to see
  what has gone into the mechanism. This should feed into the Taccobox CRM in
  some fashion as well, that will be the best/main spot for the leads and flow
  that comes through the system. Though I absolutely want to maintain getting
  an email when someone hits the button(s)". So the page tells
  `site/score/run.php` each step (a firm's name looked up and the firms
  offered, the one chosen or none of them, a score that finished or did not),
  and each is a line in `sa-leads/scorer-runs.jsonl`, off the web, beside the
  leads. Steps that share a `run` are one visit to the form, and the lead left
  afterwards carries the same run. No address of the visitor's is written down.
  The record never holds a visitor up and never shows: if it cannot be kept,
  the scorer does everything it did.
  Which presses mail the owner (asked, of four: "Each score + each unlock"): a
  finished score mails a notice with what was typed, the site scored and the
  score, and the lead's own notice follows when a name and email are left. A
  score from a visitor already known sends only the lead's notice, which says
  both. Score notices stop at sixty a day, everyone together; the record is
  still kept.
  It reaches the CRM through `site/score/feed.php`, which answers only to the
  token in the `SCORER_FEED_TOKEN` secret (written beside the web root by the
  publish, never in this repository) and is not there at all until the secret
  is set. In the CRM it lands in an inbox the owner approves from (asked:
  "Scorer inbox to approve"): nothing becomes a firm or a person there until
  the owner accepts it. The CRM is another repository with rules of its own.
  `tests/run_test.sh` holds the record, the notice and the feed;
  `tests/scorer_browser.cjs` holds what the page tells it.
- The owner scores firms for himself from his CRM. The owner, 2026-11-28: "i
  need/want a way to run firms through the scorer for myself / for my own
  benefit ... a button to score all sites in a particular campaign (or
  sub-segment of campaign)". Asked, he chose: the scoring runs on this site's
  relay through a door only his CRM can open; a firm is scored once, not once
  a member; the website's 80 points only; batches of 25 to 200; and these
  scores stay in the CRM, apart from the public scorer's record, inbox and
  notices. So the relay has an owner's door (`worker/ria-scorer.js`): the CRM's
  server sends the `OWNER_TOKEN` secret in `X-Owner-Token` and
  `{ "owner": { "score": "https://..." } }`, and the relay does the whole of a
  website score itself and answers with the finished reading (scores, notes,
  flags, total, rating, what it was held from). It is counted on its own
  ceiling (`OWNER_PER_DAY`), never on a visitor's. The relay's rubric is a
  copy of the scorer page's, written by `scripts/relay_rubric.py`: change the
  rubric on the page, run it, and merge: the relay deploys with the new one. The
  button, the queue and where the scores show are the CRM's, in its own
  repository; what it sends and gets back is in `worker/README.md`. The token
  is never in this repository, a pull request or a chat.
- The relay can look at a scored site's pictures. The owner's mark-up of the
  scorer's checks, 2026-12-01: "Image/logo quality needs to be factored. Don't
  care about real pics on homepage. But needs to look polished and
  professional. Needs to look current." So Visual Design is to be read from
  the pictures, not guessed: `{ "look": { "url", "about" } }`
  (`worker/ria-scorer.js`, `lookAsk`, `LOOK_CHECKS`) sends the kept pictures of
  the home page (computer and phone) and, when it was pictured, the same
  firm's About page, with six questions that are the relay's own, and answers
  each (yes, no, full, partly, unseen) with a few words on what showed it. It
  takes no picture and scores nothing: the points are the scorer page's. A
  site not pictured both ways answers `not_ready`. Its own allowance
  (`LOOKS_PER_DAY`). The scorer page asks for it once the reading is back and
  the pictures are in (`lookAt`), and waits a bounded time: with no pictures,
  Visual Design is queued for a hand review and never guessed. Asked how the
  three judgment checks (polished, current, the logo's quality) should count,
  the owner: "3 steps, keep if steady"; on two firms, four runs each, all six
  answers were the same every run.
- A score is added up from checks, by the page. The owner, 2026-12-01, of one
  firm scored 49 and then 64 half an hour apart: "would hate to get two
  different org names and two totally different scores for the same firm and
  prove the machine has no real rubric", and of the fix: "this is worth
  tightening down prior to first campaign outreach AND/OR LinkedIn call-out".
  The judgment bands ("polished", "generic") gave one site 51, 58 and 56 of 80
  in three runs. So each category is a few things that are on the site or are
  not (`CHECKS` in `site/tools/website-scorer/index.html`: id, points, steps,
  the words a visitor reads), the reading only answers them (yes or no; full,
  partly or no where the owner asked for a middle step), and the page does
  the arithmetic (`tallySite`, `tallyLinkedin`, `flagPoints`). The categories,
  their points and the 50 / 30 / 20 are as they were. The checks are the
  owner's, from his mark-up of a printed draft: no points for "real photos",
  logo quality counted, no penalty for having no designations (a designation,
  an affiliation or the custodian is one check), branch offices and a map,
  LinkedIn followers at 250 and 1,000, a page that could be another firm's
  marked down, generic corporate posts marked down. Change a check's meaning
  in two places: its words in the instructions (or, for Visual Design, in the
  relay's `LOOK_CHECKS`) and its label in `CHECKS`.
  The reading opens the same pages every time (home, team, one advisor's own
  profile where bios live on profile pages, contact, disclosures, writing),
  each once, called directly: the old reading opened pages from code, saw
  slices of them and opened some twice. It takes the firm's name from the
  footer's copyright line, never from a site builder's credit, and the page
  drops Inc and LLC from its end.
  What could not be seen is never called missing and costs nothing. The owner
  wrote of "could not confirm": "This outright sucks. Need something that
  feels more 'we've sent this to examine' and less 'whoops... whatever'", and,
  asked how it should count: "Hand review, no points lost". A category is
  scored on what was seen; what was not is listed in its note as "Queued for a
  hand review", and a line under the call to action says how many. Under half
  of a site's pages seen is no score at all: the visitor is told the pages
  would not open. LinkedIn hides its posts from a visitor who is not signed
  in, and scaled up that made a page nobody could read 20 of 20; asked, of
  three, the owner: "A". So LinkedIn is what was seen out of what was seen
  (`li_max`), and the whole is then out of less than 100 (`/88`). With Both
  chosen the LinkedIn page read is the one the firm's own site links to.
  Measured on six firms the owner named, five runs each, 2026-12-01: the
  website's checks came out within 0 to 3 points of 70 on every firm, and the
  red flags the same in every run but one. To measure again, send the page's
  own requests through the relay and compare the answers check by check; no
  test does, and each run spends credits.
  Measured again on the live scorer, 2026-12-03, pictures and LinkedIn
  included: five of the six within 3 points of 80, the rating the same in
  every run for five of six, the name the same in every run. Two things were
  tightened on the owner's "go": a category stands on its own answers only
  when at least half of its points could be seen, and otherwise takes the rate
  of the categories that do (one firm's pictures were mostly covered, and the
  one check seen had been scaled up to 10 of 10); and the scheduling check and
  the stale-information and disclosures flags say exactly what counts. Still
  moving: checks a site leaves truly unclear (a "schedule a consult" button
  whose destination cannot be told, a slogan in place of a statement of what
  the firm does), and LinkedIn pages that a signed-out reader is shown in some
  runs and not others.
  Every reading in such a measure is counted on the relay's day ceiling
  (`DAILY_TOTAL`, a day by UTC): it was 150, and ninety readings left visitors
  sixty, so the owner, 2026-12-03: "raise the ceiling". It is 300, in the
  relay's defaults and in `worker/wrangler.jsonc`. A website reading costs
  about 18 cents and a LinkedIn one about 10 (measured on 58 readings).
  The owner's door scores with the same checks and the same arithmetic
  (`scripts/relay_rubric.py` copies both into the relay); it looks at no
  pictures, so there Visual Design takes the rate of the rest.
  Still to build: his private master document of each score in TaccoBox (each
  check's answer, where it was seen, the pictures, what is queued for him).
- The scorer scores a person too (Individual mode, the owner, 2026-12-03 and 12-04: "lets get the linkedin
  individual scorer up and running", with the page and the relay change written out). The form opens on a switch, A
  firm or A person's LinkedIn; `?mode=individual` opens it on the person (the Tools page's card links so). LinkedIn
  shows a profile only to a reader who is signed in, so nothing is fetched: the visitor gives the PDF LinkedIn makes
  of the profile (Save to PDF), and may add a screenshot of its top and paste its recent posts and recommendations.
  It is scored as a firm is: fixed checks the reading only answers (`IND_CHECKS`, his, approved 2026-12-03; their
  wording is in `indPrompt`: change one and change the other), added up by the page (`tallyIndividual`). Profile 40,
  Credibility 35, Presence 25. What was not given comes off the maximum and is said ("Scored out of 87. Adding ...
  would score 13 more of the 100."), never scaled up. A profile has three serious red flags (testimonials,
  performance claims, promissory language): one holds the rating at Adequate, as for a firm, and none is called a
  violation. The capacity chosen (RIA, broker-dealer, dual) is set beside the one the profile reads as when they
  differ; it changes no points. The relay takes it as a sixth request (`profile` in `worker/ria-scorer.js`: one PDF,
  first, up to two pictures, no search, the answer in the page's own shape), counted on `PROFILES_PER_DAY` (8), and
  keeps none of it. The owner's record and the lead keep the score, the name and address on the profile, the
  capacity, what was given, and the flags BY KIND ALONE: never the profile's words (`lead_flags`, `lead_profile` in
  `site/lib/leads.php`; scope `individual`). The privacy page says so, in his words. On a phone the switch is one
  slim row and what it added above the box came out of the gaps: the firm's box and button still end on the first
  screen at 390 by 664. In the light version the browser's own list of capacities is dark on white, written out.
  `tests/scorer_browser.cjs` (the relay stood in for), `tests/worker_test.mjs`, `tests/run_test.sh`.
  The answers come back as a LIST, one entry a check (`IND_SCHEMA`), and the page turns it into the map it adds up.
  The first cut asked for a property a check, and the first real run through the live relay was refused by the
  reading service ("The compiled grammar is too large"): no stubbed test could have seen it. After any change to
  what the reading is asked for, send one made-up profile through the real relay. One was, 2026-12-04: read in 15
  seconds, all thirty-one checks answered, a planted return figure flagged. Measured on the owner's own profile PDF the
  same day (no screenshot, no posts, so out of 68): five runs gave 34 to 40 and two ratings. What moved: h_niche, h_contact (a
  website in the About text), a 2003 sales figure flagged as a performance claim, and other flags invented from past
  licences. Their wording was tightened (only the Contact block counts; the headline or the About's first two sentences;
  a person's own career results are no performance claim; a past role or licence is no flag) and nine more runs gave 42
  to 43, the last four identical. One profile only: the screenshot and posts checks are still unmeasured on a real one.
- The owner's CRM reads resumes through the relay with a token. The owner,
  2026-11-30: keep "the CRM resume reader on the relay, with a token". The
  CRM's server sends the `READER_TOKEN` secret in `X-Reader-Token`
  (`worker/ria-scorer.js`, `admitReader`), and with it a resume read may ask
  for 16000 tokens and may be a scanned PDF; without it the CRM's read is a
  visitor's and is refused. It is the resume read and nothing else, counted on
  `READER_PER_DAY`. The CRM's side (sending the header) is in its own
  repository; what it sends is in `worker/README.md`. The token is never in
  this repository, a pull request or a chat.
- The scorer and the resume parser talk to the `ria-scorer` Cloudflare
  Worker. Its source is `worker/ria-scorer.js`, and it refuses any request
  it does not recognise. Change a tool's instructions, reader, tools or
  sizes and the relay must change with it: `tests/worker_test.mjs` fails
  until it does. The Worker deploys itself when its source changes on `main`
  (the owner, 2026-11-30, handed a paste list: "isn't the whole idea that this
  session doesn't need me to manually do that stuff?", then "fix it for
  good"): `.github/workflows/relay.yml` runs wrangler with
  `worker/wrangler.jsonc`, which declares the `BROWSER` and `LIMITS` bindings
  and the compatibility date the pictures need, and then asks the running
  relay a question only the new one answers. It needs the
  `CLOUDFLARE_API_TOKEN` secret and does nothing without it. Secrets and
  limits typed into Cloudflare are left alone. Say "merged" and "deployed"
  separately, and check the relay itself.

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
bash tests/paper_test.sh
for f in site/score/lead.php site/score/run.php site/score/feed.php site/contact/submit.php site/papers/get.php site/lib/leads.php site/services/pricing.php site/C/index.php site/C/log.php site/C/vcard.php site/lib/qr.php site/bank/api.php site/lib/bank.php site/market/feed.php site/lib/market.php; do php -l "$f"; done
```
