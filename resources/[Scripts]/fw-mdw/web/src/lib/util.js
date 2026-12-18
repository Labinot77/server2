export const pageLabels = {
  dashboard: 'Dashboard', announcements: 'Announcements', citizens: 'Citizens', citizen: 'Profile', incidents: 'Incidents',
  reports: 'Reports', medical: 'Medical', warrants: 'Warrants', bolos: 'BOLOs', calendar: 'Calendar', staff: 'Staff',
  staffMember: 'Staff', docket: 'Docket', legislation: 'Legislation', penalcode: 'Penal Code', documents: 'Documents',
  vehicles: 'Vehicles', vehicle: 'Vehicle', training: 'Training Reports', shared: 'Shared Reports', evidence: 'Evidence',
  gallery: 'Gallery', boards: 'Connection Boards', board: 'Connection Board', record: 'Record', settings: 'Settings',
};

export const kindPage = { incident: 'incidents', report: 'reports', medical: 'medical', document: 'documents', legislation: 'legislation', docket: 'docket', training: 'training', board: 'boards' };
export const kindLabel = { incident: 'Incident', report: 'Report', medical: 'Medical Report', document: 'Document', legislation: 'Legislation', docket: 'Court Case', training: 'Training Report', board: 'Connection Board' };

export const subtitles = {
  dashboard: 'See the last updates on your MDT', announcements: 'Read and publish department announcements',
  citizens: 'Manage and view citizen information', citizen: 'Manage and view citizen information',
  staff: 'Manage and view department personnel', staffMember: 'Manage and view department personnel',
  incidents: 'Create and manage incident reports', incident: 'Create and manage incident reports',
  reports: 'Create and manage department reports', report: 'Create and manage department reports',
  medical: 'Create and manage medical reports', warrants: 'View and manage active warrants',
  bolos: 'Be on the lookout for persons and vehicles', calendar: 'Plan and view upcoming events',
  docket: 'Court cases and scheduled hearings', legislation: 'State laws and legislation', penalcode: 'Charges, sentences and fines',
  documents: 'Department documents and forms', document: 'Department documents and forms',
  vehicles: 'Search and manage registered vehicles', vehicle: 'Search and manage registered vehicles',
  training: 'Training reports and evaluations', shared: 'Reports shared with your department',
  evidence: 'Evidence lockers and case items', gallery: 'Photos uploaded to the MDT',
  boards: 'Link people, vehicles and records together', board: 'Link people, vehicles and records together',
  settings: 'Manage your MDT and department settings',
};

export function tabLabel({ page, params = {} }) {
  if (page === 'citizen') return `Profile #${params.cid}`;
  if (page === 'staffMember') return `Staff #${params.cid}`;
  if (page === 'vehicle') return `Vehicle ${params.plate}`;
  if (page === 'board') return params.id ? `Board #${params.id}` : 'New Board';
  if (page === 'record') return `${params.id ? '' : 'New '}${kindLabel[params.kind] || 'Record'}${params.id ? ` #${params.id}` : ''}`;
  return pageLabels[page] || 'Dashboard';
}

export const pad = n => String(n).padStart(2, '0');
const date = t => new Date(Number(t) * 1000);
export const initials = name => {
  const words = String(name || '').replace(/[^\p{L}\p{N} ]/gu, ' ').trim().split(/\s+/).filter(Boolean);
  if (!words.length) return '#';
  return words.length === 1 ? words[0].slice(0, 2).toUpperCase() : (words[0][0] + words[words.length - 1][0]).toUpperCase();
};
export const shortInitials = (s = '') => s.split(' ').map(w => w[0]).join('').slice(0, 2).toUpperCase();
export const day = t => (t ? `${pad(date(t).getMonth() + 1)}/${pad(date(t).getDate())}/${date(t).getFullYear()}` : '—');
export const time = t => (t ? date(t).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' }) : '—');
export const stamp = t => (t ? `${day(t)} ${time(t)}` : '—');
export const iso = t => { const d = date(t); return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}, ${pad(d.getHours())}:${pad(d.getMinutes())}`; };
export const money = n => `$${Number(n || 0).toLocaleString('en-US')}`;

export function ago(t) {
  const s = Math.max(0, Math.floor(Date.now() / 1000 - (Number(t) || 0)));
  const plural = (n, unit) => `${n} ${unit}${n === 1 ? '' : 's'} ago`;
  if (s < 60) return 'just now';
  if (s < 3600) return plural(Math.floor(s / 60), 'minute');
  if (s < 86400) return plural(Math.floor(s / 3600), 'hour');
  const d = Math.floor(s / 86400);
  if (d < 30) return plural(d, 'day');
  const m = Math.floor(d / 30);
  return m < 12 ? plural(m, 'month') : plural(Math.floor(m / 12), 'year');
}

const allowed = new Set(['B', 'STRONG', 'I', 'EM', 'U', 'S', 'STRIKE', 'DEL', 'H1', 'H2', 'H3', 'P', 'DIV', 'BR', 'UL', 'OL', 'LI', 'BLOCKQUOTE', 'A', 'IMG', 'SPAN']);

// Keeps formatting tags and http(s) links/images only; everything else is unwrapped or dropped.
export function sanitize(html) {
  if (!html) return '';
  const doc = new DOMParser().parseFromString(`<div>${html}</div>`, 'text/html');
  const walk = node => {
    for (const el of [...node.childNodes]) {
      if (el.nodeType === 3) continue;
      if (el.nodeType !== 1) { el.remove(); continue; }
      if (!allowed.has(el.tagName)) {
        if (['SCRIPT', 'STYLE', 'IFRAME', 'OBJECT', 'EMBED'].includes(el.tagName)) { el.remove(); continue; }
        walk(el);
        el.replaceWith(...el.childNodes);
        continue;
      }
      for (const a of [...el.attributes]) {
        const keep = (el.tagName === 'A' && a.name === 'href' && /^https?:\/\//i.test(a.value))
          || (el.tagName === 'IMG' && a.name === 'src' && /^https?:\/\//i.test(a.value))
          || (el.tagName === 'SPAN' && a.name === 'class' && a.value === 'mention');
        if (!keep) el.removeAttribute(a.name);
      }
      if (el.tagName === 'A') { el.setAttribute('target', '_blank'); el.setAttribute('rel', 'noreferrer'); }
      walk(el);
    }
  };
  walk(doc.body.firstChild);
  return doc.body.firstChild.innerHTML;
}

export const plain = html => new DOMParser().parseFromString(`<div>${html || ''}</div>`, 'text/html').body.textContent || '';

export function debounce(fn, ms = 300) {
  let t;
  return (...args) => { clearTimeout(t); t = setTimeout(() => fn(...args), ms); };
}

export const plural = (n, word, many = `${word}s`) => `${n} ${n === 1 ? word : many}`;
