const inGame = typeof window.invokeNative !== 'undefined';
const resource = () => (typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'fw-mdw');
const listeners = {};

export async function post(name, data = {}) {
  if (!inGame) return {};
  try {
    const res = await fetch(`https://${resource()}/${name}`, { method: 'POST', body: JSON.stringify(data) });
    const text = await res.text();
    return text ? JSON.parse(text) : {};
  } catch {
    return {};
  }
}

export function on(type, cb) {
  (listeners[type] ||= new Set()).add(cb);
  return () => listeners[type].delete(cb);
}

window.addEventListener('message', ({ data }) => {
  if (!data?.type) return;
  const args = data._argsJson ? JSON.parse(data._argsJson) : [data.args];
  listeners[data.type]?.forEach(cb => cb(...args));
});

// UI sounds: clicks, hovers and wheel scrolls are forwarded to the client, which plays the matching frontend sound.
const clickable = 'button,[role="button"],a[href],select,[data-sound]';
let last = 0, lastWheel = 0, lastClick = 0;

function sound(name) {
  const t = performance.now();
  if (!name || name === 'none' || t - last < 25) return;
  last = t;
  post('mdw:sound', { name });
}

const target = e => (e.target instanceof Element ? e.target.closest(clickable) : null);
const disabled = el => el.disabled === true || el.getAttribute('aria-disabled') === 'true';

function scrolls(el, dy) {
  for (; el && el !== document.body; el = el.parentElement) {
    if (/(auto|scroll)/.test(getComputedStyle(el).overflowY) && el.scrollHeight > el.clientHeight + 1)
      return (dy > 0 ? el.scrollHeight - el.clientHeight - el.scrollTop : el.scrollTop) >= 1;
  }
  return false;
}

document.addEventListener('click', e => {
  const el = target(e);
  if (!el || disabled(el) || performance.now() - lastClick < 60) return;
  lastClick = performance.now();
  sound(el.getAttribute('data-sound') || 'select');
});
document.addEventListener('pointerover', e => {
  const el = target(e);
  if (!el || disabled(el) || (e.relatedTarget instanceof Element && e.relatedTarget.closest(clickable) === el)) return;
  sound(el.getAttribute('data-sound') === 'none' ? 'none' : 'nav');
});
document.addEventListener('wheel', e => {
  const t = performance.now();
  if (!e.deltaY || t - lastWheel < 90 || !scrolls(e.target, e.deltaY)) return;
  lastWheel = t;
  sound('nav');
}, { passive: true });

// Keyboard focus stays inside text inputs; Tab never moves focus to buttons.
document.addEventListener('keydown', e => {
  if (e.key === 'Tab' && !(e.target instanceof Element && e.target.closest('input,textarea,select,[contenteditable="true"]'))) e.preventDefault();
}, true);
