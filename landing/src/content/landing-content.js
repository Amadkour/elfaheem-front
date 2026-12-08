// The super admin's landing editor on the main page (/ar/, /en/): the hero's words, the order of the sections and which
// of them show, from GET /api/v1/public/landing/content {hero, sections}. Landing pages are static, so the page is
// built with its own words and this file puts the saved ones over them.
//
// No flash of other words: lcStart (in <head>) asks at once and holds the main area back until the answer is applied,
// at most 1.2 s on a first visit and 0.5 s when an earlier answer is cached. After that the cached content (or the
// page's own) shows, and a late answer is only kept for the next visit: nothing on screen ever changes.
//
// Plain JavaScript, inlined into the page (PersonaPage.astro). No imports, nothing outside these functions.

function lcStart(url) {
  var KEY = 'landing_content_v1';
  var root = document.documentElement;
  var valid = function (d) { return d && typeof d === 'object' && d.hero && Array.isArray(d.sections) ? d : null; };
  var cached = null;
  try { cached = valid(JSON.parse(localStorage.getItem(KEY) || 'null')); } catch (e) {}
  root.classList.add('lc-wait');
  var done = false;
  window.lcReady = new Promise(function (resolve) {
    var end = function (d) { if (!done) { done = true; resolve(d); } };
    setTimeout(function () { end(cached); }, cached ? 500 : 1200);
    try {
      fetch(url, { headers: { Accept: 'application/json' } })
        .then(function (r) { return r.ok ? r.json() : null; })
        .then(function (j) {
          var d = valid(j);
          if (d) try { localStorage.setItem(KEY, JSON.stringify(d)); } catch (e) {}
          end(d || cached);
        })
        .catch(function () { end(cached); });
    } catch (e) { end(cached); }
  });
  // whatever happens to the rest of the page's script, the page shows
  setTimeout(function () { root.classList.remove('lc-wait'); }, 2500);
}

function lcApply(lang) {
  // what the server answers while nobody has edited the page: the page's own words and its own order stay
  var UNTOUCHED = {
    title_ar: 'ابحث عن دورتك المناسبة في ثوانٍ', title_en: 'Find the right course in seconds',
    line_ar: 'منصة تعليمية متكاملة', line_en: 'One complete learning platform',
  };
  var UNTOUCHED_ORDER = 'numbers,subjects,teachers,reviews,app,faq';
  var $ = function (id) { return document.getElementById(id); };

  var apply = function (d) {
    var word = function (f) {
      var k = f + '_' + lang;
      var v = typeof d.hero[k] === 'string' ? d.hero[k].trim() : '';
      return v && v !== UNTOUCHED[k] ? v : '';
    };
    var title = word('title'), line = word('line'), button = word('button');
    var own = $('lc-h1a').textContent.trim() + ' ' + $('lc-h1b').textContent.trim();
    if (title && title !== own) {
      // two lines as the page's own title: cut after its comma, else its last two words take the colour
      var m = title.match(/^(.{4,}?[،,:؟?.])\s+(.+)$/);
      var w = title.split(/\s+/);
      var cut = Math.max(0, w.length - 2);
      $('lc-h1a').textContent = m ? m[1] : w.slice(0, cut).join(' ');
      $('lc-h1b').textContent = m ? m[2] : w.slice(cut).join(' ');
    }
    if (line) $('lc-line').textContent = line;
    var go = $('pp-find-go');
    if (button) $('lc-button').textContent = button;
    var to = { signup: go.dataset.signup, courses: go.dataset.courses }[d.hero.target];
    if (to) { go.href = to; go.dataset.fixed = '1'; } // 'finder': the link follows the visitor's choices (persona.ts)

    // the hero stays first and the footer last; the other sections trade places, the fixed ones between them stay
    var slots = Array.from(document.querySelectorAll('#pp-main > [data-sec]'));
    var by = {};
    slots.forEach(function (s) { by[s.dataset.sec] = s; });
    var listed = d.sections.filter(function (s) { return s && by[s.key]; });
    listed.forEach(function (s) { if (s.visible === false) by[s.key].dataset.off = ''; });
    var keys = listed.map(function (s) { return s.key; });
    if (keys.join() !== UNTOUCHED_ORDER) {
      var order = keys.map(function (k) { return by[k]; });
      slots.forEach(function (s) { if (order.indexOf(s) < 0) order.push(s); });
      var marks = slots.map(function (s) { var c = document.createComment(''); s.replaceWith(c); return c; });
      marks.forEach(function (c, i) { c.replaceWith(order[i]); });
    }
    // a page without its questions must not announce them to search engines
    if (by.faq && 'off' in by.faq.dataset)
      document.querySelectorAll('script[type="application/ld+json"]').forEach(function (s) {
        if (s.textContent.indexOf('"FAQPage"') >= 0) s.remove();
      });
  };

  window.lcReady.then(function (d) {
    try { if (d) apply(d); } catch (e) {}
    document.documentElement.classList.remove('lc-wait');
  });
}
