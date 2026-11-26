/* Site chrome: the nav menu, the mobile menu, the sticky app bar.
 *
 * Loaded by every page. Nothing here is required for the page to be readable —
 * the nav is a plain list of links without it, and the dock stays hidden.
 */
(function () {
  'use strict';

  // ------------------------------------------------------------- nav dropdown
  var more = document.getElementById('explore-more');
  var menu = document.getElementById('explore-menu');
  if (more && menu) {
    var close = function () {
      menu.hidden = true;
      more.setAttribute('aria-expanded', 'false');
    };
    more.addEventListener('click', function (e) {
      e.stopPropagation();
      var open = menu.hidden;
      menu.hidden = !open;
      more.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
    document.addEventListener('click', close);
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') close();
    });
    menu.addEventListener('click', function (e) { e.stopPropagation(); });
  }

  // --------------------------------------------------------------- mobile menu
  var toggle = document.getElementById('nav-toggle');
  var links = document.getElementById('nav-links');
  if (toggle && links) {
    toggle.addEventListener('click', function () {
      var open = links.classList.toggle('open');
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
  }

  // ---------------------------------------------------------- active nav link
  // The three catalogue families live under the Explore control, so a record
  // page marks Explore rather than leaving the nav with nothing current.
  var here = location.pathname.replace(/\/+$/, '') || '/';
  var group = /^\/(dive-sites|pages|species)(\/|$)/.test(here) ? '/explore' : here;
  Array.prototype.forEach.call(document.querySelectorAll('.nav-links > a, .nav-split-main'), function (a) {
    var target = (a.getAttribute('href') || '').replace(/\/+$/, '') || '/';
    if (target !== '/' && (group === target || group.indexOf(target + '/') === 0)) {
      a.setAttribute('aria-current', 'page');
    }
  });

  // ------------------------------------------------------------- sticky app bar
  // It waits until the hero has scrolled away: a bar that covers the first
  // screen hides the very thing it is selling.
  var dock = document.getElementById('dock');
  var key = 'benthyo-dock-dismissed';
  var dismissed = false;
  try { dismissed = localStorage.getItem(key) === '1'; } catch (e) {}
  if (dock && !dismissed) {
    var gate = function () {
      dock.hidden = window.scrollY <= Math.min(window.innerHeight * 0.75, 560);
    };
    gate();
    window.addEventListener('scroll', gate, { passive: true });
  }
  var x = document.getElementById('dock-x');
  if (x && dock) {
    x.addEventListener('click', function () {
      dock.hidden = true;
      dismissed = true;
      try { localStorage.setItem(key, '1'); } catch (e) {}
    });
  }
})();
