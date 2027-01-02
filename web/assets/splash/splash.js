/* PropKart splash screen (Figma "Splash1").
   Shown once per browser session on the dashboard. Add ?splash=1 to the URL to see it again. */
(function () {
  var html = document.documentElement;
  var force = /[?&]splash=1\b/.test(location.search);
  var seen = false;
  try { seen = sessionStorage.getItem('pkSplashSeen') === '1'; } catch (e) {}
  if (seen && !force) { html.classList.add('pk-splash-off'); return; }
  html.classList.remove('pk-splash-off');

  var A = '/assets/splash/';
  var SEGMENTS = 16;
  var DURATION = 3200; // ms to fill the loader before the splash fades out

  var segs = '';
  for (var i = 0; i < SEGMENTS; i++) segs += '<div class="pk-splash__seg" style="left:' + (i * 15) + 'px"></div>';

  var ports = [[-8, 102], [212, 102], [102, -8], [102, 212]].map(function (p) {
    return '<img class="pk-splash__port pk-splash__port--ring" src="' + A + 'beacon-port.svg" alt="" width="14" height="14" style="left:' + p[0] + 'px;top:' + p[1] + 'px">' +
           '<img class="pk-splash__port pk-splash__port--dot" src="' + A + 'beacon-port-indicator.svg" alt="" width="6" height="6" style="left:' + (p[0] + 4) + 'px;top:' + (p[1] + 4) + 'px">';
  }).join('');

  var el = document.createElement('div');
  el.id = 'pkSplash';
  el.setAttribute('role', 'status');
  el.setAttribute('aria-label', 'Loading PropKart');
  el.innerHTML =
    '<div class="pk-splash__stage">' +
      '<div class="pk-splash__diagram">' +
        '<img class="pk-splash__routes" src="' + A + 'signal-routes.svg" alt="" width="1015" height="310">' +
        '<div class="pk-splash__tile pk-splash__tile--leads">' +
          '<img class="pk-splash__dot" style="left:21px" src="' + A + 'lead-one.svg" alt="" width="12" height="12">' +
          '<img class="pk-splash__dot" style="left:40px" src="' + A + 'lead-two.svg" alt="" width="12" height="12">' +
          '<img class="pk-splash__dot" style="left:59px" src="' + A + 'lead-three.svg" alt="" width="12" height="12">' +
          '<div class="pk-splash__bar" style="top:48px;width:107px"></div>' +
          '<div class="pk-splash__bar" style="top:59px;width:74px"></div>' +
          '<p class="pk-splash__tile-label">LEADS</p>' +
        '</div>' +
        '<div class="pk-splash__tile pk-splash__tile--props">' +
          '<img class="pk-splash__skyline" src="' + A + 'properties-skyline.svg" alt="" width="118" height="34">' +
          '<div class="pk-splash__bar" style="top:55px;width:107px"></div>' +
          '<p class="pk-splash__tile-label">PROPERTIES</p>' +
        '</div>' +
        '<div class="pk-splash__beacon">' +
          '<div class="pk-splash__beacon-border"><div class="pk-splash__beacon-surface">' +
            '<div class="pk-splash__logo"><img src="' + A + 'logo.png" alt="NB"></div>' +
          '</div></div>' +
          ports +
        '</div>' +
      '</div>' +
      '<div class="pk-splash__lockup">' +
        '<p class="pk-splash__wordmark">Prop<span>Kart</span></p>' +
        '<p class="pk-splash__badge">CRM</p>' +
      '</div>' +
      '<p class="pk-splash__tagline">Leads, properties and your sales team \u2014 in one place.</p>' +
      '<div class="pk-splash__loader" aria-hidden="true">' + segs + '</div>' +
      '<p class="pk-splash__status">Fetching properties\u2026</p>' +
      '<div class="pk-splash__divider"></div>' +
      '<p class="pk-splash__footer">NB Property Tech</p>' +
    '</div>' +
    '<button type="button" class="pk-splash__skip">Skip</button>';

  (document.body || html).appendChild(el);
  html.classList.add('pk-splash-lock');

  var stage = el.querySelector('.pk-splash__stage');
  function fit() {
    var s = Math.min(window.innerWidth / 1440, window.innerHeight / 900);
    stage.style.setProperty('--pk-splash-scale', Math.max(s, 0.2));
  }
  fit();
  window.addEventListener('resize', fit);

  var segEls = el.querySelectorAll('.pk-splash__seg');
  var start = null, done = false, raf;

  function tick(t) {
    if (start === null) start = t;
    var p = Math.min((t - start) / DURATION, 1);
    var filled = Math.floor(p * SEGMENTS);
    for (var i = 0; i < SEGMENTS; i++) {
      segEls[i].classList.toggle('is-done', i < filled);
      segEls[i].classList.toggle('is-next', i === filled && p < 1);
    }
    if (p < 1) raf = requestAnimationFrame(tick);
    else setTimeout(close, 250);
  }

  function close() {
    if (done) return;
    done = true;
    cancelAnimationFrame(raf);
    try { sessionStorage.setItem('pkSplashSeen', '1'); } catch (e) {}
    html.classList.remove('pk-splash-lock');
    el.classList.add('is-leaving');
    window.removeEventListener('resize', fit);
    setTimeout(function () { if (el.parentNode) el.parentNode.removeChild(el); }, 500);
  }

  el.querySelector('.pk-splash__skip').addEventListener('click', close);
  document.addEventListener('keydown', function onKey(e) {
    if (e.key === 'Escape') { close(); document.removeEventListener('keydown', onKey); }
  });
  raf = requestAnimationFrame(tick);
})();
