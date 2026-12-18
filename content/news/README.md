# Press releases

One JSON file per release, named for its address: `advisor-presence-index-launch.json`
is published at `/news/advisor-presence-index-launch/`. The format and the rules
are described at the top of `scripts/build_news.py`.

`/news/` lists the published releases, newest first. It is built only while at
least one release is published.

A release with `"draft": true` is not built, listed in the sitemap or in
`llms.txt`, or announced to IndexNow. Taking `draft` out and merging to `main`
publishes it. Before that, set `title`, `date`, `summary` and `blocks` to the
approved release. The build refuses a release that has no `date`, or that still
says "pending owner approval" anywhere, so a placeholder cannot be published by
taking `draft` out alone.

To look at a draft without publishing anything:

```
python3 scripts/build_news.py --out /tmp/news-preview --drafts
```

That writes only the release pages and the index. To see one with its styles,
build the site into a folder first and point `--out` at that folder.

Do not write an email address in a release: the page adds the media contact
itself (the founder, the phone and a link the site's script turns into the
firm's address), and a release with an address in it does not build.
