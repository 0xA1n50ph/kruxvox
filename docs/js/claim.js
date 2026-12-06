/*
  KRUXVOX page script: the statement scene's colour change.
  The kit's dot-becomes-the-full-stop scene cuts its ground to the inverse in one frame at 90% of its hold.
  This follows the same hold and sets --kx-cut on the section from 0 to 1 between 72% and 96% of it, so the
  ground cross-fades with the scroll (the ink flips quickly at mid-tone to keep its contrast) (and back when the visitor scrolls up). Only while the scene
  is live (.is-live); at rest the section keeps its own ground.
*/
const root = document.getElementById('claim');
if (root) {
  const ease = t => t * t * (3 - 2 * t);
  let ticking = false;
  const update = () => {
    ticking = false;
    if (!root.classList.contains('is-live')) { root.style.removeProperty('--kx-cut'); root.style.removeProperty('--kx-ink'); return; }
    const r = root.getBoundingClientRect();
    const span = r.height - innerHeight;
    const p = span > 0 ? Math.min(1, Math.max(0, -r.top / span)) : 0;
    const k = ease(Math.min(1, Math.max(0, (p - 0.72) / 0.24)));
    root.style.setProperty('--kx-cut', k.toFixed(4));
    // the ink flips over a short stretch around the middle, so the words never sink into a grey of their own tone
    root.style.setProperty('--kx-ink', ease(Math.min(1, Math.max(0, (k - 0.4) / 0.14))).toFixed(4));
  };
  const queue = () => { if (!ticking) { ticking = true; requestAnimationFrame(update); } };
  addEventListener('scroll', queue, { passive: true });
  addEventListener('resize', queue);
  new MutationObserver(queue).observe(root, { attributes: true, attributeFilter: ['class'] });
  update();
}
