// Calls `cb` on any mousedown outside the node.
export function outside(node, cb) {
  const handler = e => !node.contains(e.target) && cb();
  document.addEventListener('mousedown', handler);
  return { update: next => (cb = next), destroy: () => document.removeEventListener('mousedown', handler) };
}

// Moves the node into `target` (used to render page headers inside the shell's top bar).
export function portal(node, target) {
  target?.appendChild(node);
  return { destroy: () => node.remove() };
}
