/*
  KRUXVOX page script: the hero.
  - Entrance: the headline is split into words that rise out of a soft blur one after another; the pill,
    the lead and the buttons follow, and the render loop behind settles from a slight zoom.
  - Parallax: while the hero scrolls away, its words drift down against the page (they leave slower than
    the scroll) and fade, and the video behind zooms in a little.
  Reduced motion: no split, no entrance, no parallax; everything stands.
*/
const hero = document.querySelector('.hero--cinema');
const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

if (hero && !reduced) {
  const h1 = hero.querySelector('h1');
  const content = hero.querySelector('[data-parallax]');
  const video = hero.querySelector('.hero__media');

  // the entrance
  const text = h1.textContent.trim();
  h1.setAttribute('aria-label', text);
  const words = text.split(/\s+/);
  h1.replaceChildren(...words.flatMap((w, i) => {
    const s = document.createElement('span');
    s.className = 'kx-w';
    s.setAttribute('aria-hidden', 'true');
    s.style.setProperty('--i', i);
    s.textContent = w;
    return i < words.length - 1 ? [s, ' '] : [s];
  }));
  const after = words.length * 90 + 380;
  let k = 0;
  [...content.children].forEach(el => {
    if (el === h1) return;
    const before = el.compareDocumentPosition(h1) & Node.DOCUMENT_POSITION_FOLLOWING;
    el.style.setProperty('--d', before ? 0 : after + 160 * k++);
  });
  const go = () => requestAnimationFrame(() => hero.classList.add('is-in'));
  Promise.race([document.fonts?.ready, new Promise(r => setTimeout(r, 700))]).then(go);

  // the parallax
  let ticking = false;
  const update = () => {
    ticking = false;
    const h = hero.offsetHeight || innerHeight;
    const p = Math.min(1, Math.max(0, scrollY / h));
    if (p >= 1 && hero.__p >= 1) return;
    hero.__p = p;
    content.style.transform = p ? `translate3d(0, ${(p * h * 0.42).toFixed(1)}px, 0)` : '';
    content.style.opacity = p ? Math.max(0, 1 - p * 1.6).toFixed(3) : '';
    if (video) video.style.setProperty('--kx-zoom', (1 + p * 0.14).toFixed(4));
  };
  addEventListener('scroll', () => { if (!ticking) { ticking = true; requestAnimationFrame(update); } }, { passive: true });
  addEventListener('resize', update);
  update();
}
