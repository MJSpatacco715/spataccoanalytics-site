/* The whitepaper gate (papers/get.php), on a page built by scripts/build_answers.py.
 *
 * The owner, 2026-12-11: "build gate (remember this all has to be mind blowingly tech-forward while still feeling and
 * operating the same way(s) they are accustomed to". So it is the form a visitor knows: name, work email, firm. What
 * is new is around it. The cover beside the form is made out to them as they type; the paper arrives on this page the
 * moment they ask, not in an inbox; the copy they get carries the same "Prepared for" line on its cover; and a reader
 * who comes back is known and is not asked twice.
 *
 * The cover's line is written here, in the visitor's own browser, with the vendored pdf-lib (fetched when first
 * needed). If that cannot be done for any reason, the paper is handed over as it is: the line is a courtesy, never
 * a condition.
 *
 * On a computer the paper downloads by itself and the page stays. On a phone nothing is sent unasked (a share sheet
 * needs a press): the copy is made ready and one button hands it to the phone, as the scorer does with its scorecard.
 */
(function () {
  "use strict";
  var box = document.querySelector(".an-paper");
  if (!box) return;
  var ID = box.getAttribute("data-paper"), FILE = box.getAttribute("data-file"), LIB = box.getAttribute("data-lib");
  var API = "/papers/get.php";
  var form = box.querySelector("form"), said = box.querySelector(".an-said"), done = box.querySelector(".an-done");
  var doneSaid = box.querySelector(".an-done-said"), again = box.querySelector(".an-again"), other = box.querySelector(".an-other");
  var forName = box.querySelector("[data-for-name]"), forFirm = box.querySelector("[data-for-firm]");
  var go = form.querySelector("button");
  var phone = !!(window.matchMedia && matchMedia("(pointer: coarse)").matches);
  var WHO = { name: "", firm: "" }, READY = null;          // READY: the finished copy, kept so a second press is instant

  function today() {
    return new Date().toLocaleDateString("en-US", { year: "numeric", month: "long", day: "numeric" });
  }
  // The cover beside the form says what the copy will say.
  function cover(name, firm) {
    forName.textContent = name || forName.getAttribute("data-empty");
    forFirm.textContent = (firm ? firm + " · " : "") + today();
    box.classList.toggle("named", !!name);
  }
  function val(n) { return (form.elements[n].value || "").replace(/\s+/g, " ").trim(); }
  function say(el, text, bad) { el.textContent = text; el.classList.toggle("bad", !!bad); }

  form.addEventListener("input", function () { cover(val("name"), val("firm")); });
  cover("", "");

  // ---- the copy, made out to its reader ----
  function loadLib() {
    if (window.PDFLib) return Promise.resolve();
    return new Promise(function (ok, no) {
      var s = document.createElement("script");
      s.src = LIB; s.onload = function () { ok(); }; s.onerror = function () { no(new Error("lib")); };
      document.head.appendChild(s);
    });
  }
  // The built-in typefaces draw Western European letters only. What they cannot draw is taken down to plain letters.
  function drawable(font, s) {
    try { font.widthOfTextAtSize(s, 10); return s; } catch (e) { /* fall through */ }
    var t = s.normalize ? s.normalize("NFKD") : s;
    return t.replace(/[̀-ͯ]/g, "").replace(/[‘’]/g, "'").replace(/[“”]/g, '"').replace(/[^\x20-\x7e]/g, "").trim();
  }
  // The measures are the cover's own, in points on a Letter page: the left edge of its text, and the empty band
  // between its last paragraph and its rule. The cover on the page (.an-for) is set to the same places.
  var AT = { x: 108, wide: 396, label: 236, name: 213, firm: 195 };
  async function stamp(bytes, who) {
    await loadLib();
    var L = window.PDFLib, doc = await L.PDFDocument.load(bytes);
    var page = doc.getPages()[0];
    var bold = await doc.embedFont(L.StandardFonts.HelveticaBold), plain = await doc.embedFont(L.StandardFonts.Helvetica);
    var x = AT.x, label = "PREPARED FOR";
    for (var i = 0; i < label.length; i++) {                 // letterspaced, as the cover's own small line is
      page.drawText(label[i], { x: x, y: AT.label, size: 8, font: bold, color: L.rgb(0.239, 0.847, 0.847) });
      x += bold.widthOfTextAtSize(label[i], 8) + 1.7;
    }
    var name = drawable(bold, who.name) || "You", size = 17;
    while (size > 11 && bold.widthOfTextAtSize(name, size) > AT.wide) size -= 0.5;
    while (name.length > 4 && bold.widthOfTextAtSize(name, size) > AT.wide) name = name.slice(0, -2);
    page.drawText(name, { x: AT.x, y: AT.name, size: size, font: bold, color: L.rgb(1, 1, 1) });
    var line = drawable(plain, (who.firm ? who.firm + " · " : "") + today());
    while (line.length > 4 && plain.widthOfTextAtSize(line, 10.5) > AT.wide) line = line.slice(0, -2);
    page.drawText(line, { x: AT.x, y: AT.firm, size: 10.5, font: plain, color: L.rgb(0.682, 0.725, 0.8) });
    doc.setSubject("Prepared for " + name);
    return await doc.save();
  }
  async function fetchCopy(who) {
    var r = await fetch(API + "?paper=" + encodeURIComponent(ID), { credentials: "same-origin", cache: "no-store" });
    if (!r.ok) throw new Error("fetch " + r.status);
    var bytes = new Uint8Array(await r.arrayBuffer()), mine = true;
    try { bytes = await stamp(bytes, who); } catch (e) { mine = false; }    // the paper is the point; the line is a courtesy
    return { blob: new Blob([bytes], { type: "application/pdf" }), mine: mine };
  }

  // ---- handing it over without losing the reader ----
  async function deliver(blob) {
    if (phone) {
      try {
        var file = new File([blob], FILE, { type: "application/pdf" });
        if (navigator.canShare && navigator.canShare({ files: [file] })) {
          await navigator.share({ files: [file], title: FILE });
          return "shared";
        }
      } catch (e) {
        if (e && e.name === "AbortError") return "closed";
      }
    }
    var url = URL.createObjectURL(blob), a = document.createElement("a");
    a.href = url; a.download = FILE;
    if (phone) { a.target = "_blank"; a.rel = "noopener"; }
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(function () { URL.revokeObjectURL(url); }, 60000);
    return phone ? "opened" : "saved";
  }
  var SAID = {
    saved: function (w) { return "Your copy, made out to " + w + ", was downloaded as " + FILE + ". It is in your Downloads folder, and you are still on this page."; },
    shared: function () { return "Your copy was handed to your phone. You are still on this page."; },
    closed: function () { return "Nothing was saved. Press the button whenever you want your copy."; },
    opened: function () { return "Your copy opened in its own tab. This page is still here."; },
    ready: function (w) { return "Your copy is ready, made out to " + w + "."; },
    back: function (w) { return "Welcome back, " + w + ". Your copy is ready."; },
    later: function () { return "Thank you. Your request reached Mike Spatacco, who will send your copy personally."; },
    fail: function () { return "We could not get your copy just now. Please press the button again, or call or text 484 278 1697."; }
  };

  function finished(text, canAgain) {
    form.hidden = true; done.hidden = false;
    say(doneSaid, text);
    again.hidden = !canAgain;
    cover(WHO.name, WHO.firm);
    box.classList.add("is-done");
  }
  async function hand() {
    again.disabled = true;
    try {
      if (!READY) READY = await fetchCopy(WHO);
      var how = await deliver(READY.blob);
      say(doneSaid, SAID[how](WHO.name));
      again.textContent = again.getAttribute(phone ? "data-phone-again" : "data-again");
    } catch (e) {
      say(doneSaid, SAID.fail(), true);
    }
    again.disabled = false;
  }
  again.addEventListener("click", hand);
  other.addEventListener("click", function () {              // someone else at this computer
    READY = null; WHO = { name: "", firm: "" };
    done.hidden = true; form.hidden = false; box.classList.remove("is-done");
    form.reset(); cover("", ""); say(said, "");
    form.elements.name.focus();
  });

  form.addEventListener("submit", async function (ev) {
    ev.preventDefault();
    var name = val("name"), email = val("email"), firm = val("firm");
    if (!name) { say(said, "Please add your name, so your copy can be made out to you.", true); form.elements.name.focus(); return; }
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)) { say(said, "Please check the email address.", true); form.elements.email.focus(); return; }
    go.disabled = true; say(said, "Making your copy…");
    var q = new URLSearchParams(location.search), body = {
      paper: ID, name: name, email: email, firm: firm, company: form.elements.company.value
    };
    // how the reader arrived: the session's outside source (js/source.js), or this address's own tags without it
    var src = typeof window.saSource === "function" ? window.saSource()
      : { utm_source: q.get("utm_source") || "", utm_medium: q.get("utm_medium") || "", utm_campaign: q.get("utm_campaign") || "" };
    for (var k in src) { body[k] = src[k]; }
    try {
      var r = await fetch(API, { method: "POST", headers: { "Content-Type": "application/json" }, credentials: "same-origin", body: JSON.stringify(body) });
      var d = await r.json().catch(function () { return {}; });
      if (r.status === 422) { say(said, d.error === "name" ? "Please add your name." : "Please check the email address.", true); go.disabled = false; return; }
      if (r.status === 429) { say(said, "That is a lot of requests from one connection. Please try again in an hour, or call or text 484 278 1697.", true); go.disabled = false; return; }
      if (!r.ok || !d.ok) throw new Error("post " + r.status);
      WHO = { name: d.name || name, firm: d.firm !== undefined ? d.firm : firm };
      if (!d.ready) { finished(SAID.later(), false); go.disabled = false; return; }
      READY = await fetchCopy(WHO);
      again.textContent = again.getAttribute(phone ? "data-phone" : "data-again");
      if (phone) finished(SAID.ready(WHO.name), true);      // a phone is not sent a file unasked
      else finished(SAID[await deliver(READY.blob)](WHO.name), true);
    } catch (e) {
      say(said, "We could not reach the server. Please try again, or call or text 484 278 1697.", true);
    }
    go.disabled = false;
  });

  // A reader who has asked before is known here and is not asked again.
  fetch(API + "?paper=" + encodeURIComponent(ID) + "&who=1", { credentials: "same-origin", cache: "no-store" })
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (d) {
      if (!d || !d.known || !d.ready || !d.name || !done.hidden || val("name")) return;
      WHO = { name: d.name, firm: d.firm || "" };
      again.textContent = again.getAttribute(phone ? "data-phone" : "data-back");
      finished(SAID.back(WHO.name), true);
    })
    .catch(function () { /* the form stands */ });
})();
