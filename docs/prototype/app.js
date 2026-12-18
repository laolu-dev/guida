{
const $ = (s, r = document) => r.querySelector(s);
const app = $('#app');
const esc = t => String(t).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const byId = id => PLACES.find(p => p.id === id);
const calm = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

/* ---------- icons: one 24px stroke set ---------- */
const PATHS = {
  search: 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14ZM16 16l4.5 4.5', map: 'M9 4 3 6.5v13L9 17l6 3 6-2.5v-13L15 7 9 4ZM9 4v13M15 7v13',
  save: 'M6 4h12v16l-6-4.5L6 20V4Z', gear: 'M4 7h10M18 7h2M4 17h2M10 17h10M16 5v4M8 15v4', back: 'M20 12H5M11 6l-6 6 6 6',
  close: 'M6 6l12 12M18 6 6 18', next: 'M9 5l7 7-7 7', list: 'M9 6h11M9 12h11M9 18h11M4.5 6h.01M4.5 12h.01M4.5 18h.01',
  out: 'M14 4h6v6M20 4l-9 9M10 5H5v14h14v-5', flag: 'M5 21V4h13l-3 4.5L18 13H5', clock: 'M12 4a8 8 0 1 0 0 16 8 8 0 0 0 0-16ZM12 8v4.5l3 1.5',
  locate: 'M12 7a5 5 0 1 0 0 10 5 5 0 0 0 0-10ZM12 2v5M12 17v5M2 12h5M17 12h5', plus: 'M12 5v14M5 12h14', minus: 'M5 12h14',
  straight: 'M12 21V4M6 10l6-6 6 6', left: 'M17 21v-9H4M10 6l-6 6 6 6', right: 'M7 21v-9h13M14 6l6 6-6 6',
  'slight-right': 'M7 21v-7l10-10M9 4h8v8', 'slight-left': 'M17 21v-7L7 4M15 4H7v8', check: 'M4 12.5l5.5 5.5L20 7', door: 'M6 21V3h12v18M3 21h18M14.5 12h.01',
};
const icon = (n, c = '') => `<svg class="i ${c}" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[n]}"/></svg>`;

/* ---------- state ---------- */
const S = { tab: 'find', stack: [], q: '', typing: false, open: new Set(), recent: ['civil-office', 'library'], saved: ['civil-office'],
  routes: {}, step: 0, all: false, done: null, sit: 'ok', ask: false, me: false, pick: null, signed: false, theme: '', toast: null };
let timer;
const top = () => S.stack.at(-1);
const say = (text, act, label) => { S.toast = { text, act, label }; drawToast(); clearTimeout(timer); timer = setTimeout(() => { S.toast = null; drawToast(); }, 6000); };

/* ---------- search: every word must match, with one typing slip allowed ---------- */
const near = (a, b) => {
  if (Math.abs(a.length - b.length) > 1) return false;
  let i = 0; while (i < a.length && a[i] === b[i]) i++;
  if (i === a.length && i === b.length) return true;
  const rest = (x, y) => a.slice(i + x) === b.slice(i + y);
  return rest(1, 1) || rest(1, 0) || rest(0, 1) || (a[i] === b[i + 1] && a[i + 1] === b[i] && rest(2, 2));
};
const words = t => t.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean);
const find = q => {
  const qs = words(q);
  const hits = PLACES.map(p => {
    const name = words([p.name, ...(p.aka || [])].join(' ')), rest = words([p.building, p.dept, p.faculty].filter(Boolean).join(' '));
    let score = 0, loose = false;
    for (const w of qs) {
      if (name.some(n => n.startsWith(w))) score += 3;
      else if (rest.some(n => n.startsWith(w))) score += 2;
      else if (w.length > 2 && [...name, ...rest].some(n => near(w, n))) { score += 1; loose = true; }
      else return null;
    }
    return { p, score, loose };
  }).filter(Boolean);
  // Close spellings only appear when nothing matches exactly
  return (hits.some(h => !h.loose) ? hits.filter(h => !h.loose) : hits).sort((a, b) => b.score - a.score || a.p.name.localeCompare(b.p.name)).map(r => r.p);
};

/* ---------- shared pieces ---------- */
const where = p => {
  if (p.faculty === 'Around campus') return p.dept === 'Halls' ? 'Campus hall' : 'Around campus';
  const unit = p.dept === 'Faculty office' ? '' : p.dept;
  return (p.building ? [p.building, p.building.includes(unit) ? '' : unit] : [p.dept === 'Faculty office' ? 'Faculty office' : `Faculty of ${p.faculty}`]).filter(Boolean).join(', ');
};
const row = p => `<li><button class="row" data-act="place" data-id="${p.id}" ${top()?.id === p.id ? 'aria-current="true"' : ''}><span><b>${esc(p.name)}</b><small>${esc(where(p))}</small></span>${icon('next')}</button></li>`;
const groups = (list, key) => Map.groupBy ? [...Map.groupBy(list, key)] : Object.entries(list.reduce((o, p) => ((o[key(p)] ||= []).push(p), o), {}));
const btn = (act, label, kind = 'soft', ic = '', extra = '') => `<button class="btn ${kind}" data-act="${act}" ${extra}>${ic ? icon(ic) : ''}<span>${label}</span></button>`;

/* ---------- map ---------- */
const V = { x: 1500, y: 400, w: 820 };
const layers = `<path class="land" d="${CAMPUS.campus}"/><path class="pitch" d="${CAMPUS.pitch}"/><path class="water" d="${CAMPUS.water}"/>
  <path class="r" stroke-width="3" d="${CAMPUS.path}"/><path class="r" stroke-width="7" d="${CAMPUS.minor}"/><path class="r" stroke-width="13" d="${CAMPUS.main}"/><path class="bld" d="${CAMPUS.buildings}"/>`;
const pin = (p, u, label, on, flip) => `<g class="pin ${on ? 'on' : ''}" ${label === null ? '' : `data-act="pick" data-id="${p.id}" tabindex="0" role="button" aria-label="${esc(p.name)}"`} transform="translate(${p.x} ${p.y}) scale(${u})">
  <circle class="hit" r="24"/><circle r="${on ? 11 : 8}" stroke-width="3"/>${label ? `<text x="${flip ? -15 : 15}" y="5" ${flip ? 'text-anchor="end"' : ''} font-size="15" stroke-width="4">${esc(p.name.replace(/^(Faculty|Department) of /, ''))}</text>` : ''}</g>`;
const mini = p => `<div class="mini"><svg class="m" viewBox="${p.x - 160} ${p.y - 85} 320 170" preserveAspectRatio="xMidYMid slice" role="img" aria-label="Map around ${esc(p.name)}">${layers}${pin(p, .9, null, true)}</svg><span class="osm">© OpenStreetMap</span></div>`;
const mapView = () => {
  const p = S.pick && byId(S.pick);
  const card = S.ask ? `<div class="card" role="status"><b>Show where you are on the map?</b><p>Your position stays on this phone.</p><div class="acts">${btn('allow', 'Show my position', 'fill')}${btn('deny', 'Not now')}</div></div>`
    : p ? `<div class="card"><b>${esc(p.name)}</b><p>${esc(where(p))}</p><div class="acts">${btn('place', 'See details', 'fill', '', `data-id="${p.id}"`)}${btn('unpick', 'Close')}</div></div>` : '';
  return `<div class="map"><svg class="m" data-map role="group" aria-label="Campus map">${layers}<g data-pins></g></svg>
    <div class="ctl"><button class="round" data-act="in" aria-label="Zoom in">${icon('plus')}</button><button class="round" data-act="outz" aria-label="Zoom out">${icon('minus')}</button><button class="round" data-act="locate" aria-label="Show my position">${icon('locate')}</button></div>
    ${card}<span class="osm">© OpenStreetMap</span></div>`;
};
const drawMap = () => document.querySelectorAll('[data-map]').forEach(svg => {
  const r = svg.getBoundingClientRect(); if (!r.width) return;
  V.w = Math.min(2600, Math.max(160, V.w)); V.x = Math.min(2100, Math.max(0, V.x)); V.y = Math.min(1700, Math.max(-100, V.y));
  const h = V.w * r.height / r.width, u = V.w / r.width;
  svg.setAttribute('viewBox', `${V.x - V.w / 2} ${V.y - h / 2} ${V.w} ${h}`);
  // Show a label only where it has clear space
  const boxes = [], order = [...PLACES].sort((a, b) => (b.id === S.pick) - (a.id === S.pick));
  const html = order.map(p => {
    const name = p.name.replace(/^(Faculty|Department) of /, ''), x = p.x / u, y = p.y / u, long = 22 + name.length * 8.5, flip = x + long > (V.x + V.w / 2) / u - 6, box = flip ? [x - long, y - 13, x + 12, y + 13] : [x - 12, y - 13, x + long, y + 13];
    const hit = boxes.some(b => box[0] < b[2] && box[2] > b[0] && box[1] < b[3] && box[3] > b[1]) || order.some(o => o !== p && o.x / u > box[0] && o.x / u < box[2] && Math.abs(o.y / u - y) < 18);
    if (!hit) boxes.push(box);
    return pin(p, u, hit || p.id === S.pick ? '' : name, p.id === S.pick, flip);
  }).reverse().join('');
  $('[data-pins]', svg).innerHTML = html + (S.me ? `<g class="me" transform="translate(1600 470) scale(${u})"><circle r="10" stroke-width="4"/></g>` : '');
});

/* ---------- screens ---------- */
const findBody = () => {
  if (S.q.trim()) {
    const hits = find(S.q);
    return hits.length ? `<p class="sr" role="status">${hits.length} places found</p><ul>${hits.map(row).join('')}</ul>`
      : `<div class="empty" role="status"><p>No place called “${esc(S.q.trim())}”. Check the spelling or browse by faculty.</p>${btn('browse', 'Browse by faculty', 'fill')}${btn('missing', 'Tell us what’s missing')}</div>`;
  }
  const recent = S.recent.map(byId);
  return `${S.sit === 'offline' ? `<div class="notice" role="status"><p>Couldn’t update. Showing places from 12 December.</p><button class="text" data-act="retry">Try again</button></div>` : ''}
    ${recent.length ? `<h2>Recent</h2><ul>${recent.map(row).join('')}</ul>` : ''}
    <h2>Browse by faculty</h2><ul>${groups(PLACES, p => p.faculty).sort((a, b) => (a[0] === 'Around campus') - (b[0] === 'Around campus') || a[0].localeCompare(b[0])).map(([f, list]) => {
      const on = S.open.has(f);
      return `<li><button class="row" data-act="open" data-id="${esc(f)}" aria-expanded="${on}"><span><b>${esc(f)}</b><small>${list.length} ${list.length === 1 ? 'place' : 'places'}</small></span>${icon('next', 'turn')}</button>
        ${on ? `<div class="sub">${groups(list, p => p.dept).map(([d, l]) => `<h3>${esc(d)}</h3><ul>${l.map(row).join('')}</ul>`).join('')}</div>` : ''}</li>`;
    }).join('')}</ul>`;
};
const art = `<svg class="art" viewBox="0 0 150 150" aria-hidden="true"><g fill="none" stroke="#fff" stroke-width="20"><path d="M78 152V132Q78 118 78 114"/><path d="M152 46 118 63"/></g><path fill="#fff" stroke="#fff" stroke-width="7" stroke-linejoin="round" d="M78 18 114 96 78 79 42 96Z"/></svg>`;
const screens = {
  find: () => `<div class="${S.typing || S.q ? 'searching' : ''}" id="find"><header class="hero"><div class="bar"><b>Guida</b><button class="round" data-act="settings" aria-label="Settings">${icon('gear')}</button></div>
    <h1>Where are you going?</h1>${art}<div class="search">${icon('search')}<input id="q" type="search" autocomplete="off" enterkeyhint="search" placeholder="Room, office or building" aria-label="Search for a place" value="${esc(S.q)}"><button class="round" data-act="clear" aria-label="Clear search" ${S.q || S.typing ? '' : 'hidden'}>${icon('close')}</button></div></header>
    <div class="body" id="results">${findBody()}</div></div>`,
  map: () => wide() ? `<div class="body"><h2>Places on the map</h2><ul>${[...PLACES].sort((a, b) => a.name.localeCompare(b.name)).map(row).join('')}</ul></div>` : mapView(),
  saved: () => `<div class="body"><h2>Saved places</h2>${S.saved.length ? `<ul>${S.saved.map(byId).map(row).join('')}</ul>`
    : `<div class="empty"><p>Save the places you visit often to open them quickly.</p>${btn('tab', 'Find a place', 'fill', 'search', 'data-id="find"')}</div>`}</div>`,
};
const bar = right => `<div class="top"><button class="round" data-act="back" aria-label="Back">${icon('back')}</button>${right || ''}</div>`;
const details = {
  place: ({ id }) => {
    const p = byId(id), on = S.saved.includes(id), r = p.routes, k = S.routes[id] || 0;
    return bar(`<button class="text" data-act="save" data-id="${id}" aria-pressed="${on}" style="display:flex;gap:8px;align-items:center">${icon(on ? 'check' : 'save')}${on ? 'Saved' : 'Save'}</button>`) +
      `<div class="page"><h1 tabindex="-1">${esc(p.name)}</h1><p class="where">${esc(where(p))}</p>${mini(p)}
      ${r ? `<h2>${r.length > 1 ? 'Where will you start?' : 'Starting point'}</h2><div role="radiogroup" aria-label="Starting point">${r.map((x, i) => `<label class="route"><input type="radio" name="route" value="${i}" ${i === k ? 'checked' : ''}><span><b>${esc(x.from)}</b><small>${x.steps.length} steps${x.sample ? ', example route' : ''}</small></span></label>`).join('')}</div>
        <div class="acts">${btn('go', 'Start directions', 'fill', 'straight')}${btn('start', 'Take me to the start', 'soft', 'out')}${btn('showmap', 'Show on map', 'soft', 'map')}</div>`
      : `<h2>No directions yet</h2><p>We know where this is, but nobody has written the steps to it.</p><div class="acts">${btn('showmap', 'Show on map', 'fill', 'map')}${btn('report', 'Suggest directions', 'soft', 'flag')}</div>`}
      ${r ? `<button class="text" data-act="report" style="margin:12px 0 0 -8px">Report a problem</button>` : ''}${p.sample ? '<p class="note">This place is an example. Its map position is approximate.</p>' : ''}</div>`;
  },
  report: ({ id, name }) => bar() + `<form class="page" id="report"><h1 tabindex="-1">${id ? 'What’s wrong?' : 'What’s missing?'}</h1><p class="where">${esc(id ? byId(id).name : name || 'A place we don’t list')}</p>
    ${id ? ['The directions are wrong', 'The place has moved or closed', 'Something is missing', 'Something else'].map((t, i) => `<label class="route"><input type="radio" name="why" ${i ? '' : 'checked'}><b>${t}</b></label>`).join('') : ''}
    <h2><label for="more">${id ? 'Tell us more (optional)' : 'What were you looking for?'}</label></h2><textarea id="more"></textarea><p class="note">Please leave out names and phone numbers.</p><div class="acts"><button class="btn fill">Send report</button></div></form>`,
  settings: () => bar() + `<div class="page"><h1 tabindex="-1">Settings</h1><h2>Appearance</h2><div class="seg">${[['', 'Phone setting'], ['light', 'Light'], ['dark', 'Dark']].map(([v, l]) => `<button data-act="theme" data-id="${v}" aria-pressed="${S.theme === v}">${l}</button>`).join('')}</div>
    <h2>Account</h2>${S.signed ? `<p>Your saved places are kept on all your phones.</p><div class="acts">${btn('signout', 'Sign out')}${btn('delete', 'Delete account')}</div>` : `<p>You don’t need an account. Sign in only if you want your saved places on another phone.</p><div class="acts">${btn('signin', 'Sign in')}</div>`}
    <h2>On this phone</h2><button class="row" data-act="wipe"><span><b>Clear recent places</b><small>${S.recent.length ? `${S.recent.length} in your list` : 'Your list is empty'}</small></span></button>
    <div class="row"><span><b>Campus data</b><small>Updated 12 December</small></span></div><div class="row"><span><b>Your location</b><small>Only used to show you on the map. It never leaves your phone.</small></span></div>
    <p class="note">Map data © OpenStreetMap contributors.</p></div>`,
};

/* ---------- directions: the road ---------- */
const TURN = { straight: 0, left: -90, right: 90, 'slight-right': 35, 'slight-left': -35 };
let road, at = 0, frame;
const build = steps => {
  const P = [[0, 0]]; let a = -90;
  steps.forEach((s, i) => { a += TURN[s.turn]; const L = i === steps.length - 1 && i ? 110 : Math.min(230, 105 + s.m * 2.4), [x, y] = P.at(-1); P.push([x + L * Math.cos(a * Math.PI / 180), y + L * Math.sin(a * Math.PI / 180)]); });
  const pts = [P[0]], stops = [12], len = () => pts.slice(1).reduce((t, p, i) => t + Math.hypot(p[0] - pts[i][0], p[1] - pts[i][1]), 0), R = 42;
  for (let i = 1; i < P.length; i++) {
    const A = P[i - 1], B = P[i], C = P[i + 1]; if (!C) { pts.push(B); break; }
    const to = (q, d) => { const l = Math.hypot(q[0] - B[0], q[1] - B[1]); return [B[0] + (q[0] - B[0]) * d / l, B[1] + (q[1] - B[1]) * d / l]; }, s = to(A, R), e = to(C, R);
    pts.push(s); stops.push(len() - 18);
    for (let k = 1; k <= 10; k++) { const t = k / 10, u = 1 - t; pts.push([0, 1].map(j => u * u * s[j] + 2 * u * t * B[j] + t * t * e[j])); }
  }
  const cum = [0]; pts.forEach((p, i) => i && cum.push(cum[i - 1] + Math.hypot(p[0] - pts[i - 1][0], p[1] - pts[i - 1][1])));
  return { pts, cum, stops, end: cum.at(-1) };
};
const posAt = s => { const { pts, cum, end } = road; s = Math.max(0, Math.min(end, s)); let i = cum.findIndex(c => c >= s); if (i < 1) i = 1; const t = (s - cum[i - 1]) / (cum[i] - cum[i - 1]); return [0, 1].map(k => pts[i - 1][k] + (pts[i][k] - pts[i - 1][k]) * t); };
const drawRoad = s => {
  const g = $('#world'); if (!g) return; at = s;
  const [x, y] = posAt(s), a = posAt(s - 12), b = posAt(s + 12), h = Math.atan2(b[1] - a[1], b[0] - a[0]) * 180 / Math.PI + 90;
  g.setAttribute('transform', `rotate(${-h}) translate(${-x} ${-y})`);
  const back = road.pts.filter((_, i) => road.cum[i] < s).concat([[x, y]]);
  $('#walked').setAttribute('d', 'M' + back.map(p => p.map(v => v.toFixed(1))).join('L'));
};
const roll = to => {
  cancelAnimationFrame(frame); if (calm()) return drawRoad(to);
  const from = at, t0 = performance.now(), T = Math.min(900, 450 + Math.abs(to - from));
  const tick = t => { const k = Math.min(1, (t - t0) / T), e = k < .5 ? 4 * k ** 3 : 1 - (-2 * k + 2) ** 3 / 2; drawRoad(from + (to - from) * e); if (k < 1) frame = requestAnimationFrame(tick); };
  frame = requestAnimationFrame(tick);
};
const route = () => byId(top().id).routes[S.routes[top().id] || 0];
const metres = s => s.m ? `${s.m} ${s.m === 1 ? 'metre' : 'metres'}` : 'You’re almost there';
const turnIcon = (s, last) => last ? 'door' : s.turn;
const stepPanel = () => {
  const r = route(), n = r.steps.length, s = r.steps[S.step], end = S.step >= n;
  const meta = `<div class="meta"><span>${end ? 'You’ve arrived' : S.all ? `${n} steps` : `Step ${S.step + 1} of ${n}`}</span>${end ? '' : `<button class="text" data-act="all" style="display:flex;gap:8px;align-items:center">${icon(S.all ? 'close' : 'list')}${S.all ? 'Close list' : 'All steps'}</button>`}</div>`;
  if (end) return meta + (S.done ? `<div class="say"><h1 tabindex="-1">Glad you found it.</h1><p>Your answer helps us keep directions right.</p></div><div class="pair" style="grid-template-columns:1fr">${btn('quit', 'Finish', 'fill')}</div>`
    : `<div class="say"><h1 tabindex="-1">Did you find ${esc(byId(top().id).name)}?</h1></div><div class="pair even">${btn('no', 'No')}${btn('yes', 'Yes', 'fill', 'check')}</div>`);
  if (S.all) return meta + `<ol class="all">${r.steps.map((x, i) => `<li><button class="row" data-act="jump" data-id="${i}" ${i === S.step ? 'aria-current="step"' : ''}>${icon(turnIcon(x, i === n - 1))}<span><b>${esc(x.text)}</b><small>${x.m ? metres(x) : 'Your destination'}</small></span></button></li>`).join('')}</ol>`;
  return meta + `<div class="say"><div class="dist">${icon(turnIcon(s, S.step === n - 1))}${metres(s)}</div><h1 tabindex="-1">${esc(s.text)}</h1>${S.step ? '' : `<p>Start from ${esc(r.from)}.</p>`}</div>
    <div class="pair">${btn('prev', 'Back', 'soft', '', S.step ? '' : 'disabled')}${btn('next', S.step === n - 1 ? 'I’m there' : 'Next', 'fill')}</div>`;
};
const goView = () => {
  road = build(route().steps); const [ex, ey] = road.pts.at(-1);
  return `<section class="go" aria-label="Directions"><div class="way"><svg class="road" viewBox="-205 -225 410 312" preserveAspectRatio="xMidYMax slice" role="img" aria-label="Sketch of your route. The steps below say the same in words."><g id="world">
    <path stroke="#fff" stroke-width="46" d="M${road.pts.map(p => p.map(v => v.toFixed(1))).join('L')}"/><path id="walked" stroke="var(--walked)" stroke-width="47"/>
    <circle cx="${ex}" cy="${ey}" r="36" fill="#1C1B1A"/><circle cx="${ex}" cy="${ey}" r="14" fill="#fff"/></g>
    <path style="fill:#fff" stroke="var(--brand)" stroke-width="22" d="M0-34 27 26 0 13-27 26Z"/><path style="fill:#fff" stroke="#fff" stroke-width="8" d="M0-34 27 26 0 13-27 26Z"/></svg>
    <button class="round x" data-act="quit" aria-label="Leave directions">${icon('close')}</button></div><div class="step" id="step" aria-live="polite">${stepPanel()}</div></section>`;
};
const place = () => road.stops[S.step] ?? road.end;
const moveStep = n => { S.step = n; S.all = false; S.done = null; $('#step').innerHTML = stepPanel(); $('#step h1')?.focus({ preventScroll: true }); roll(place()); };

/* ---------- render ---------- */
const wide = () => app.clientWidth >= 840 && app.clientHeight >= 500;
const drawToast = () => { $('.toast', app)?.remove(); if (S.toast) app.insertAdjacentHTML('beforeend', `<div class="toast" role="status"><span>${esc(S.toast.text)}</span>${S.toast.act ? `<button data-act="${S.toast.act}">${S.toast.label}</button>` : ''}</div>`); };
const render = focus => {
  const keep = $('.list', app)?.scrollTop || 0, t = top(), going = t?.view === 'go', d = going ? S.stack.at(-2) : t;
  app.innerHTML = `<div class="shell" ${going ? 'inert' : ''}><main class="pane list" ${d && !wide() ? 'inert' : ''}>${screens[S.tab]()}</main>
    ${d ? `<section class="pane detail">${details[d.view](d)}</section>` : wide() ? `<section class="side">${mapView()}</section>` : ''}
    <nav class="nav" aria-label="Main" ${d && !wide() ? 'inert' : ''}>${[['find', 'search', 'Find'], ['map', 'map', 'Map'], ['saved', 'save', 'Saved']].map(([id, ic, l]) => `<button data-act="tab" data-id="${id}" ${S.tab === id ? 'aria-current="page"' : ''}>${icon(ic)}${l}</button>`).join('')}</nav></div>${going ? goView() : ''}`;
  if (focus !== 'top') $('.list', app).scrollTop = keep;
  drawMap(); if (going) { at = place(); drawRoad(at); } drawToast();
  if (focus === 'head') $('.go h1, .detail h1', app)?.focus({ preventScroll: true });
};
const push = v => { S.stack.push(v); render('head'); };
const typing = on => { S.typing = on; $('#find')?.classList.toggle('searching', on || !!S.q); const c = $('[data-act=clear]'); if (c) c.hidden = !(on || S.q); };

const acts = {
  tab: id => { S.tab = id; S.ask = false; S.stack = []; S.q = ''; S.typing = false; render('top'); },
  place: id => { S.recent = [id, ...S.recent.filter(r => r !== id)].slice(0, 10); S.typing = false; S.stack = []; S.pick = id; push({ view: 'place', id }); },
  back: () => { S.stack.pop(); render('head'); }, settings: () => push({ view: 'settings' }),
  clear: () => { S.q = ''; S.typing = false; render('top'); }, browse: () => acts.clear(),
  missing: () => push({ view: 'report', name: S.q }), report: () => push({ view: 'report', id: top().id }),
  open: f => { S.open.has(f) ? S.open.delete(f) : S.open.add(f); render(); $(`[data-act=open][data-id="${f}"]`)?.focus(); },
  save: id => { const i = S.saved.indexOf(id); if (i < 0) { S.saved.unshift(id); say('Saved on this phone'); } else { S.saved.splice(i, 1); S.undo = [id, i]; say('Removed from saved', 'undo', 'Undo'); } render(); $('[data-act=save]')?.focus(); },
  undo: () => { const [id, i] = S.undo; S.saved.splice(i, 0, id); S.toast = null; render(); },
  retry: () => { S.sit = 'ok'; $('#r-sit').value = 'ok'; say('Places are up to date'); render(); },
  start: () => say(`The app opens your phone’s map app here, with walking directions to ${route().from}.`),
  showmap: () => { const p = byId(top().id); Object.assign(V, { x: p.x, y: p.y, w: 420 }); S.pick = p.id; S.stack = []; S.tab = 'map'; render('top'); },
  go: () => { const id = top().id; if (S.last !== id) S.step = 0; S.last = id; S.all = false; S.done = null; push({ view: 'go', id }); },
  next: () => moveStep(S.step + 1), prev: () => moveStep(S.step - 1), jump: i => moveStep(+i),
  all: () => { S.all = !S.all; $('#step').innerHTML = stepPanel(); $('[data-act=all]').focus(); },
  yes: () => { S.done = true; $('#step').innerHTML = stepPanel(); $('#step h1').focus(); },
  no: () => { const id = top().id; S.last = null; S.stack.pop(); push({ view: 'report', id }); },
  quit: () => { if (S.step >= route().steps.length) S.last = null; S.stack.pop(); render('head'); },
  pick: id => { S.pick = id; S.ask = false; render(); }, unpick: () => { S.pick = null; render(); },
  in: () => { V.w *= .65; drawMap(); }, outz: () => { V.w /= .65; drawMap(); },
  locate: () => { S.pick = null; render(); if (S.sit === 'refused') return say('Location is off for Guida. You can turn it on in your phone’s settings.'); if (S.me || S.sit === 'off') return acts.allow(); S.ask = true; render(); },
  deny: () => { S.ask = false; render(); },
  allow: () => { S.ask = false; if (S.sit === 'off') { render(); return say('You’re outside the campus map.'); } S.me = true; Object.assign(V, { x: 1600, y: 470, w: 420 }); render(); },
  theme: id => { S.theme = id; $('#r-theme').value = id; document.documentElement.dataset.theme = id; render(); },
  wipe: () => { S.recent = []; say('Recent places cleared'); render(); },
  signin: () => { S.signed = true; say('Signed in. This step is simulated here.'); render(); }, signout: () => { S.signed = false; say('Signed out. Your saved places are still on this phone.'); render(); },
  delete: () => { S.signed = false; say('The app asks you to confirm before deleting. Simulated here.'); render(); },
};

/* ---------- events ---------- */
let drag;
app.addEventListener('click', e => { const b = e.target.closest('[data-act]'); if (b && !(drag?.moved && e.detail)) { if (S.toast) { S.toast = null; drawToast(); } acts[b.dataset.act](b.dataset.id); } });
app.addEventListener('keydown', e => {
  const b = e.target.closest('.pin'); if (b && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); acts.pick(b.dataset.id); }
  if (e.key === 'Escape' && top()) acts[top().view === 'go' ? 'quit' : 'back']();
});
app.addEventListener('input', e => { if (e.target.id === 'q') { S.q = e.target.value; typing(true); $('#results').innerHTML = findBody(); } });
app.addEventListener('focusin', e => { if (e.target.id === 'q') typing(true); });
app.addEventListener('change', e => { if (e.target.name === 'route') { S.routes[top().id] = +e.target.value; S.last = null; } });
app.addEventListener('submit', e => { e.preventDefault(); S.stack.pop(); render('head'); say(S.sit === 'offline' ? 'Saved. We’ll send it when you’re back online.' : 'Thanks. We’ll check it.'); });
const touches = new Map();
app.addEventListener('pointerdown', e => { const m = e.target.closest('[data-map]'); drag = null; if (!m) return; touches.set(e.pointerId, [e.clientX, e.clientY]); drag = { m, moved: false }; });
addEventListener('pointermove', e => {
  const o = touches.get(e.pointerId); if (!o || !drag) return; const u = V.w / drag.m.clientWidth, n = [e.clientX, e.clientY];
  if (touches.size === 2) { const z = [...touches].find(([id]) => id !== e.pointerId)[1], d = q => Math.hypot(q[0] - z[0], q[1] - z[1]); V.w *= d(o) / Math.max(1, d(n)); drag.moved = true; }
  else { if (!drag.moved && Math.hypot(n[0] - o[0], n[1] - o[1]) < 6) return; drag.moved = true; V.x -= (n[0] - o[0]) * u; V.y -= (n[1] - o[1]) * u; }
  touches.set(e.pointerId, n); drawMap();
});
for (const t of ['pointerup', 'pointercancel']) addEventListener(t, e => touches.delete(e.pointerId));
app.addEventListener('wheel', e => { if (e.target.closest('[data-map]')) { e.preventDefault(); V.w *= Math.exp(e.deltaY * .0015); drawMap(); } }, { passive: false });

$('#review').addEventListener('change', e => {
  const v = e.target.value;
  if (e.target.id === 'r-size') app.dataset.size = v;
  if (e.target.id === 'r-theme') { S.theme = v; document.documentElement.dataset.theme = v; }
  if (e.target.id === 'r-text') { app.style.setProperty('--ts', v); app.toggleAttribute('data-big', v > 1.2); }
  if (e.target.id === 'r-sit') { S.sit = v; S.me = false; S.ask = false; }
  render();
});
let was;
const sizer = new ResizeObserver(() => { const w = wide(); if (w !== was) { was = w; render(); } else drawMap(); });
render(); was = wide(); sizer.observe(app);
}
