/* Monee landing page behaviour: no dependencies, no tracking. */
(function () {
  'use strict';

  var root = document.documentElement;
  root.classList.add('js');

  var reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* Mobile navigation */
  var toggle = document.querySelector('.nav-toggle');
  var nav = document.getElementById('site-nav');
  if (toggle && nav) {
    toggle.addEventListener('click', function () {
      var open = nav.classList.toggle('open');
      toggle.setAttribute('aria-expanded', String(open));
      toggle.setAttribute('aria-label', open ? 'Close menu' : 'Open menu');
    });
    nav.addEventListener('click', function (event) {
      if (event.target.closest('a')) {
        nav.classList.remove('open');
        toggle.setAttribute('aria-expanded', 'false');
        toggle.setAttribute('aria-label', 'Open menu');
      }
    });
    document.addEventListener('keydown', function (event) {
      if (event.key === 'Escape' && nav.classList.contains('open')) {
        nav.classList.remove('open');
        toggle.setAttribute('aria-expanded', 'false');
        toggle.setAttribute('aria-label', 'Open menu');
        toggle.focus();
      }
    });
  }

  /* Screenshot rail */
  var rail = document.querySelector('[data-rail]');
  var prev = document.querySelector('[data-rail-prev]');
  var next = document.querySelector('[data-rail-next]');
  if (rail && prev && next) {
    var step = function () {
      var card = rail.querySelector('.shot-card');
      if (!card) return 240;
      var gap = parseFloat(getComputedStyle(rail).columnGap || '20') || 20;
      return card.getBoundingClientRect().width + gap;
    };
    var update = function () {
      var max = rail.scrollWidth - rail.clientWidth - 2;
      prev.disabled = rail.scrollLeft <= 2;
      next.disabled = rail.scrollLeft >= max;
    };
    prev.addEventListener('click', function () {
      rail.scrollBy({ left: -step() * 2, behavior: reduceMotion ? 'auto' : 'smooth' });
    });
    next.addEventListener('click', function () {
      rail.scrollBy({ left: step() * 2, behavior: reduceMotion ? 'auto' : 'smooth' });
    });
    rail.addEventListener('scroll', update, { passive: true });
    window.addEventListener('resize', update);
    update();
  }

  /* Lightbox for screenshots */
  var dialog = document.getElementById('lightbox');
  var dialogImg = document.getElementById('lightbox-img');
  var dialogTitle = document.getElementById('lightbox-title');
  var dialogDesc = document.getElementById('lightbox-desc');
  var lastTrigger = null;

  if (dialog && dialogImg && typeof dialog.showModal === 'function') {
    document.querySelectorAll('.shot').forEach(function (button) {
      button.addEventListener('click', function () {
        var card = button.closest('.shot-card');
        var img = button.querySelector('img');
        var title = card ? card.querySelector('figcaption strong') : null;
        var desc = card ? card.querySelector('figcaption span') : null;
        if (!img) return;
        lastTrigger = button;
        dialogImg.src = img.currentSrc || img.src;
        dialogImg.alt = title ? title.textContent + ' screen in Monee' : 'Monee screenshot';
        dialogTitle.textContent = title ? title.textContent : 'Monee';
        dialogDesc.textContent = desc ? desc.textContent : '';
        dialog.showModal();
      });
    });
    dialog.addEventListener('click', function (event) {
      if (event.target === dialog) dialog.close();
    });
    dialog.addEventListener('close', function () {
      if (lastTrigger) lastTrigger.focus();
    });
    /* Lock background scroll while open */
    var syncScroll = function () {
      document.body.style.overflow = dialog.open ? 'hidden' : '';
    };
    dialog.addEventListener('toggle', syncScroll);
  }

  /* Quiet entrance reveal */
  var revealables = document.querySelectorAll('.shots-rail, .feature-card, .split, .facts, .download-panel');
  if (reduceMotion || !('IntersectionObserver' in window)) {
    revealables.forEach(function (el) { el.classList.add('reveal', 'in'); });
  } else {
    revealables.forEach(function (el) { el.classList.add('reveal'); });
    var observer = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add('in');
          observer.unobserve(entry.target);
        }
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.05 });
    revealables.forEach(function (el) { observer.observe(el); });
  }

  /* Release metadata from GitHub. Falls back to the version baked into the HTML. */
  var REPO = 'Zerotracex-Stuff/monee';
  var releaseCache = null;
  var releasePromise = fetch('https://api.github.com/repos/' + REPO + '/releases/latest', {
    headers: { Accept: 'application/vnd.github+json' }
  })
    .then(function (r) { return r.ok ? r.json() : null; })
    .then(function (data) {
      if (!data || !data.tag_name) return null;
      releaseCache = data;
      return data;
    })
    .catch(function () { return null; });

  function applyRelease(data) {
    if (!data) return;
    var tag = data.tag_name || '';
    document.querySelectorAll('[data-release-version]').forEach(function (el) {
      el.textContent = tag || el.textContent;
    });
    var apk = null;
    if (Array.isArray(data.assets)) {
      apk = data.assets.find(function (a) { return /\.apk$/i.test(a.name || ''); }) || null;
    }
    if (apk && apk.browser_download_url) {
      document.querySelectorAll('[data-apk-link]').forEach(function (el) {
        el.href = apk.browser_download_url;
      });
      document.querySelectorAll('[data-apk-filename]').forEach(function (el) {
        var mb = apk.size ? ' · ' + (apk.size / (1024 * 1024)).toFixed(1) + ' MB' : '';
        el.textContent = 'Download ' + apk.name + mb;
      });
    }
    var meta = document.querySelector('[data-release-meta]');
    if (meta) {
      var parts = ['Android APK on GitHub Releases'];
      if (data.published_at) {
        var d = new Date(data.published_at);
        if (!isNaN(d.getTime())) {
          parts.push('published ' + d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }));
        }
      }
      meta.textContent = parts.join(' · ');
    }
  }

  releasePromise.then(applyRelease);

  /* Smooth-scroll offset for the sticky header is handled by scroll-margin-top in CSS. */
})();
