/*
  KRUXVOX page script: the video loops of the app's own renders.
  Every <video data-loop> is muted, inline and looped, carries its poster from the first paint, loads
  its file only when it nears the screen (data-src, and data-src-sm under 640px when there is one) and
  plays only while it is on screen. Each box (a [data-loop-box], else the .panel or .frame around the
  video) gets one pause button, the system's .loop-pause disc, shared by every video in it.
  Under reduced motion nothing loads: the poster stands.
*/
const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
const small = matchMedia('(max-width: 639px)').matches;
const PAUSE = '<svg viewBox="0 0 16 16" aria-hidden="true"><rect x="4" y="3" width="3" height="10" rx="1"/><rect x="9" y="3" width="3" height="10" rx="1"/></svg>';
const PLAY = '<svg viewBox="0 0 16 16" aria-hidden="true"><path d="M5.25 3.7v8.6c0 .62.68 1 1.2.66l6.5-4.3c.47-.31.47-1 0-1.32l-6.5-4.3c-.52-.34-1.2.04-1.2.66Z"/></svg>';

const videos = [...document.querySelectorAll('video[data-loop]')];
const boxOf = v => (v.dataset.pauseIn && document.querySelector(v.dataset.pauseIn)) || v.closest('[data-loop-box]') || v.closest('.panel, .frame, figure') || v.parentElement;

function load(v) {
  if (v.dataset.loaded) return;
  v.dataset.loaded = '1';
  v.src = (small && v.dataset.srcSm) || v.dataset.src;
}
function play(v) {
  if (v.__paused || !v.__seen) return;
  load(v);
  const p = v.play();
  if (p) p.catch(() => {});
}

if (!reduced) {
  videos.forEach(v => { v.muted = true; v.loop = true; v.playsInline = true; v.setAttribute('muted', ''); });

  const near = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { load(e.target); near.unobserve(e.target); } }), { rootMargin: '600px 0px' });
  const seen = new IntersectionObserver(es => es.forEach(e => {
    const v = e.target;
    v.__seen = e.isIntersecting;
    if (e.isIntersecting) play(v); else v.pause();
  }), { threshold: 0.15 });
  videos.forEach(v => { near.observe(v); seen.observe(v); });

  const boxes = new Map();
  videos.forEach(v => { const b = boxOf(v); if (!boxes.has(b)) boxes.set(b, []); boxes.get(b).push(v); });
  boxes.forEach((list, box) => {
    if (box.querySelector(':scope > .loop-pause')) return;
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'loop-pause';
    const show = paused => {
      btn.innerHTML = paused ? PLAY : PAUSE;
      btn.setAttribute('aria-label', paused ? 'Play the videos' : 'Pause the videos');
      btn.title = btn.getAttribute('aria-label');
      btn.classList.toggle('is-paused', paused);
    };
    show(false);
    btn.addEventListener('click', e => {
      e.stopPropagation();
      e.preventDefault();
      const paused = !btn.classList.contains('is-paused');
      show(paused);
      list.forEach(v => { v.__paused = paused; paused ? v.pause() : play(v); });
    });
    if (getComputedStyle(box).position === 'static') box.style.position = 'relative';
    box.append(btn);
  });
}
