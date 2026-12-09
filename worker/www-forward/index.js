// Every address on www goes to the same address on the bare domain, before the host sees it. The site's own rule
// (site/.htaccess) does this for pages, but the host hands out any file asked for by name itself, so on www
// /index.html, /sitemap.xml and /robots.txt still answered as live pages, and Google went on treating www as the
// home page (the owner's Search Console, 2026-12-08: "Duplicate, Google chose different canonical than user").
export default {
  fetch(request) {
    const url = new URL(request.url);
    url.protocol = "https:";
    url.hostname = "spataccoanalytics.com";
    url.port = "";
    return Response.redirect(url.toString(), 301);
  },
};
