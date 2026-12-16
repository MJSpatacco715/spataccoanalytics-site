# Press releases

One JSON file per release, named for its address: `advisor-presence-index-launch.json`
is published at `/news/advisor-presence-index-launch/`. The format and the rules
are described at the top of `scripts/build_news.py`.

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

That writes only the release pages. To see one with its styles, build the site
into a folder first and point `--out` at that folder.
