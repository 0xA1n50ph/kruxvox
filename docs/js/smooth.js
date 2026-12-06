/*
  KRUXVOX page script: smooth scrolling.
  The wheel and the page's own anchor links glide to their target with an eased, frame-rate independent
  follow. The page still scrolls natively (window.scrollTo), so sticky stages, the scroll scene and the
  moments read the real scroll position. Touch, keyboard and the scrollbar keep the browser's own scroll;
  reduced motion and coarse pointers get no smoothing at all.
*/
const reduced = matchMedia('(prefers-reduced-motion: reduce)');
const fine = matchMedia('(hover: hover) and (pointer: fine)');

let target = 0, cur = 0, raf = 0, last = 0, active = false;
const maxY = () => document.documentElement.scrollHeight - innerHeight;
const clamp = v => Math.max(0, Math.min(maxY(), v));

function frame(t) {
  const dt = Math.min(64, t - (last || t)) / 1000;
  last = t;
  cur += (target - cur) * (1 - Math.exp(-dt * 8.5));
  if (Math.abs(target - cur) < 0.4) cur = target;
  window.scrollTo({ top: cur, behavior: 'instant' });
  if (cur !== target) raf = requestAnimationFrame(frame);
  else stop();
}
function stop() { active = false; raf = 0; last = 0; }
function glide(y) {
  if (!active) { cur = scrollY; active = true; }
  target = clamp(y);
  if (!raf) raf = requestAnimationFrame(frame);
}

// the element under the pointer may scroll on its own (an open menu, a long list): leave it alone
function innerScroller(el, dy) {
  for (; el && el !== document.body && el !== document.documentElement; el = el.parentElement) {
    const s = getComputedStyle(el);
    if (/(auto|scroll)/.test(s.overflowY) && el.scrollHeight > el.clientHeight + 1) {
      if ((dy < 0 && el.scrollTop > 0) || (dy > 0 && el.scrollTop + el.clientHeight < el.scrollHeight - 1)) return true;
    }
  }
  return false;
}

function onWheel(e) {
  if (reduced.matches || !fine.matches || e.ctrlKey || e.defaultPrevented) return;
  if (document.body.classList.contains('nav-locked')) return;
  const unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? innerHeight : 1;
  const dy = e.deltaY * unit;
  if (!dy || Math.abs(e.deltaX) > Math.abs(e.deltaY) || innerScroller(e.target, dy)) return;
  e.preventDefault();
  glide((active ? target : scrollY) + dy);
}

function onClick(e) {
  const a = e.target.closest('a[href^="#"]');
  if (!a || e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey) return;
  const id = decodeURIComponent(a.getAttribute('href').slice(1));
  const el = id ? document.getElementById(id) : null;
  if (!el || reduced.matches) return;
  e.preventDefault();
  const pad = parseFloat(getComputedStyle(el).scrollMarginTop) || 0;
  glide(el.getBoundingClientRect().top + scrollY - pad);
  history.pushState(null, '', '#' + id);
  // keyboard users land on the section, as the browser would do
  if (!el.hasAttribute('tabindex')) el.setAttribute('tabindex', '-1');
  el.focus({ preventScroll: true });
}

// anything else that scrolls the page (keys, the scrollbar, a script) takes over from the glide
addEventListener('scroll', () => { if (!active) { cur = target = scrollY; } }, { passive: true });
addEventListener('keydown', () => { if (active) { cancelAnimationFrame(raf); stop(); } });
addEventListener('pointerdown', e => { if (active && e.target === document.documentElement) { cancelAnimationFrame(raf); stop(); } });
addEventListener('wheel', onWheel, { passive: false });
document.addEventListener('click', onClick);
