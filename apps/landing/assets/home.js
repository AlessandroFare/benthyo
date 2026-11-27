/* Home-page motion.
 *
 * The sticky panels do most of the work in CSS. This only adds the two things
 * CSS cannot: a small counter-drift on the hero, and a reveal when a section
 * first arrives. Everything stays visible without JS, and motion is skipped
 * when the visitor asks for reduced motion.
 */
(function () {
  'use strict';

  var reduce = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  document.documentElement.classList.add('js');
  if (reduce) return;

  // ---------------------------------------------------------------- reveal
  var targets = document.querySelectorAll(
    '.section-head, .reason-copy, .reason-panel .phone, .look-inner figcaption, .look-panel .phone, .operator-copy, .operator-shot, .not, .depth-band-inner, .faq details'
  );
  if ('IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        entry.target.classList.add('in');
        io.unobserve(entry.target);
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
    Array.prototype.forEach.call(targets, function (el) {
      el.classList.add('reveal');
      io.observe(el);
    });
  }

  // -------------------------------------------------------------- parallax
  var hero = document.querySelector('.hero-band');
  var phone = document.querySelector('[data-parallax]');
  var drifts = Array.prototype.slice.call(document.querySelectorAll('[data-drift]'));
  if (!hero || (!phone && !drifts.length)) return;

  var ticking = false;
  function frame() {
    ticking = false;
    var y = window.scrollY || 0;
    var h = hero.offsetHeight || 1;
    var p = Math.min(y / h, 1);

    if (phone && window.innerWidth > 860) {
      phone.style.transform = 'translate3d(0,' + (p * 38).toFixed(1) + 'px,0)';
    }
    drifts.forEach(function (g) {
      var amount = parseFloat(g.getAttribute('data-drift')) || 0;
      g.setAttribute('transform', 'translate(0 ' + (p * amount).toFixed(1) + ')');
    });
  }
  function onScroll() {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(frame);
  }
  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('resize', onScroll, { passive: true });
  frame();
})();
