'use strict';
// Smart Planner design prototype. Plain JavaScript, no build step.
// State lives in S (what is on screen) and D (sample data). Every change
// calls render(), which redraws the app and keeps focus and scroll in place.

const $ = (s, el = document) => el.querySelector(s);
const $$ = (s, el = document) => [...el.querySelectorAll(s)];
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => `&#${c.charCodeAt()};`);
const clone = o => JSON.parse(JSON.stringify(o));

/* ── Icons ─────────────────────────────────────────────────────────────── */
const ICONS = {
  today: 'M4 6.5A1.5 1.5 0 015.500 5h13A1.500 1.500 0 0120 6.500v12a1.500 1.500 0 01-1.500 1.500h-13A1.500 1.500 0 014 18.500zM4 10h16M8 3v4M16 3v4M9 15l2 2 4-4',
  tasks: 'M4 6.500l1.500 1.500L8 5M4 12.500l1.500 1.500L8 11M4 18.500L5.500 20 8 17M12 7h8M12 13h8M12 19h8',
  projects: 'M3 7.500A1.500 1.500 0 014.500 6H9l2.500 3h8a1.500 1.500 0 011.500 1.500v7a1.500 1.500 0 01-1.500 1.500h-15A1.500 1.500 0 013 17.500z',
  money: 'M3 8a2 2 0 012-2h13v3M3 8v9a2 2 0 002 2h14a1 1 0 001-1v-8a1 1 0 00-1-1H5a2 2 0 01-2-1M16 14h.01',
  more: 'M5 12h.01M12 12h.01M19 12h.01', plus: 'M12 5v14M5 12h14', play: 'M8 5.500l10 6.500-10 6.500z', pause: 'M9 6v12M15 6v12', check: 'M5 12.500l4.500 4.500L19 7.500',
  eye: 'M2.500 12S6 5.500 12 5.500 21.500 12 21.500 12 18 18.500 12 18.500 2.500 12 2.500 12zM12 9.200a2.800 2.800 0 100 5.600 2.800 2.800 0 000-5.600z',
  off: 'M4 4l16 16M9.500 5.900A9 9 0 0112 5.500c6 0 9.500 6.500 9.500 6.500a16 16 0 01-2.700 3.400M6.400 7.700A15 15 0 002.500 12S6 18.500 12 18.500a9 9 0 004-.9',
  find: 'M11 4.500a6.500 6.500 0 100 13 6.500 6.500 0 000-13zM16 16l4 4', x: 'M6 6l12 12M18 6L6 18', next: 'M9.500 6l6 6-6 6', back: 'M14.500 6l-6 6 6 6',
  edit: 'M4 20l1-4L16.500 4.500a1.800 1.800 0 012.600 0l.4.4a1.800 1.800 0 010 2.600L8 19zM14.500 6.500l3 3', trash: 'M4 7h16M9 7V4.500h6V7M6 7l1 13h10l1-13M10 11v5M14 11v5',
  doc: 'M6 3.500h8l4 4v13H6zM14 3.500v4h4M9 12h6M9 16h6', mic: 'M12 3.500a3 3 0 00-3 3V11a3 3 0 006 0V6.500a3 3 0 00-3-3zM5.500 11a6.500 6.500 0 0013 0M12 17.500V21', refresh: 'M4.500 12a7.500 7.500 0 0112.800-5.300L20 9.500M20 4.500v5h-5M19.500 12a7.500 7.500 0 01-12.800 5.300L4 14.500M4 19.500v-5h5',
  archive: 'M4 5h16v4H4zM5.500 9v10h13V9M10 13h4', person: 'M12 4a4 4 0 100 8 4 4 0 000-8zM4.500 20c.6-3.500 3.500-5.500 7.500-5.500s6.900 2 7.500 5.500', gear: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 4.500a2.500 2.500 0 100 5 2.500 2.500 0 000-5zM9 14.500a2.500 2.500 0 100 5 2.500 2.500 0 000-5z',
  tag: 'M4 4.500h7.500l8.500 8.500-7 7L4 11.500zM8 8.500h.01', layers: 'M12 4l8.500 4.500L12 13 3.500 8.500zM3.500 12.500L12 17l8.500-4.500M3.500 16.500L12 21l8.500-4.500',
  bank: 'M4 9.500L12 4.500l8 5zM5.500 9.500V17M10 9.500V17M14 9.500V17M18.500 9.500V17M4 20h16', visa: 'M3 6.500h18v11H3zM3 10.500h18M6.500 14.500h3', cash: 'M3 7h18v10H3zM12 9.500a2.500 2.500 0 100 5 2.500 2.500 0 000-5zM6 12h.01M18 12h.01',
  tooth: 'M12 6.500C10.500 5 8.500 4 7 4.500 4.500 5.300 4 8 4.700 11c.5 2 .9 3 1.200 5 .3 2.200.8 4.500 2.100 4.500 2 0 1.500-6 4-6s2 6 4 6c1.300 0 1.800-2.300 2.100-4.500.3-2 .7-3 1.200-5 .7-3 .2-5.700-2.300-6.500-1.500-.5-3.500.5-5 2z',
  cup: 'M5 9h11v5.500a4.500 4.500 0 01-4.500 4.500h-2A4.500 4.500 0 015 14.500zM16 10.500h1.500a2.500 2.500 0 010 5H16M8.500 3.500c-.8 1 .8 1.800 0 3M12.500 3.500c-.8 1 .8 1.800 0 3', book: 'M12 6.500C10 5 7 4.500 3.500 4.500v13c3.500 0 6.500.5 8.500 2 2-1.500 5-2 8.500-2v-13c-3.500 0-6.500.5-8.500 2zM12 6.500v13',
  truck: 'M2.500 6h11v10h-11zM13.500 9.500h4l3.500 3.500v3h-7.500M6.500 15a2 2 0 100 4 2 2 0 000-4zM17 15a2 2 0 100 4 2 2 0 000-4z', camera: 'M3.500 7.500h4L9 5h6l1.500 2.500h4v12h-17zM12 9.500a3.500 3.500 0 100 7 3.500 3.500 0 000-7z',
  cart: 'M3 4.500h2.500l2 10.500h10l2-7.500H6.200M9 18a1.200 1.200 0 100 2.400A1.200 1.200 0 009 18zM16 18a1.200 1.200 0 100 2.400 1.200 1.200 0 000-2.400z', globe: 'M12 3.500a8.500 8.500 0 100 17 8.500 8.500 0 000-17zM3.500 12h17M12 3.500c5 5 5 12 0 17M12 3.500c-5 5-5 12 0 17',
};
const COVERS = ['tooth', 'cup', 'book', 'truck', 'camera', 'cart', 'globe', 'layers'];
const icon = (n, size = 22, cls = '') => `<svg class="${cls}" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${n === 'more' ? 3 : 1.8}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${ICONS[n]}"/></svg>`;

/* ── State ─────────────────────────────────────────────────────────────── */
let D = clone(SEED);
const S = {
  screen: 'today', lang: 'en', dark: matchMedia('(prefers-color-scheme:dark)').matches, device: 'desktop', size: 'x',
  day: 0, sel: null, project: null, view: 'list', status: 'all', q: '', pfilter: 'active', pq: '', month: 0, calDay: 0,
  ledger: 'income', more: null, hide: false, currency: 'USD', run: null, last: null, sheet: null, toast: null,
  set: { hour: 60, lock: false, brief: true, onTime: true, expenses: true, tasks: true, printHour: true, printTime: true },
};
const PREFS = ['lang', 'dark', 'device'];
try { Object.assign(S, JSON.parse(localStorage.getItem('planner-prototype') || '{}')); } catch { /* the defaults are fine */ }
{
  // Links such as ?screen=money&lang=ar&dark=1 open one state directly.
  const p = new URLSearchParams(location.search);
  if (['today', 'tasks', 'projects', 'money', 'more', 'project'].includes(p.get('screen'))) S.screen = p.get('screen');
  if (S.screen === 'project') S.project = 'p1';
  if (['en', 'ar'].includes(p.get('lang'))) S.lang = p.get('lang');
  if (p.has('dark')) S.dark = p.get('dark') === '1';
  if (['phone', 'desktop'].includes(p.get('device'))) S.device = p.get('device');
  if (['list', 'board', 'calendar'].includes(p.get('view'))) S.view = p.get('view');
}
const savePrefs = () => { try { localStorage.setItem('planner-prototype', JSON.stringify(Object.fromEntries(PREFS.map(k => [k, S[k]])))); } catch { /* private window */ } };

/* ── Words, dates, amounts ─────────────────────────────────────────────── */
const L = () => (S.lang === 'ar' ? 1 : 0);
const t = k => LABELS[k][L()];
const tx = pair => esc(pair ? pair[L()] ?? pair[0] : '');
const locale = () => (L() ? 'ar-EG-u-nu-latn' : 'en-GB');
const num = x => `<span class="n">${x}</span>`;
const noon = off => { const d = new Date(); d.setHours(12, 0, 0, 0); d.setDate(d.getDate() + off); return d; };
const offsetOf = date => Math.round((date - noon(0)) / 864e5);
const fmt = (off, o) => noon(off).toLocaleDateString(locale(), o);
const longDay = off => fmt(off, { weekday: 'long', day: 'numeric', month: 'long' });
const shortDay = off => fmt(off, { day: 'numeric', month: 'short' });
const dayWord = off => (off === 0 ? t('today') : shortDay(off));
const iso = off => { const d = noon(off); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const fromIso = s => { const [y, m, d] = s.split('-').map(Number); return offsetOf(new Date(y, m - 1, d, 12)); };
const mondayOf = off => off - (noon(off).getDay() + 6) % 7;
const two = n => String(n).padStart(2, '0');
const hms = s => `${Math.floor(s / 3600)}:${two(Math.floor(s / 60) % 60)}:${two(Math.floor(s) % 60)}`;
const hm = s => `${Math.floor(s / 3600)}:${two(Math.floor(s / 60) % 60)}`;
const hrs = h => `${+h.toFixed(1)}${L() ? ' س' : 'h'}`;
const hours = h => `<span class="n" dir="auto" style="direction:inherit">${hrs(h)}</span>`;
const amount = (usd, digits = 0) => {
  const c = CURRENCIES[S.currency], v = Math.abs(usd * c.rate).toLocaleString('en-US', { minimumFractionDigits: digits, maximumFractionDigits: digits });
  return (usd < 0 ? '−' : '') + (c.sign === '$' ? '$' + v : `${v} ${c.sign}`);
};
const cash = (usd, digits) => num(S.hide ? '••••' : amount(usd, digits));

/* ── Questions about the data ──────────────────────────────────────────── */
const byId = (list, id) => D[list].find(x => x.id === id);
const proj = id => byId('projects', id);
const isDone = x => x.status === 'done';
const live = () => D.tasks.filter(x => !x.archived);
const running = () => (S.run ? byId('tasks', S.run.id) : null);
const spent = x => x.spent + (S.run?.id === x.id ? (Date.now() - S.run.at) / 1000 : 0);
const earned = x => (x.rate * spent(x)) / 3600;
const isLate = x => !isDone(x) && x.end !== null && x.end < 0;
const waiting = () => D.tasks.filter(x => isDone(x) && !x.paid && x.cost > 0).sort((a, b) => a.end - b.end);
const sum = (list, f) => list.reduce((a, x) => a + f(x), 0);
const initials = name => (name[L()] || name[0]).split(' ').slice(0, 2).map(w => w[0]).join(L() ? ' ' : '');
const totals = p => {
  const all = D.tasks.filter(x => x.projectId === p.id), done = all.filter(isDone).length;
  const cost = sum(all, x => x.cost), paid = sum(all.filter(x => x.paid), x => x.cost);
  return { all, done, cost, paid, unpaid: cost - paid, progress: all.length ? done / all.length : 0 };
};
const records = kind => D.records.filter(r => r.kind === kind).sort((a, b) => a.ago - b.ago);
const balance = w => w.start + sum(D.records.filter(r => r.wallet === w.id), r => (r.kind === 'income' ? r.amount : -r.amount));
// Sample records stay in the current month, whatever today's date is.
const recordDay = r => Math.max(-r.ago, 1 - noon(0).getDate());
// A task you just paused stays in front; otherwise started work, then the oldest.
const nextTask = () => live().find(x => x.id === S.last && !isDone(x)) || live().filter(x => !isDone(x) && !x.at && x.end !== null && x.end <= 0).sort((a, b) => (b.spent > 0) - (a.spent > 0) || a.end - b.end)[0];

/* ── Building blocks ───────────────────────────────────────────────────── */
const act = (name, value, html, cls = '', extra = '') => `<button type="button" data-act="${name}" data-v="${esc(value)}" class="${cls}" ${extra}>${html}</button>`;
const iconBtn = (name, value, glyph, label, extra = '') => act(name, value, icon(glyph, 22, ['back', 'next'].includes(glyph) ? 'flip' : ''), 'icon', `aria-label="${esc(label)}" ${extra}`);
const mark = (p, cls = '') => `<span class="mark h${p.color} ${cls}">${icon(p.icon, cls === 'big' ? 32 : cls === 'mid' ? 22 : 13)}</span>`;
const seg = (name, value, options, cls = '') => `<div class="seg ${cls}" role="group">${options.map(([v, label]) => act(name, v, label, '', `aria-pressed="${v === value}"`)).join('')}</div>`;
const chips = (name, value, options) => `<div class="chips" role="group">${options.map(([v, label]) => act(name, v, label, '', `aria-pressed="${v === value}"`)).join('')}</div>`;
const checkbox = x => act('done', x.id, `<i>${icon('check', 15)}</i>`, 'check', `role="checkbox" aria-checked="${isDone(x)}" aria-label="${t(isDone(x) ? 'reopen' : 'markDone')}: ${tx(x.name)}"`);
const calm = (glyph, title, hint, button = '') => `<div class="calm">${icon(glyph, 34)}<h2>${title}</h2><p>${hint}</p>${button}</div>`;
const head = (title, end = '') => `<div class="head"><h2>${title}</h2>${end}</div>`;
const eye = () => iconBtn('hide', '', S.hide ? 'off' : 'eye', t(S.hide ? 'showAmounts' : 'hideAmounts'), `aria-pressed="${S.hide}"`);
const topBar = (title, { back = '', extra = '', find = true } = {}) => `<header class="top">${back}<h1 tabindex="-1">${title}</h1>${extra}${!find ? '' : S.size === 'x'
  ? act('search', '', `${icon('find', 19)}<span class="cut">${t('find')}</span><kbd class="n">${/Mac/.test(navigator.platform) ? '⌘K' : 'Ctrl K'}</kbd>`, 'field find')
  : iconBtn('search', '', 'find', t('search'))}${eye()}</header>`;

const row = (x, { project = true, due = true } = {}) => {
  const p = proj(x.projectId), on = S.run?.id === x.id, when = x.end === null ? '' : `<span class="${isLate(x) ? 'bad strong' : ''}">${dayWord(x.end)}</span>`;
  const checked = x.sub.filter(s => s[1]).length;
  return `<li class="${isDone(x) ? 'is-done' : ''} ${S.sel === x.id ? 'sel' : ''}">${checkbox(x)}${act('task', x.id, `<span class="body"><span class="name">${tx(x.name)}</span><span class="meta">${project ? `<span class="proj">${mark(p)}${tx(p.name)}</span>` : ''}${due || isLate(x) ? when : ''}${x.at ? num(x.at) : ''}${x.sub.length ? num(`${checked}/${x.sub.length}`) : ''}</span></span><span class="end">${x.cost ? `<span class="strong">${cash(x.cost)}</span>` : ''}${on || spent(x) >= 60 ? `<span class="small muted"><span class="n" ${on ? `data-clock="${x.id}"` : ''}>${on ? hms(spent(x)) : hm(spent(x))}</span></span>` : ''}</span>`, 'open')}${isDone(x) ? '' : act('run', x.id, `<span>${icon(on ? 'pause' : 'play', on ? 17 : 20)}</span>`, `icon play ${on ? 'on' : ''}`, `aria-label="${t(on ? 'pause' : 'startTimer')}: ${tx(x.name)}"`)}</li>`;
};
const group = (title, list, opts = {}) => (list.length ? `<section class="group"><h2 class="${opts.cls || ''}">${title}${num(list.length)}</h2><ul class="rows tasks">${list.map(x => row(x, opts)).join('')}</ul></section>` : '');

/* ── Details of one task ───────────────────────────────────────────────── */
const detail = (x, closable) => {
  const p = proj(x.projectId), on = S.run?.id === x.id;
  const facts = [
    [t('status'), t(x.status)],
    [t('due'), `<span class="${isLate(x) ? 'bad' : ''}">${x.end === null ? t('notSet') : longDay(x.end)}</span>${x.at ? ` ${num(x.at)}` : ''}`],
    [t('timeSpent'), `<span class="n" data-clock="${x.id}">${hms(spent(x))}</span>${x.est ? ` <span class="muted">/ ${hours(x.est)}</span>` : ''}`],
    ...(x.cost ? [[t('cost'), `${cash(x.cost)} <span class="${x.paid ? 'good' : 'muted'}">${t(x.paid ? 'paid' : 'unpaid')}</span>`]] : []),
    [t('type'), t(x.type)],
  ];
  return `<div class="detail" ${closable ? `role="region" aria-label="${tx(x.name)}"` : ''}>
    <div class="line">${act('project', p.id, `${mark(p)}<span class="cut">${tx(p.name)}</span>`, 'link grow')}${iconBtn('edit', x.id, 'edit', t('edit'))}${closable ? iconBtn('unselect', '', 'x', t('close')) : ''}</div>
    ${closable ? `<h2>${tx(x.name)}</h2>` : ''}
    <div class="actions">${isDone(x)
      ? `${!x.paid && x.cost ? act('pay', x.id, icon('check', 18) + t('markPaid'), 'btn primary') : x.paid && !x.archived ? act('archive', x.id, icon('archive', 18) + t('archiveAction'), 'btn quiet') : ''}${act('done', x.id, t('reopen'), 'btn quiet')}`
      : `${act('run', x.id, icon(on ? 'pause' : 'play', 18) + t(on ? 'pause' : 'startTimer'), 'btn primary')}${act('done', x.id, icon('check', 18) + t('markDone'), 'btn quiet')}`}</div>
    <dl class="facts">${facts.map(([k, v]) => `<dt>${k}</dt><dd>${v}</dd>`).join('')}</dl>
    ${x.details ? `<p>${tx(x.details)}</p>` : ''}
    ${x.sub.length ? `<h3 style="margin-top:18px">${t('subtasks')}</h3><ul class="subs">${x.sub.map((s, i) => `<li class="${s[1] ? 'is-done' : ''}">${act('sub', `${x.id}:${i}`, `<i>${icon('check', 15)}</i>`, 'check', `role="checkbox" aria-checked="${!!s[1]}" aria-label="${tx(s[0])}"`)}<span class="name">${tx(s[0])}</span></li>`).join('')}</ul>` : ''}
    ${x.people.length ? `<h3 style="margin:18px 0 8px">${t('assignees')}</h3>${x.people.map(id => byId('members', id)).filter(Boolean).map(m => `<span class="person"><span class="avatar">${esc(initials(m.name))}</span>${tx(m.name)}</span>`).join('')}` : ''}
  </div>`;
};

/* ── Today ─────────────────────────────────────────────────────────────── */
const scaleOf = x => {
  const need = Math.max(x.est || 1, spent(x) / 3600), step = need <= 1.5 ? .5 : need <= 5 ? 1 : need <= 10 ? 2 : 4;
  return { max: Math.ceil(need / step - 1e-6) * step, step };
};
const meter = () => {
  const x = running() || nextTask();
  if (!x) return calm('check', t('allDone'), t('allDoneHint'), act('add', 'task', icon('plus', 18) + t('addTask'), 'btn primary'));
  const on = !!running(), p = proj(x.projectId), { max, step } = scaleOf(x), marks = [], diff = x.est * 3600 - spent(x);
  for (let h = 0; h <= max + 1e-6; h += step) marks.push(h);
  return `<section class="meter ${on ? 'on' : ''}" aria-label="${t(on ? 'running' : 'nextUp')}">
    <p class="state"><i></i>${t(on ? 'running' : x.spent ? 'paused' : 'nextUp')}</p>
    <h2>${act('task', x.id, tx(x.name))}</h2><p class="muted">${tx(p.name)}</p>
    <div class="figures"><p><span class="n clock" data-clock="${x.id}">${hms(spent(x))}</span></p>
      ${x.rate ? `<p><span class="sum"><span class="n" data-earned="${x.id}">${S.hide ? '••••' : amount(earned(x), 2)}</span></span> <span class="muted">${t('earned')}</span></p>` : ''}</div>
    <div class="scale" role="img" aria-label="${hm(spent(x))} / ${hrs(x.est)}"><div class="track"><i data-fill="${x.id}" data-max="${max}" style="width:${Math.min(100, spent(x) / 36 / max)}%"></i></div>
      <ul class="ticks ${x.rate ? '' : 'short'}">${marks.map(h => `<li style="inset-inline-start:${(h / max) * 100}%">${`<span class="n" style="direction:inherit">${hrs(h)}</span>`}${x.rate ? cash(h * x.rate) : ''}</li>`).join('')}</ul></div>
    <div class="actions">${act('run', x.id, icon(on ? 'pause' : 'play', 19) + t(on ? 'pause' : 'startTimer'), 'btn primary')}${act('done', x.id, icon('check', 19) + t('markDone'), 'btn quiet')}<span class="grow"></span><span class="muted small rest">${num(hm(Math.abs(diff)))} ${t(diff >= 0 ? 'leftOfEstimate' : 'overEstimate')}</span></div>
  </section>`;
};
const week = () => {
  const first = mondayOf(S.day);
  return `<section class="o1"><div class="head week-head"><h2>${first <= 0 && first + 6 >= 0 ? t('thisWeek') : fmt(S.day, { month: 'long', year: 'numeric' })}</h2><span class="line" style="gap:0">${iconBtn('day', S.day - 7, 'back', t('prevWeek'))}${iconBtn('day', S.day + 7, 'next', t('nextWeek'))}</span></div>
    <div class="week">${[0, 1, 2, 3, 4, 5, 6].map(i => { const d = first + i, due = [...new Set(live().filter(x => x.end === d && !isDone(x)).map(x => proj(x.projectId).color))].slice(0, 3);
      return act('day', d, `${fmt(d, { weekday: L() ? 'short' : 'short' })}<b class="n">${noon(d).getDate()}</b><span class="dots">${due.map(c => `<i class="h${c}"></i>`).join('')}</span>`, d === 0 ? 'now' : '', `aria-pressed="${d === S.day}" aria-label="${longDay(d)}"`); }).join('')}</div></section>`;
};
const meetingsOn = d => live().filter(x => x.at && x.end === d).sort((a, b) => a.at.localeCompare(b.at));
const meetings = () => {
  const list = meetingsOn(S.day);
  return `<section class="o3">${head(t('meetings'))}${list.length ? `<ul class="meets">${list.map(x => { const p = proj(x.projectId); return `<li class="${isDone(x) ? 'is-done' : ''}">${num(x.at)}${act('task', x.id, `<span class="name strong">${tx(x.name)}</span><span class="meta"><span class="proj">${mark(p)}${tx(p.name)}</span></span>`)}</li>`; }).join('')}</ul>` : `<p class="muted">${t('noMeetings')}</p>`}</section>`;
};
const waitingBox = () => {
  const list = waiting();
  return `<section class="o5">${head(t('awaiting'))}${list.length ? `<p class="wait-total">${cash(sum(list, x => x.cost))}</p><ul class="rows">${list.map(x => `<li>${act('task', x.id, `<span class="body"><span class="name">${tx(x.name)}</span><span class="meta">${cash(x.cost)}<span>${tx(proj(x.projectId).name)}</span></span></span>`, 'open')}${act('pay', x.id, t('markPaid'), 'btn quiet small', `aria-label="${t('markPaid')}: ${tx(x.name)}"`)}</li>`).join('')}</ul>` : `<p class="muted">${t('awaitingHint')}</p>`}</section>`;
};
const notes = () => `<section class="o6">${head(t('stickyNotes'), act('note', '', icon('plus', 17) + t('addNote'), 'link small'))}${D.notes.length ? `<ul class="notes">${D.notes.map(n => `<li>${act('note', n.id, tx(n.text), `note${n.color}`)}</li>`).join('')}</ul>` : `<p class="muted">${t('stickyHint')}</p>`}</section>`;
const today = () => {
  const now = S.day === 0, lead = now ? running() || nextTask() : null, tasks = live().filter(x => !x.at && x !== lead);
  const late = now ? tasks.filter(isLate) : [], due = tasks.filter(x => x.end === S.day && !isDone(x)), fin = tasks.filter(x => x.end === S.day && isDone(x));
  const lists = group(t('overdue'), late, { cls: 'bad' }) + group(t(now ? 'today' : 'dueThisDay'), due, { due: false }) + group(t('finished'), fin, { due: false });
  const picked = S.size === 'x' && S.sel && byId('tasks', S.sel);
  return `${topBar(S.size === 'c' ? fmt(S.day, { weekday: L() ? 'long' : 'short', day: 'numeric', month: 'long' }) : longDay(S.day), { extra: now ? '' : act('day', 0, t('backToday'), 'btn quiet small') })}
  <div class="cols order"><div class="col">${now ? `<div class="o2">${meter()}</div>` : ''}<div class="o4">${lists || (now ? '' : calm('today', t('emptyDay'), t('emptyDayHint'), act('add', 'task', icon('plus', 18) + t('addTask'), 'btn primary')))}
    <p style="margin-top:12px">${act('go', 'tasks', t('allTasks') + icon('next', 16, 'flip'), 'link')}</p></div></div>
  <div class="col">${picked ? detail(picked, true) : week() + meetings() + waitingBox() + notes()}</div></div>`;
};

/* ── Tasks ─────────────────────────────────────────────────────────────── */
const matches = x => {
  const q = S.q.trim().toLowerCase(), hit = !q || [...x.name, ...proj(x.projectId).name].some(s => s.toLowerCase().includes(q));
  return hit && (S.view === 'board' || S.status === 'all' || x.status === S.status);
};
const openWork = () => {
  const list = D.projects.map(p => ({ p, h: sum(live().filter(x => x.projectId === p.id && !isDone(x)), x => Math.max(0, x.est - spent(x) / 3600)) })).filter(o => o.h > 0).sort((a, b) => b.h - a.h);
  const most = Math.max(1, ...list.map(o => o.h));
  return `<section>${head(t('openWork'))}<ul class="load">${list.map(({ p, h }) => `<li class="h${p.color}"><span class="line">${mark(p)}<span class="grow cut">${tx(p.name)}</span><span>${hours(h)} <span class="muted">${t('hoursLeft')}</span></span></span><span class="bar"><i style="width:${(h / most) * 100}%"></i></span></li>`).join('')}</ul></section>`;
};
const taskList = list => {
  const o = list.filter(x => !isDone(x)), by = (a, b) => a.end - b.end;
  return group(t('overdue'), o.filter(isLate).sort(by), { cls: 'bad' }) + group(t('today'), o.filter(x => x.end === 0), { due: false }) + group(t('upcoming'), o.filter(x => x.end > 0).sort(by)) + group(t('noDueDate'), o.filter(x => x.end === null)) + group(t('done'), list.filter(isDone).sort((a, b) => b.end - a.end));
};
const board = list => `<div class="columns" data-scroll="board">${['toDo', 'inProgress', 'done'].map(s => { const own = list.filter(x => x.status === s);
  return `<section data-drop="${s}" aria-label="${t(s)}"><div class="head"><h2>${t(s)}</h2>${num(own.length)}</div>${own.map(x => `<article class="ticket" draggable="true" data-drag="${x.id}">${act('task', x.id, `<span class="strong">${tx(x.name)}</span><span class="meta"><span class="proj">${mark(proj(x.projectId))}${tx(proj(x.projectId).name)}</span></span>`)}
    <div class="foot"><span class="small ${isLate(x) ? 'bad strong' : 'muted'}">${x.end === null ? '' : dayWord(x.end)}${x.at ? ` ${num(x.at)}` : ''}</span><select class="mini" data-move="${x.id}" aria-label="${t('moveTo')}: ${tx(x.name)}"><option value="">${t('moveTo')}</option>${['toDo', 'inProgress', 'done'].filter(v => v !== s).map(v => `<option value="${v}">${t(v)}</option>`).join('')}</select></div></article>`).join('') || `<p class="muted small" style="padding:8px 6px">${t('emptyColumn')}</p>`}</section>`; }).join('')}</div>`;
const monthStart = () => { const d = noon(0); d.setDate(1); d.setMonth(d.getMonth() + S.month); return d; };
const calendar = list => {
  const first = monthStart(), start = offsetOf(first), lead = (first.getDay() + 6) % 7, days = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate(), monday = mondayOf(0);
  const cells = Array.from({ length: days }, (_, i) => { const d = start + i, own = list.filter(x => x.end === d);
    return act('calDay', d, `<span class="n">${i + 1}</span>${S.size === 'c' ? `<span class="dots">${own.slice(0, 3).map(x => `<i class="h${proj(x.projectId).color}"></i>`).join('')}</span>` : own.slice(0, 2).map(x => `<em class="cut h${proj(x.projectId).color} ${isDone(x) ? 'is-done' : ''}">${tx(x.name)}</em>`).join('') + (own.length > 2 ? `<span class="muted">${num('+' + (own.length - 2))}</span>` : '')}`, d === 0 ? 'now' : '', `aria-pressed="${d === S.calDay}" aria-label="${longDay(d)}, ${t('tasks')}: ${own.length}"`); }).join('');
  return `<div class="head"><h2>${first.toLocaleDateString(locale(), { month: 'long', year: 'numeric' })}</h2><span class="line" style="gap:0">${iconBtn('month', S.month - 1, 'back', t('prevMonth'))}${iconBtn('month', S.month + 1, 'next', t('nextMonth'))}</span></div>
  <div class="month">${[0, 1, 2, 3, 4, 5, 6].map(i => `<span>${fmt(monday + i, { weekday: 'short' })}</span>`).join('')}${'<i></i>'.repeat(lead)}${cells}${'<i></i>'.repeat((7 - (lead + days) % 7) % 7)}</div>`;
};
const calendarDay = list => { const own = list.filter(x => x.end === S.calDay);
  return `<section>${head(longDay(S.calDay))}${own.length ? `<ul class="rows">${own.map(x => row(x, { due: false })).join('')}</ul>` : `<p class="muted">${t('emptyDay')}</p>${act('add', 'task', icon('plus', 17) + t('addTask'), 'link')}`}</section>`; };
const tasksScreen = () => {
  const list = live().filter(matches), picked = S.size === 'x' && S.view !== 'board' && S.sel && byId('tasks', S.sel);
  const main = S.view === 'board' ? board(list) : S.view === 'calendar' ? calendar(list) : taskList(list);
  const tools = `<div class="tools">${seg('view', S.view, [['list', t('list')], ['board', t('board')], ['calendar', t('calendar')]])}<label class="field">${icon('find', 19)}<input id="q" type="search" data-model="q" value="${esc(S.q)}" placeholder="${t('search')}" aria-label="${t('search')}" autocomplete="off"></label>${S.view === 'board' ? '' : chips('status', S.status, ['all', 'toDo', 'inProgress', 'done'].map(k => [k, t(k)]))}</div>`;
  const empty = calm('find', t('noResults'), t('noResultsHint'), act('clear', '', t('clearFilters'), 'btn quiet'));
  if (S.view === 'board') return topBar(t('tasks'), { find: false }) + tools + (list.length ? main : empty);
  return `${topBar(t('tasks'), { find: false })}<div class="cols"><div>${tools}${list.length || S.view === 'calendar' ? main : empty}</div><div class="col">${picked ? detail(picked, true) : S.view === 'calendar' ? calendarDay(list) : S.size === 'x' ? openWork() : ''}</div></div>`;
};

/* ── Projects ──────────────────────────────────────────────────────────── */
const deadlineLine = () => {
  const list = D.projects.filter(p => p.status === 'active' && p.end !== null && p.end >= 0 && p.end <= 30).sort((a, b) => a.end - b.end);
  if (!list.length || S.size === 'c') return '';
  let last = -99, crowded = false;
  const spots = list.map(p => { const at = Math.max(3, (p.end / 30) * 84 + 2), above = at - last < 21; last = above ? last : at; crowded ||= above; return { p, at, above }; });
  return `<section class="ahead">${head(t('deadlines'))}<ol class="${crowded ? 'two' : ''}">${spots.map(({ p, at, above }) => `<li class="h${p.color} ${above ? 'above' : ''}" style="inset-inline-start:${at}%">${act('project', p.id, `<span class="strong cut" style="display:block">${tx(p.name)}</span><span class="small muted" style="display:block">${shortDay(p.end)}</span>`)}</li>`).join('')}</ol></section>`;
};
const projectsScreen = () => {
  const q = S.pq.trim().toLowerCase(), list = D.projects.filter(p => (S.pfilter === 'all' || p.status === S.pfilter) && (!q || [...p.name, ...p.customer].some(s => s.toLowerCase().includes(q)))).sort((a, b) => (a.end ?? 1e9) - (b.end ?? 1e9));
  return `${topBar(t('projects'), { find: false })}${deadlineLine()}
  <div class="tools">${seg('pfilter', S.pfilter, ['active', 'completed', 'all'].map(k => [k, t(k)]))}<label class="field">${icon('find', 19)}<input id="pq" type="search" data-model="pq" value="${esc(S.pq)}" placeholder="${t('searchProjects')}" aria-label="${t('searchProjects')}" autocomplete="off"></label>${act('add', 'project', icon('plus', 18) + t('newProject'), 'btn quiet new')}</div>
  ${list.length ? `<ul class="grid">${list.map(p => { const s = totals(p); return `<li>${act('project', p.id, `<span class="cover">${icon(p.icon, 124)}</span><span class="in"><strong>${tx(p.name)}</strong><span class="muted">${tx(p.customer)}</span><span style="flex:1"></span><span class="bar"><i style="width:${s.progress * 100}%"></i></span><span class="line"><span>${num(`${s.done}/${s.all.length}`)} <span class="muted">${t('tasksDone')}</span></span></span><span class="line foot"><span class="when ${p.status === 'active' && p.end !== null && p.end < 0 ? 'bad' : 'muted'}">${p.end === null ? t('notSet') : `${icon('today', 16)}<span>${dayWord(p.end)}</span>`}</span>${s.unpaid ? `<span>${cash(s.unpaid)} <span class="muted">${t('unpaid')}</span></span>` : `<span class="good">${s.cost ? t('paid') : ''}</span>`}</span></span>`, `card h${p.color}`)}</li>`; }).join('')}</ul>`
    : calm('find', t('noResults'), t('noResultsHint'), act('clear', '', t('clearFilters'), 'btn quiet'))}`;
};
const projectScreen = () => {
  const p = proj(S.project), s = totals(p), shown = s.all.filter(x => !x.archived), people = D.members.filter(m => m.projectId === p.id);
  const timed = s.all.filter(x => x.est && spent(x) >= 60), most = Math.max(1, ...timed.map(x => Math.max(x.est, spent(x) / 3600)));
  const picked = S.size === 'x' && S.sel && byId('tasks', S.sel)?.projectId === p.id && byId('tasks', S.sel);
  const side = `<section>${head(t('about'))}<p>${tx(p.description) || `<span class="muted">${t('notSet')}</span>`}</p></section>
    ${timed.length ? `<section>${head(t('timeByTask'))}<ul class="versus h${p.color}">${timed.map(x => `<li><span class="line small"><span class="cut">${tx(x.name)}</span><span class="${spent(x) / 3600 > x.est ? 'bad' : ''}">${num(hm(spent(x)))} <span class="muted">/ ${hours(x.est)}</span></span></span><span class="bar" style="width:${(x.est / most) * 100}%"><i style="width:${Math.min(100, spent(x) / 36 / x.est)}%"></i></span></li>`).join('')}</ul></section>` : ''}
    ${people.length ? `<section>${head(t('members'))}<ul class="rows">${people.map(m => `<li style="min-height:56px;gap:12px"><span class="avatar">${esc(initials(m.name))}</span><span class="grow">${tx(m.name)}</span><span class="muted small">${tx(m.role)}</span></li>`).join('')}</ul></section>` : ''}`;
  return `${topBar(t('projects'), { back: iconBtn('go', 'projects', 'back', t('back')) }).replace('<h1 tabindex="-1">', '<h1 tabindex="-1" class="muted" style="font-size:16px;font-weight:500">')}
  <div class="hero">${mark(p, 'big')}<div><h1 tabindex="-1">${tx(p.name)}</h1><p class="muted">${tx(p.customer)}</p></div><span class="line wrap">${act('invoice', p.id, icon('doc', 18) + t('invoice'), 'btn quiet')}${act('editProject', p.id, icon('edit', 18) + t('edit'), 'btn quiet')}${act('addTo', p.id, icon('plus', 18) + t('addTask'), 'btn primary')}</span></div>
  <div class="cols"><div class="col"><section><div class="totals">${[['totalCost', s.cost], ['paid', s.paid], ['unpaid', s.unpaid]].map(([k, v]) => `<div><span class="muted">${t(k)}</span>${cash(v)}</div>`).join('')}<div><span class="muted">${t('due')}</span><span class="n" style="direction:inherit">${p.end === null ? t('notSet') : dayWord(p.end)}</span></div></div>${s.cost ? `<div class="split" aria-hidden="true"><i style="width:${(s.paid / s.cost) * 100}%" ${s.paid ? '' : 'hidden'}></i><i></i></div>` : ''}</section>
  <div>${shown.length ? group(t('open'), shown.filter(x => !isDone(x)), { project: false }) + group(t('done'), shown.filter(isDone), { project: false }) : s.all.length ? calm('archive', t('completed'), t('archiveSub'), act('more', 'archive', t('archive'), 'btn quiet')) : calm('tasks', t('noTasks'), t('noTasksHint'), act('addTo', p.id, icon('plus', 18) + t('addTask'), 'btn primary'))}</div></div>
  <div class="col">${picked ? detail(picked, true) : side}</div></div>`;
};

/* ── Money ─────────────────────────────────────────────────────────────── */
const chart = () => {
  const data = [...D.past, [sum(records('income'), r => r.amount), sum(records('expense'), r => r.amount)]], most = Math.max(...data.flat(), 1);
  const name = i => { const d = noon(0); d.setDate(1); d.setMonth(d.getMonth() - 5 + i); return d.toLocaleDateString(locale(), { month: 'short' }); };
  if (S.hide) return `<section>${head(t('lastSix'))}<p class="muted">${t('amountsHidden')}</p></section>`;
  return `<section><div class="head wrap"><h2>${t('lastSix')}</h2><span class="key"><span>${t('income')}</span><span>${t('expenses')}</span></span></div>
  <div class="chart">${data.map(([a, b], i) => `<button type="button" class="${i === 5 ? 'now' : ''}" aria-label="${name(i)}: ${t('income')} ${amount(a)}, ${t('expenses')} ${amount(b)}"><i style="height:${(a / most) * 100}%"></i><i style="height:${(b / most) * 100}%"></i><small>${name(i)}</small><span class="tip">${t('income')} ${num(amount(a))}<br>${t('expenses')} ${num(amount(b))}</span></button>`).join('')}</div>
  <details><summary>${t('showTable')}</summary><table><thead><tr><th>${t('month')}</th><th>${t('income')}</th><th>${t('expenses')}</th><th>${t('net')}</th></tr></thead><tbody>${data.map(([a, b], i) => `<tr><td>${name(i)}</td><td>${num(amount(a))}</td><td>${num(amount(b))}</td><td>${num(amount(a - b))}</td></tr>`).join('')}</tbody></table></details></section>`;
};
const walletRows = () => `<ul class="rows">${D.wallets.map(w => `<li style="min-height:62px;gap:12px"><span class="rec-icon">${icon(w.type, 20)}</span><span class="grow">${tx(w.name)}</span><span class="strong">${cash(balance(w))}</span></li>`).join('')}</ul>`;
const moneyScreen = () => {
  const i = sum(records('income'), r => r.amount), e = sum(records('expense'), r => r.amount), kind = S.ledger, list = records(kind), total = kind === 'income' ? i : e;
  const cats = D.categories.filter(c => c.kind === kind).map(c => ({ c, v: sum(list.filter(r => r.cat === c.id), r => r.amount) })).filter(o => o.v).sort((a, b) => b.v - a.v);
  return `${topBar(t('money'))}<div class="cols"><div class="col">
  <section><p class="muted">${t('netBalance')}</p><p class="balance">${cash(i - e)}</p><div class="pair"><p>${cash(i)} <span class="muted">${t('income')}</span></p><p>${cash(e)} <span class="muted">${t('expenses')}</span></p></div></section>
  ${chart()}${S.size === 'x' ? '' : waitingBox()}
  <section><div class="line wrap" style="justify-content:space-between">${seg('ledger', kind, [['income', t('income')], ['expense', t('expenses')]])}${act('add', kind, icon('plus', 17) + t('add'), 'link')}</div>
  ${list.length ? `<ul class="cats" aria-label="${t('byCategory')}">${cats.map(({ c, v }) => `<li><span class="line"><span>${tx(c.name)}</span>${cash(v)}</span><span class="bar"><i style="width:${(v / total) * 100}%;background:var(--chart-${kind})"></i></span></li>`).join('')}</ul>
  <ul class="rows">${list.map(r => { const c = byId('categories', r.cat); return `<li>${act('record', r.id, `<span class="rec-icon">${icon(c.icon, 19)}</span><span class="body"><span class="name">${tx(r.title)}</span><span class="meta"><span>${dayWord(recordDay(r))}</span><span>${tx(byId('wallets', r.wallet).name)}</span>${r.taskId ? `<span>${t('fromTask')}</span>` : ''}</span></span><span class="strong ${kind === 'income' ? 'good' : ''}">${cash(r.amount)}</span>`, 'open')}</li>`; }).join('')}</ul>` : `<p class="muted" style="margin-top:16px">${t('noRecords')}</p>`}</section></div>
  <div class="col">${S.size === 'x' ? waitingBox() : ''}<section>${head(t('wallets'), cash(sum(D.wallets, balance)))}${walletRows()}</section>
  <section>${head(t('rates'))}<p>${num('1 USD = 50.00 EGP')}<br>${num('1 USD = 3.75 SAR')}</p><p class="small muted">${t('ratesNote')}</p></section></div></div>`;
};

/* ── More ──────────────────────────────────────────────────────────────── */
const MORE = [['wallets', 'money', 'walletsSub'], ['categories', 'tag', 'categoriesSub'], ['archive', 'archive', 'archiveSub'], ['account', 'person', 'accountSub'], ['settings', 'gear', 'settingsSub']];
const toggle = (key, on, label) => act('toggle', key, '<i></i>', 'switch', `role="switch" aria-checked="${on}" aria-label="${label}"`);
const setRow = (label, control, sub = '') => `<li><span class="grow">${label}${sub ? `<span class="small muted" style="display:block">${sub}</span>` : ''}</span>${control}</li>`;
const morePages = {
  wallets: () => `<p class="muted">${t('total')}</p><p class="balance" style="margin-bottom:16px">${cash(sum(D.wallets, balance))}</p>${walletRows()}`,
  categories: () => ['income', 'expense'].map(k => `<section class="set">${head(t(k === 'income' ? 'income' : 'expenses'))}<ul>${D.categories.filter(c => c.kind === k).map(c => `<li><span class="rec-icon">${icon(c.icon, 19)}</span><span class="grow">${tx(c.name)}</span>${cash(sum(D.records.filter(r => r.cat === c.id), r => r.amount))}</li>`).join('')}</ul></section>`).join(''),
  archive: () => { const a = D.tasks.filter(x => x.archived); return a.length ? `<ul class="rows">${a.map(x => `<li style="min-height:68px"><span class="grow"><span class="strong">${tx(x.name)}</span><span class="meta"><span class="proj">${mark(proj(x.projectId))}${tx(proj(x.projectId).name)}</span>${cash(x.cost)}</span></span>${act('restore', x.id, t('restore'), 'btn quiet small', `aria-label="${t('restore')}: ${tx(x.name)}"`)}</li>`).join('')}</ul>` : calm('archive', t('noArchive'), t('archiveSub')); },
  account: () => `<div class="sync"><h2>${t('accountSub')}</h2><p class="muted" style="margin:6px 0 18px">${t('accountText')}</p><span class="line wrap">${act('sample', '', t('createAccount'), 'btn primary')}${act('sample', '', t('signIn'), 'btn quiet')}</span></div>`,
  settings: () => { const s = S.set, sw = (k, label, sub) => setRow(t(label), toggle(k, s[k], t(label)), sub ? t(sub) : ''), box = (title, rows) => `<section class="set"><h2>${t(title)}</h2><ul>${rows}</ul></section>`;
    return box('general', setRow(t('language'), seg('lang', S.lang, [['en', 'English'], ['ar', 'العربية']])) + setRow(t('darkMode'), toggle('dark', S.dark, t('darkMode'))))
      + box('money', setRow(t('currency'), seg('currency', S.currency, [['USD', 'USD'], ['EGP', 'EGP'], ['SAR', 'SAR']])) + setRow(t('hourCost'), cash(s.hour)))
      + box('privacy', sw('lock', 'lockApp', 'lockSub') + setRow(t('hideAmounts'), toggle('hide', S.hide, t('hideAmounts'))))
      + box('reminders', sw('brief', 'brief', 'briefSub') + sw('onTime', 'onTime')) + box('modules', sw('tasks', 'tasksModule') + sw('expenses', 'expensesModule')) + box('invoices', sw('printHour', 'printHour') + sw('printTime', 'printTime'))
      + box('data', `<li>${act('sample', '', t('exportDb'), 'link')}</li><li>${act('sample', '', t('importDb'), 'link')}</li><li>${act('sample', '', t('resetAll'), 'link bad')}</li>`); },
};
const moreScreen = () => {
  const x = S.size === 'x', page = S.more || (x ? 'wallets' : null);
  const menu = `<ul class="menu">${MORE.map(([k, glyph, sub]) => `<li>${act('more', k, `<span class="rec-icon">${icon(glyph, 20)}</span><span class="body"><span class="strong">${t(k)}</span><span class="small muted">${t(sub)}</span></span>${x ? '' : icon('next', 18, 'flip muted')}`, '', x && page === k ? 'aria-current="page"' : '')}</li>`).join('')}</ul>`;
  if (x) return `${topBar(t('more'))}<div class="more">${menu}<section><h2 style="font-size:20px;margin-bottom:16px">${t(page)}</h2>${morePages[page]()}</section></div>`;
  return page ? `${topBar(t(page), { back: iconBtn('more', '', 'back', t('back')) })}${morePages[page]()}` : topBar(t('more')) + menu;
};

/* ── Sheets ────────────────────────────────────────────────────────────── */
const sheet = (title, content, { foot = '', wide = false } = {}) => `<div class="over-all" data-overlay><div class="sheet ${wide ? 'wide' : ''}" role="dialog" aria-modal="true" aria-label="${title}"><div class="bar-top"><h2>${title}</h2>${iconBtn('close', '', 'x', t('close'))}</div><div class="content" data-scroll="sheet">${content}</div>${foot}</div></div>`;
const input = (name, label, { type = 'text', value = '', half = false, extra = '' } = {}) => { const bad = S.sheet.errors?.includes(name);
  return `<label class="${half ? 'half' : ''}">${label}<input id="f-${name}" name="${name}" type="${type}" value="${esc(value)}" autocomplete="off" ${bad ? `aria-invalid="true" aria-describedby="e-${name}"` : ''} ${extra}>${bad ? `<span class="err" id="e-${name}">${t('required')}</span>` : ''}</label>`; };
const select = (name, label, options, value, half) => `<label class="${half ? 'half' : ''}">${label}<select id="f-${name}" name="${name}">${options.map(([v, text]) => `<option value="${v}" ${v === value ? 'selected' : ''}>${text}</option>`).join('')}</select></label>`;
const radios = (name, label, options, value) => `<fieldset style="border:0;margin:0;padding:0"><legend class="lab" style="padding:0">${label}</legend><div class="pick">${options.map(([v, html, cls, title]) => `<label><input type="radio" name="${name}" value="${v}" aria-label="${title}" ${String(v) === String(value) ? 'checked' : ''}><span class="${cls}">${html}</span></label>`).join('')}</div></fieldset>`;
const TYPES = ['task', 'meeting', 'project', 'income', 'expense'];
const formSheet = () => {
  const { kind, id, f } = S.sheet, sign = CURRENCIES[S.currency].sign;
  let fields = '';
  if (kind === 'task' || kind === 'meeting') {
    const people = D.members.filter(m => m.projectId === f.projectId);
    fields = input('name', t(kind === 'task' ? 'taskName' : 'meetingName'), { value: f.name }) + select('projectId', t('project'), D.projects.filter(p => p.status === 'active' || p.id === f.projectId).map(p => [p.id, tx(p.name)]), f.projectId)
      + input('end', t(kind === 'task' ? 'due' : 'date'), { type: 'date', value: f.end, half: true }) + (kind === 'meeting' ? input('at', t('time'), { type: 'time', value: f.at, half: true }) : input('est', t('estimate'), { type: 'number', value: f.est, half: true, extra: 'min="0" step="0.5" inputmode="decimal"' })
        + input('rate', `${t('hourlyRate')} (${sign})`, { type: 'number', value: f.rate, half: true, extra: 'min="0" step="any" inputmode="decimal"' }) + input('cost', `${t('cost')} (${sign})`, { type: 'number', value: f.cost, half: true, extra: 'min="0" step="any" inputmode="decimal"' }) + `<p class="small muted" id="cost-hint" style="margin-top:-8px"></p>`)
      + `<details ${f.open ? 'open' : ''}><summary>${t('moreOptions')}</summary><div class="form" style="margin-top:4px"><label>${t('details')}<textarea id="f-details" name="details">${esc(f.details)}</textarea></label>${kind === 'task' ? radios('type', t('type'), ['newFeature', 'bug', 'enhancement'].map(k => [k, t(k), 'word', t(k)]), f.type) : ''}
        ${people.length ? `<fieldset style="border:0;margin:0;padding:0"><legend class="lab" style="padding:0">${t('assignees')}</legend><div class="pick">${people.map(m => `<label><input type="checkbox" name="people" value="${m.id}" ${f.people.includes(m.id) ? 'checked' : ''}><span class="word">${tx(m.name)}</span></label>`).join('')}</div></fieldset>` : ''}</div></details>`;
  } else if (kind === 'project') {
    fields = input('name', t('projectName'), { value: f.name }) + input('customer', t('customer'), { value: f.customer, half: true }) + input('end', t('endDate'), { type: 'date', value: f.end, half: true }) + `<label>${t('about')}<textarea id="f-description" name="description">${esc(f.description)}</textarea></label>`
      + radios('color', t('colour'), [0, 1, 2, 3].map(i => [i, '', `dot h${i}`, `${t('colour')} ${i + 1}`]), f.color) + radios('icon', t('cover'), COVERS.map((k, i) => [k, icon(k), '', `${t('cover')} ${i + 1}`]), f.icon);
  } else {
    fields = input('amount', `${t('amount')} (${sign})`, { type: 'number', value: f.amount, extra: 'min="0" step="any" inputmode="decimal"' }) + input('title', t('titleField'), { value: f.title }) + input('date', t('date'), { type: 'date', value: f.date, half: true }) + select('cat', t('category'), D.categories.filter(c => c.kind === kind).map(c => [c.id, tx(c.name)]), f.cat, true) + select('wallet', t('wallet'), D.wallets.map(w => [w.id, tx(w.name)]), f.wallet);
  }
  const picker = id ? '' : seg('kind', kind, TYPES.map(k => [k, t(k === 'income' ? 'incomeOne' : k)]), 'full');
  const foot = S.sheet.ask ? `<div class="foot"><strong class="grow">${t('discardQ')}</strong>${act('discard', '', t('discard'), 'btn danger')}${act('keep', '', t('keepEditing'), 'btn quiet')}</div>`
    : `<div class="foot"><button class="btn primary" form="form">${t(id ? 'save' : 'create')}</button>${id ? act('remove', id, t('delete'), 'btn danger') : kind === 'task' ? act('voice', '', icon('mic', 18) + t('speak'), 'btn text') : ''}</div>`;
  return sheet(t(`${id ? 'edit' : 'new'}_${kind}`), `${picker}<form class="form" id="form" novalidate>${fields}</form>`, { foot });
};
const SHEETS = {
  form: formSheet,
  task: () => { const x = byId('tasks', S.sheet.id); return sheet(tx(x.name), detail(x, false)); },
  pay: () => { const x = byId('tasks', S.sheet.id); return sheet(t('receivedIn'), `<p class="muted" style="margin-bottom:8px">${tx(x.name)}, ${cash(x.cost)}</p><ul class="rows choices">${D.wallets.map(w => `<li>${act('payInto', w.id, `<span class="rec-icon">${icon(w.type, 20)}</span><span class="body strong">${tx(w.name)}</span><span class="muted">${cash(balance(w))}</span>`, 'open')}</li>`).join('')}</ul>`); },
  note: () => { const { id, f } = S.sheet; return sheet(t(id ? 'editNote' : 'addNote'), `<form class="form" id="form" novalidate><label>${t('noteText')}<textarea id="f-text" name="text" rows="4" ${S.sheet.errors ? 'aria-invalid="true"' : ''}>${esc(f.text)}</textarea>${S.sheet.errors ? `<span class="err">${t('required')}</span>` : ''}</label>${radios('color', t('colour'), [0, 1, 2].map(i => [i, '', `note${i}`, `${t('colour')} ${i + 1}`]), f.color)}</form>`, { foot: S.sheet.ask ? `<div class="foot"><strong class="grow">${t('discardQ')}</strong>${act('discard', '', t('discard'), 'btn danger')}${act('keep', '', t('keepEditing'), 'btn quiet')}</div>` : `<div class="foot"><button class="btn primary" form="form">${t('save')}</button>${id ? act('remove', id, t('delete'), 'btn danger') : ''}</div>` }); },
  search: () => { const q = S.sheet.q.trim().toLowerCase(), hit = o => o.name.some(s => s.toLowerCase().includes(q)), ps = D.projects.filter(hit).slice(0, 4), ts = live().filter(hit).slice(0, 6);
    return sheet(t('search'), `<label class="field">${icon('find', 19)}<input id="sq" type="search" data-model="sheet.q" value="${esc(S.sheet.q)}" aria-label="${t('search')}" autocomplete="off"></label><ul class="rows choices" style="margin-top:12px">${ps.map(p => `<li>${act('project', p.id, `${mark(p, 'mid')}<span class="body"><span class="strong">${tx(p.name)}</span><span class="meta">${tx(p.customer)}</span></span>`, 'open')}</li>`).join('')}${ts.map(x => `<li>${act('task', x.id, `<span class="rec-icon">${icon(isDone(x) ? 'check' : 'tasks', 19)}</span><span class="body"><span class="name">${tx(x.name)}</span><span class="meta">${tx(proj(x.projectId).name)}</span></span>`, 'open')}</li>`).join('')}</ul>${ps.length + ts.length ? '' : `<p class="muted" style="padding:16px 0">${t('noResults')}</p>`}`); },
  voice: () => sheet(t('listening'), `<div class="voice"><div class="wave" aria-hidden="true">${[14, 26, 44, 30, 58, 38, 66, 48, 28, 52, 34, 20, 40, 24, 12].map(h => `<i style="height:${h}px"></i>`).join('')}</div><p class="small muted">${t('heard')}</p><p style="font-size:18px;margin:6px 0 20px">${tx(VOICE_SAMPLE.said)}</p></div><h3>${tx(VOICE_SAMPLE.name)}</h3><ul class="subs">${VOICE_SAMPLE.sub.map(s => `<li><span class="check"><i></i></span>${tx(s)}</li>`).join('')}</ul>`, { foot: `<div class="foot">${act('useVoice', '', t('useThis'), 'btn primary')}</div>` }),
  invoice: () => { const p = proj(S.sheet.id), s = totals(p), priced = s.all.filter(x => x.cost);
    return sheet(t('invoice'), `<div class="paper"><p class="muted">${t('invoiceFor')}</p><h2 style="font-size:22px">${tx(p.customer)}</h2><p>${tx(p.name)}, ${fmt(0, { day: 'numeric', month: 'long', year: 'numeric' })}</p><table style="margin-top:18px"><thead><tr><th>${t('task')}</th>${S.set.printTime ? `<th>${t('time')}</th>` : ''}<th>${t('cost')}</th></tr></thead><tbody>${priced.map(x => `<tr><td>${tx(x.name)}${x.paid ? ` <span class="good small">${t('paid')}</span>` : ''}</td>${S.set.printTime ? `<td>${num(hm(spent(x)))}</td>` : ''}<td>${cash(x.cost)}</td></tr>`).join('')}</tbody></table><div class="totals">${[['total', s.cost], ['paid', s.paid], ['remaining', s.unpaid]].map(([k, v]) => `<div><span class="muted">${t(k)}</span>${cash(v)}</div>`).join('')}</div></div>`, { wide: true, foot: `<div class="foot">${act('sample', '', t('savePdf'), 'btn primary')}${act('sample', '', t('share'), 'btn quiet')}${act('sample', '', t('print'), 'btn quiet')}</div>` }); },
};

/* ── Frame ─────────────────────────────────────────────────────────────── */
const SCREENS = { today, tasks: tasksScreen, projects: projectsScreen, project: projectScreen, money: moneyScreen, more: moreScreen };
const NAV = ['today', 'tasks', 'projects', 'money', 'more'];
const current = k => (S.screen === k || (k === 'projects' && S.screen === 'project') || (k === 'today' && S.screen === 'tasks' && S.size === 'c') ? 'aria-current="page"' : '');
const sideNav = () => `<nav class="side-nav"><div class="brand"><span>${icon('check', 20)}</span><b>Smart Planner</b></div>${act('add', '', icon('plus', 20) + (S.size === 'x' ? t('add') : ''), 'btn primary', `aria-label="${t('add')}"`)}${NAV.map(k => act('go', k, icon(k) + t(k), 'nav-item', current(k))).join('')}
  ${S.size === 'x' ? `<h2>${t('projects')}</h2>${D.projects.filter(p => p.status === 'active').map(p => act('project', p.id, `${mark(p)}<span class="cut grow">${tx(p.name)}</span>`, 'nav-item', S.screen === 'project' && S.project === p.id ? 'aria-current="page"' : '')).join('')}` : ''}</nav>`;
const tabs = () => `<nav class="tabs">${['today', 'projects'].map(k => act('go', k, icon(k, 23) + t(k), '', current(k))).join('')}${act('add', '', `<span>${icon('plus', 24)}</span>`, 'plus', `aria-label="${t('add')}"`)}${['money', 'more'].map(k => act('go', k, icon(k, 23) + t(k), '', current(k))).join('')}</nav>`;
const strip = () => { const b = (k, v, label) => `<button type="button" data-pref="${k}" data-v="${v}" aria-pressed="${String(S[k]) === String(v)}">${label}</button>`;
  $('#strip').className = `strip ${S.dark ? 'dark' : ''}`; $('#strip').dir = L() ? 'rtl' : 'ltr';
  $('#strip').innerHTML = `<p>${t('prototype')}</p><div class="device" role="group">${b('device', 'desktop', t('desktop'))}${b('device', 'phone', t('phone'))}</div><div role="group">${b('lang', 'en', 'English')}${b('lang', 'ar', 'العربية')}</div><div role="group">${b('dark', false, t('light'))}${b('dark', true, t('dark'))}</div>`; };

let lastPlace = '', lastSheet = null, returnTo = null;
const keyOf = el => (el?.id ? `#${el.id}` : el?.dataset?.act ? `[data-act="${el.dataset.act}"][data-v="${CSS.escape(el.dataset.v)}"]` : el?.dataset?.move ? `[data-move="${el.dataset.move}"]` : null);
function render() {
  const app = $('#app'), stage = $('#stage');
  document.documentElement.lang = S.lang;
  stage.className = `stage ${S.dark ? 'dark' : ''} ${S.device === 'phone' && innerWidth > 600 ? 'framed' : ''}`;
  app.lang = S.lang; app.dir = L() ? 'rtl' : 'ltr';
  const w = app.clientWidth; S.size = w < 600 ? 'c' : w < 1024 ? 'm' : 'x';
  if (S.size === 'x' && S.sheet?.type === 'task' && inSide()) { S.sel = S.sheet.id; S.sheet = null; }
  const place = [S.screen, S.project, S.more, S.size].join(), samePlace = place === lastPlace, sameSheet = !!S.sheet && S.sheet.type === lastSheet;
  const kept = $$('[data-scroll]', app).map(el => [el.dataset.scroll, el.scrollTop, el.scrollLeft]), active = app.contains(document.activeElement) ? document.activeElement : null, key = keyOf(active), caret = active?.type === 'search' ? active.selectionStart : null, table = !!$('.cols details[open]', app);
  if (S.sheet && !lastSheet) returnTo = key;
  app.className = `app ${S.size} ${S.dark ? 'dark' : ''} ${sameSheet ? 'still' : ''}`;
  app.innerHTML = `<div class="shell" ${S.sheet ? 'inert' : ''}><a class="skip" href="#page">${t('skip')}</a>${S.size === 'c' ? '' : sideNav()}<main class="scroll" id="page" tabindex="-1" data-scroll="page"><div class="page">${SCREENS[S.screen]()}</div></main>${S.size === 'c' ? tabs() : ''}</div>${S.sheet ? SHEETS[S.sheet.type]() : ''}<div role="status">${S.toast ? `<div class="toast"><span>${S.toast.text}</span>${S.toast.undo ? act('undo', '', t('undo')) : ''}</div>` : ''}</div>`;
  for (const [name, y, x] of kept) { const el = $(`[data-scroll="${name}"]`, app); if (el && (name === 'page' ? samePlace : name === 'sheet' ? sameSheet : true)) { el.scrollTop = y; el.scrollLeft = x; } }
  if (table && samePlace) $('.cols details', app)?.setAttribute('open', '');
  if (S.sheet && !sameSheet) ($('.sheet input:not([type=radio]), .sheet textarea', app) || $('.sheet button', app)).focus({ preventScroll: true });
  else {
    const want = !S.sheet && lastSheet ? returnTo : key, el = want && $(want, S.sheet ? $('.sheet', app) : app);
    if (el) { el.focus({ preventScroll: true }); if (caret !== null && el.type === 'search') el.setSelectionRange(caret, caret); }
    else if (active || (!S.sheet && lastSheet)) (samePlace && S.sheet ? $('.sheet button', app) : $('h1', app))?.focus({ preventScroll: true });
  }
  lastPlace = place; lastSheet = S.sheet?.type ?? null;
  strip(); costHint(); savePrefs();
}

/* ── Actions ───────────────────────────────────────────────────────────── */
const inSide = () => S.size === 'x' && (S.screen === 'today' || (S.screen === 'tasks' && S.view !== 'board') || (S.screen === 'project' && byId('tasks', S.sheet?.id ?? S.sel)?.projectId === S.project));
let toastTimer, undoState = null, serial = 100;
const toast = (key, undo) => { S.toast = { text: t(key), undo }; clearTimeout(toastTimer); toastTimer = setTimeout(() => { S.toast = null; $('.toast')?.remove(); }, undo ? 6000 : 2600); };
const change = (key, fn) => { undoState = { D: clone(D), run: S.run && { ...S.run } }; fn(); toast(key, true); };
const stopTimer = () => { const x = running(); if (x) { x.spent = spent(x); S.last = x.id; } S.run = null; };
const setStatus = (x, status) => { if (status === 'done' && S.run?.id === x.id) stopTimer(); x.status = status; if (status !== 'done' && x.paid) { x.paid = false; D.records = D.records.filter(r => r.taskId !== x.id); } };
const go = (screen, extra = {}) => Object.assign(S, { screen, sel: null, sheet: null, more: null }, extra);
const openForm = (kind, id = null, preset = {}) => {
  const rate = CURRENCIES[S.currency].rate, out = v => (v ? +(v * rate).toFixed(2) : ''), day = S.screen === 'tasks' && S.view === 'calendar' ? S.calDay : S.screen === 'today' ? S.day : 0;
  if (!D.projects.length && (kind === 'task' || kind === 'meeting')) kind = 'project'; // work needs a project first
  let f = { name: '', projectId: S.screen === 'project' ? S.project : D.projects[0]?.id, end: iso(day), at: '16:00', est: 1, rate: out(S.set.hour), cost: out(S.set.hour), details: '', type: 'newFeature', people: [], sub: [] };
  if (kind === 'project') f = { name: '', customer: '', description: '', end: iso(14), color: D.projects.length % 4, icon: 'globe' };
  if (kind === 'income' || kind === 'expense') f = { title: '', amount: '', date: iso(0), cat: D.categories.find(c => c.kind === kind).id, wallet: 'w1' };
  if (id && (kind === 'task' || kind === 'meeting')) { const x = byId('tasks', id); f = { ...f, name: x.name[L()], projectId: x.projectId, end: x.end === null ? '' : iso(x.end), at: x.at || '', est: x.est, rate: out(x.rate), cost: out(x.cost), details: x.details?.[L()] || '', type: x.type, people: x.people, sub: x.sub }; }
  if (id && kind === 'project') { const p = proj(id); f = { name: p.name[L()], customer: p.customer[L()], description: p.description[L()], end: p.end === null ? '' : iso(p.end), color: p.color, icon: p.icon }; }
  if (id && (kind === 'income' || kind === 'expense')) { const r = byId('records', id); f = { title: r.title[L()], amount: out(r.amount), date: iso(recordDay(r)), cat: r.cat, wallet: r.wallet }; }
  S.sheet = { type: 'form', kind, id, f: { ...f, ...preset }, dirty: false };
};
const readForm = () => { const form = $('#form'); if (!form) return; const d = new FormData(form); S.sheet.f = { ...S.sheet.f, ...Object.fromEntries(d) }; if ($('[name=people]', form)) S.sheet.f.people = d.getAll('people'); S.sheet.f.open = !!$('details[open]', form); };
const closeSheet = () => { if (S.sheet?.dirty) { readForm(); S.sheet.ask = true; } else S.sheet = null; };
// Text typed in one language replaces only that language's version.
const both = (text, old) => { if (!old) return [text, text]; const pair = [...old]; if (pair[L()] !== text) pair[L()] = text; return pair; };
const costHint = () => { const el = $('#cost-hint'), form = $('#form'); if (!el || !form) return; const h = +form.est.value || 0, r = +form.rate.value || 0; el.innerHTML = h && r ? `${t('costHint')} ${num(`${+(h * r).toFixed(2)}`)}` : ''; };
const submit = () => {
  readForm(); const { type, kind, id, f } = S.sheet, inUsd = v => (+v || 0) / CURRENCIES[S.currency].rate;
  if (type === 'note') {
    if (!f.text.trim()) { S.sheet.errors = ['text']; return; }
    change('mSaved', () => { if (id) Object.assign(byId('notes', id), { text: both(f.text.trim(), byId('notes', id).text), color: +f.color }); else D.notes.push({ id: `n${serial++}`, text: both(f.text.trim()), color: +f.color }); });
    S.sheet = null; return;
  }
  const record = kind === 'income' || kind === 'expense', must = record ? ['amount', 'title', 'date'] : kind === 'meeting' ? ['name', 'end', 'at'] : ['name'];
  const errors = must.filter(k => (k === 'amount' ? !(+f.amount > 0) : !String(f[k]).trim()));
  if (errors.length) { S.sheet.errors = errors; return; }
  change('mSaved', () => {
    if (record) {
      const old = id && byId('records', id), v = { kind, title: both(f.title.trim(), old?.title), amount: inUsd(f.amount), ago: -fromIso(f.date), cat: f.cat, wallet: f.wallet };
      if (old) Object.assign(old, v); else D.records.push({ id: `r${serial++}`, ...v }); S.ledger = kind;
    } else if (kind === 'project') {
      const old = id && proj(id), v = { name: both(f.name.trim(), old?.name), customer: both(f.customer.trim(), old?.customer), description: both(f.description.trim(), old?.description), end: f.end ? fromIso(f.end) : null, color: +f.color, icon: f.icon };
      if (old) Object.assign(old, v); else { const n = `p${serial++}`; D.projects.push({ id: n, status: 'active', ...v }); go('project', { project: n }); }
    } else {
      const old = id && byId('tasks', id), meet = kind === 'meeting', v = { name: both(f.name.trim(), old?.name), projectId: f.projectId, end: f.end ? fromIso(f.end) : null, details: f.details.trim() ? both(f.details.trim(), old?.details) : null, people: f.people.filter(m => byId('members', m)?.projectId === f.projectId), type: meet ? 'meeting' : f.type };
      Object.assign(v, meet ? { at: f.at } : { est: +f.est || 0, rate: inUsd(f.rate), cost: inUsd(f.cost) });
      if (old) Object.assign(old, v); else D.tasks.push({ id: `t${serial++}`, est: 1, rate: 0, cost: 0, spent: 0, status: 'toDo', sub: f.sub, ...v });
    }
  });
  S.sheet = null;
};
const ACTIONS = {
  go: v => go(v), hide: () => { S.hide = !S.hide; }, day: v => { S.day = +v; S.sel = null; }, view: v => { S.view = v; S.sel = null; }, status: v => { S.status = v; }, pfilter: v => { S.pfilter = v; }, month: v => { S.month = +v; S.calDay = v === '0' ? 0 : offsetOf(monthStart()); S.sel = null; }, calDay: v => { S.calDay = +v; S.sel = null; },
  ledger: v => { S.ledger = v; }, lang: v => { S.lang = v; }, currency: v => { S.currency = v; }, more: v => go('more', { more: v || null }), project: v => go('project', { project: v }), clear: () => Object.assign(S, { q: '', pq: '', status: 'all', pfilter: 'all' }),
  task: v => { S.sel = null; S.sheet = { type: 'task', id: v }; }, unselect: () => { S.sel = null; },
  run: v => { const on = S.run?.id === v; stopTimer(); if (!on) { S.run = { id: v, at: Date.now() }; byId('tasks', v).status = 'inProgress'; if (S.screen === 'today') S.day = 0; } },
  done: v => { const x = byId('tasks', v), done = isDone(x); change(done ? 'mReopen' : 'mDone', () => setStatus(x, done ? 'inProgress' : 'done')); },
  sub: v => { const [id, i] = v.split(':'), s = byId('tasks', id).sub[i]; s[1] = s[1] ? 0 : 1; },
  pay: v => { S.sheet = { type: 'pay', id: v }; },
  payInto: v => { const id = S.sheet.id; change('mPaid', () => { const x = byId('tasks', id); x.paid = true; D.records.push({ id: `r${serial++}`, kind: 'income', title: [...x.name], amount: x.cost, ago: 0, cat: 'c1', wallet: v, taskId: x.id }); }); S.sheet = null; S.ledger = 'income'; },
  archive: v => { change('mArchived', () => { byId('tasks', v).archived = true; }); S.sel = null; S.sheet = null; }, restore: v => change('mRestored', () => { byId('tasks', v).archived = false; }),
  add: v => openForm(v || (S.screen === 'projects' ? 'project' : S.screen === 'money' ? S.ledger : 'task')), addTo: v => openForm('task', null, { projectId: v }),
  edit: v => openForm(byId('tasks', v).at ? 'meeting' : 'task', v), editProject: v => openForm('project', v), record: v => openForm(byId('records', v).kind, v),
  kind: v => { readForm(); const { f, dirty } = S.sheet, name = f.name || f.title || ''; openForm(v, null, { name, title: name }); S.sheet.dirty = dirty; },
  note: v => { const n = v && byId('notes', v); S.sheet = { type: 'note', id: v || null, f: { text: n ? n.text[L()] : '', color: n ? n.color : 0 } }; },
  remove: v => { const { type, kind } = S.sheet, list = type === 'note' ? 'notes' : kind === 'project' ? 'projects' : kind === 'income' || kind === 'expense' ? 'records' : 'tasks';
    change('mDeleted', () => { if (list === 'tasks' && S.run?.id === v) stopTimer(); if (list === 'records') { const r = byId('records', v); if (r.taskId) byId('tasks', r.taskId).paid = false; }
      if (list === 'projects') { const own = D.tasks.filter(x => x.projectId === v).map(x => x.id); if (own.includes(S.run?.id)) stopTimer(); D.tasks = D.tasks.filter(x => x.projectId !== v); D.records.forEach(r => { if (own.includes(r.taskId)) delete r.taskId; }); }
      D[list] = D[list].filter(x => x.id !== v); });
    S.sheet = null; S.sel = null; if (list === 'projects') go('projects'); },
  search: () => { S.sheet = { type: 'search', q: '' }; }, invoice: v => { S.sheet = { type: 'invoice', id: v }; }, voice: () => { S.sheet = { type: 'voice' }; },
  useVoice: () => { openForm('task', null, { name: VOICE_SAMPLE.name[L()], sub: VOICE_SAMPLE.sub.map(s => [s, 0]) }); S.sheet.dirty = true; },
  close: closeSheet, discard: () => { S.sheet = null; }, keep: () => { S.sheet.ask = false; }, sample: () => toast('sampleOnly'),
  toggle: v => { if (v === 'dark') S.dark = !S.dark; else if (v === 'hide') S.hide = !S.hide; else S.set[v] = !S.set[v]; },
  undo: () => { if (!undoState) return; D = undoState.D; S.run = undoState.run; undoState = null; if (S.project && !proj(S.project) && S.screen === 'project') go('projects'); toast('mUndone'); },
};
document.addEventListener('click', e => {
  const pref = e.target.closest('[data-pref]');
  if (pref) { const v = pref.dataset.v; S[pref.dataset.pref] = v === 'true' ? true : v === 'false' ? false : v; if (S.sheet?.f) readForm(); render(); $(`[data-pref=${pref.dataset.pref}][data-v="${v}"]`).focus(); return; }
  if (e.target.closest('.skip')) { e.preventDefault(); $('#page').focus(); return; }
  if (e.target.matches('[data-overlay]')) { closeSheet(); render(); return; }
  const b = e.target.closest('[data-act]'); if (!b) return;
  if (S.sheet?.f && b.dataset.act !== 'kind') readForm();
  ACTIONS[b.dataset.act](b.dataset.v); render();
});
document.addEventListener('submit', e => { e.preventDefault(); submit(); render(); $('[aria-invalid=true]')?.focus(); });
document.addEventListener('input', e => {
  const model = e.target.dataset.model;
  if (model) { if (model === 'sheet.q') S.sheet.q = e.target.value; else S[model] = e.target.value; render(); return; }
  if (e.target.form?.id === 'form') { S.sheet.dirty = true; if (['est', 'rate'].includes(e.target.name)) { const f = e.target.form; if (+f.est.value && +f.rate.value) f.cost.value = +(f.est.value * f.rate.value).toFixed(2); costHint(); } }
});
document.addEventListener('change', e => {
  if (e.target.dataset.move && e.target.value) { const x = byId('tasks', e.target.dataset.move), v = e.target.value; change(v === 'done' ? 'mDone' : 'mSaved', () => setStatus(x, v)); render(); }
  if (e.target.name === 'projectId') { readForm(); render(); }
});
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && (S.sheet || S.sel)) { if (S.sheet?.ask) S.sheet.ask = false; else if (S.sheet) closeSheet(); else S.sel = null; render(); }
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k' && !S.sheet) { e.preventDefault(); ACTIONS.search(); render(); }
  if (e.key === 'Tab' && S.sheet) { const all = $$('button, input, select, textarea, summary', $('.sheet')).filter(el => el.offsetParent), i = all.indexOf(document.activeElement); if (e.shiftKey ? i <= 0 : i === all.length - 1) { e.preventDefault(); all[e.shiftKey ? all.length - 1 : 0].focus(); } }
});
// Drag a card between board columns. "Move to" does the same by keyboard or touch.
let dragged = null;
document.addEventListener('dragstart', e => { const el = e.target.closest?.('[data-drag]'); if (!el) return; dragged = el.dataset.drag; el.classList.add('drag'); e.dataTransfer.effectAllowed = 'move'; e.dataTransfer.setData('text/plain', dragged); });
document.addEventListener('dragover', e => { const col = e.target.closest?.('[data-drop]'); if (!col || !dragged) return; e.preventDefault(); $$('.over').forEach(el => el !== col && el.classList.remove('over')); col.classList.add('over'); });
document.addEventListener('drop', e => { const col = e.target.closest?.('[data-drop]'); if (!col || !dragged) return; e.preventDefault(); const x = byId('tasks', dragged), v = col.dataset.drop; dragged = null; if (x.status !== v) change(v === 'done' ? 'mDone' : 'mSaved', () => setStatus(x, v)); render(); });
document.addEventListener('dragend', () => { dragged = null; $$('.over, .drag').forEach(el => el.classList.remove('over', 'drag')); });
// The clock updates in place, so nothing else redraws each second.
setInterval(() => {
  const x = running(); if (!x) return;
  $$(`[data-clock="${x.id}"]`).forEach(el => { el.textContent = hms(spent(x)); });
  $$(`[data-earned="${x.id}"]`).forEach(el => { if (!S.hide) el.textContent = amount(earned(x), 2); });
  $$(`[data-fill="${x.id}"]`).forEach(el => { el.style.width = `${Math.min(100, spent(x) / 36 / el.dataset.max)}%`; });
}, 1000);
let sizeTimer; addEventListener('resize', () => { clearTimeout(sizeTimer); sizeTimer = setTimeout(() => { if (S.sheet?.f) readForm(); render(); }, 80); });

S.run = { id: 't1', at: Date.now() }; // the sample opens with work under way
render();
