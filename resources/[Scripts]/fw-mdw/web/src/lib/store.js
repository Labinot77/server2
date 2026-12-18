import { writable, get } from 'svelte/store';
import { post } from './nui';
import { tabLabel } from './util';

let nextTab = 1;
const makeTab = (page = 'dashboard', params = {}) => ({ id: nextTab++, page, params, back: [] });
const first = makeTab();

export const open = writable(false);
export const session = writable(null);
export const tabs = writable([first]);
export const active = writable(first.id);
export const toast = writable(null);
export const collapsed = writable(false);

export const current = () => get(tabs).find(t => t.id === get(active)) || get(tabs)[0];
const update = fn => tabs.update(list => list.map(t => (t.id === get(active) ? fn(t) : t)));

export function go(page, params = {}) {
  const tab = current();
  if (!tab || (tab.page === page && JSON.stringify(tab.params) === JSON.stringify(params))) return;
  const next = { ...tab, page, params, back: [...tab.back, { page: tab.page, params: tab.params }].slice(-30) };
  update(() => next);
  post('history:add', { label: tabLabel(next), page });
}

export const replace = (page, params = {}) => update(t => ({ ...t, page, params }));

export function back() {
  const tab = current();
  if (!tab?.back.length) return;
  const prev = tab.back[tab.back.length - 1];
  post('mdw:sound', { name: 'back' });
  update(t => ({ ...t, page: prev.page, params: prev.params, back: t.back.slice(0, -1) }));
}

export function newTab(page = 'dashboard', params = {}) {
  const tab = makeTab(page, params);
  tabs.update(list => [...list, tab].slice(-6));
  active.set(tab.id);
}

export function closeTab(id) {
  const list = get(tabs);
  if (list.length === 1) {
    const tab = makeTab();
    tabs.set([tab]);
    return active.set(tab.id);
  }
  const index = list.findIndex(t => t.id === id);
  const rest = list.filter(t => t.id !== id);
  tabs.set(rest);
  if (get(active) === id) active.set(rest[Math.max(0, index - 1)].id);
}

let toastId = 0;
export function notify(text, tone = 'info') {
  const id = ++toastId;
  if (tone === 'error') post('mdw:sound', { name: 'error' });
  toast.set({ id, text, tone });
  setTimeout(() => toast.update(t => (t?.id === id ? null : t)), 2800);
}

export function can(perm) {
  const me = get(session)?.me;
  return !!me && (me.admin || me.perms.includes(perm));
}

export function close() {
  post('mdw:sound', { name: 'close' });
  open.set(false);
  post('close');
}

// Sends a request and reports the outcome as a toast. `success` is a message or `true` to use the server's.
export async function act(name, data, success) {
  const res = await post(name, data);
  if (res?.ok === false) notify(res.error || 'Something went wrong.', 'error');
  else if (success) notify(typeof success === 'string' ? success : res?.message || 'Done.', 'success');
  invalidate();
  return res;
}

// Minimal query cache: live queries re-fetch on invalidate() and on their own interval.
const live = new Set();

export function query(name, { interval, enabled = true } = {}) {
  const store = writable({ data: null, loading: true, fetching: false, updatedAt: 0 });
  let params = null, timer, seq = 0, on = enabled;
  const load = async () => {
    if (!on) return;
    const id = ++seq;
    store.update(s => ({ ...s, fetching: true }));
    const data = await post(name, params ?? {});
    if (id === seq) store.set({ data, loading: false, fetching: false, updatedAt: Date.now() });
  };
  const entry = { name, load };
  return {
    subscribe(run) {
      const unsub = store.subscribe(run);
      if (!live.has(entry)) {
        live.add(entry);
        if (interval) timer = setInterval(load, interval);
      }
      return () => {
        unsub();
        live.delete(entry);
        clearInterval(timer);
      };
    },
    set(next, force) {
      if (!force && JSON.stringify(next) === JSON.stringify(params) && get(store).updatedAt) return;
      params = next;
      load();
    },
    enable(value) {
      on = value;
      if (on) load();
    },
    refetch: load,
  };
}

export const invalidate = name => live.forEach(q => (!name || q.name === name) && q.load());
