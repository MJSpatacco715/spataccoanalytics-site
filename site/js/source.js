/* Where a visitor came from, kept for the browser session.

   A visit has an outside source: the tags on the address it arrived by (utm_source, utm_medium, utm_campaign), the
   site that linked here, and the first page opened. Links inside this site carry a utm_source of their own
   (services, scorer, answers), which used to replace the outside one as soon as a visitor browsed before filling in
   a form. So the first outside source of a session is kept here, in sessionStorage (this tab, until it is closed),
   and the forms send it. A link inside the site is sent beside it as "via" and never in its place.

   Tags count as outside when the page was not reached from this site, or was reached through one of the site's own
   forwarding addresses (/score/, /presence-index/), whose tags are the printed ones.

   window.saSource() answers what a form sends:
     utm_source, utm_medium, utm_campaign   the outside tags: this address's own, else the session's first
     via        the utm_source of the link inside this site that led here, when there was one
     referrer   the host of the site that linked here (host only, never the whole address; blank for this site)
     landing    the path of the first page of the session
   Nothing here is sent anywhere by this file, and nothing identifies a person. */
(function () {
  var KEY = 'sa_first', FORWARDS = /^\/(score|presence-index)\/?$/;
  function tag(v) { return String(v || '').slice(0, 60); }
  function bare(h) { return String(h || '').toLowerCase().replace(/^www\./, ''); }
  var q;
  try { q = new URLSearchParams(location.search); } catch (e) { q = { get: function () { return ''; } }; }
  var own = { source: tag(q.get('utm_source')), medium: tag(q.get('utm_medium')), campaign: tag(q.get('utm_campaign')) };
  var refHost = '', refPath = '';
  try { if (document.referrer) { var r = new URL(document.referrer); refHost = r.host; refPath = r.pathname; } } catch (e) {}
  var here = bare(refHost) === bare(location.host);
  var inside = here && !FORWARDS.test(refPath);             // reached by a link on this site
  var outsideTags = !inside && own.source !== '';
  var ref = here ? '' : bare(refHost).replace(/[^a-z0-9.:-]/g, '').slice(0, 80);
  var path = String(location.pathname || '/').slice(0, 120);

  function read() { try { return JSON.parse(sessionStorage.getItem(KEY) || 'null'); } catch (e) { return null; } }
  var first = read();
  if (!first && !inside && (outsideTags || ref !== '')) {
    first = { source: outsideTags ? own.source : '', medium: outsideTags ? own.medium : '',
              campaign: outsideTags ? own.campaign : '', referrer: ref, landing: path };
    try { sessionStorage.setItem(KEY, JSON.stringify(first)); } catch (e) {}
  }

  window.saSource = function () {
    if (outsideTags) {
      return { utm_source: own.source, utm_medium: own.medium, utm_campaign: own.campaign, via: '',
               referrer: ref, landing: first && first.landing ? first.landing : path };
    }
    var f = first || {};
    return { utm_source: tag(f.source), utm_medium: tag(f.medium), utm_campaign: tag(f.campaign),
             via: inside ? own.source : '', referrer: tag(f.referrer).slice(0, 80), landing: String(f.landing || '').slice(0, 120) };
  };
})();
