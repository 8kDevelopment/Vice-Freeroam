(function () {
  'use strict';
  const $ = (id) => document.getElementById(id);
  const inGame = typeof GetParentResourceName === 'function';
  let info = { vehicles: [], prices: {}, weathers: [], places: [], unit: 'mph' };
  let player = null, tab = 'home', cls = null, looksFor = null, course = null, records = null, leaders = null, draft = 0;
  let raceTimer = null, doneTimer = null, inRace = false;

  // Text always goes in as text, never as HTML: names come from players.
  function el(tag, props, ...kids) {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(props || {})) {
      if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
      else if (k === 'class') e.className = v;
      else if (k in e) e[k] = v; else e.setAttribute(k, v);
    }
    e.append(...kids.flat().filter((k) => k !== null && k !== undefined && k !== false));
    return e;
  }
  const money = (n) => '$' + Math.round(n || 0).toLocaleString('en-US');
  const clock = (ms) => Math.floor(ms / 60000) + ':' + (ms % 60000 / 1000).toFixed(2).padStart(5, '0');
  const model = (m) => info.vehicles.find((v) => v.model === m);

  async function post(name, data) {
    if (!inGame) return window.vfDemo ? window.vfDemo(name, data) : {};
    const r = await fetch('https://' + GetParentResourceName() + '/' + name, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) });
    return r.json();
  }
  async function ask(name, data) {
    let a;
    try { a = await post('ask', { name, data }); } catch (e) { a = { ok: false, message: 'The game does not answer' }; }
    if (a.message) toast(a.message, a.ok ? 'info' : 'error');
    return a;
  }
  // One click, one question: the button waits for the answer.
  function button(text, name, data, props) {
    const p = Object.assign({ class: 'act' }, props);
    const after = p.after; delete p.after;
    return el('button', Object.assign({ type: 'button', onclick: async (ev) => {
      const b = ev.currentTarget; b.disabled = true;
      const a = await ask(name, typeof data === 'function' ? data() : data);
      b.disabled = false;
      if (after) after(a);
    } }, p), text);
  }
  const row = (title, sub, ...acts) => el('div', { class: 'row' }, el('div', {}, el('b', {}, title), sub ? el('small', {}, sub) : null), acts);

  function toast(text, kind) {
    const d = typeof text === 'object' ? text : { text };
    const t = el('div', { class: 'toast ' + (d.kind || kind || 'info') }, el('div', {}, d.title && el('small', {}, d.title), d.text), d.amount && el('b', {}, d.amount));
    $('toasts').append(t);
    while ($('toasts').children.length > 4) $('toasts').firstChild.remove();
    setTimeout(() => t.remove(), Math.max(2, Math.min(60, d.seconds || 5)) * 1000);
  }

  const places = (kind) => (info.places || []).filter((p) => p.kind === kind);
  const mark = (p) => el('button', { type: 'button', class: 'quiet', onclick: () => { post('mark', { x: p.x, y: p.y }); toast('Marked on your map'); } }, 'Set waypoint');

  const pages = {
    home: { title: 'Welcome to the night', name: 'Home', draw() {
      const s = player.stats || {};
      return [
        el('div', { class: 'hero' }, el('div', {}, el('strong', {}, player.daily ? 'Your daily bonus is ready' : 'Daily bonus claimed'), el('p', {}, player.daily ? 'Cash and XP, once a day.' : 'Come back tomorrow for the next one.')),
          button('Claim', 'daily', {}, { disabled: !player.daily })),
        el('div', { class: 'stats' },
          [['Level', player.level], ['Cash', money(player.cash)], ['Vehicles', player.garage.length], ['Races', s.races || 0], ['Wins', s.wins || 0],
            ['Best trap', s.trap ? (info.unit === 'mph' ? s.trap + ' mph' : Math.floor(s.trap * 1.60934) + ' km/h') : 'None yet']].map(([k, v]) => el('div', {}, el('b', {}, String(v)), el('span', {}, k)))),
        el('h2', {}, player.max ? 'Highest level reached' : `${player.xp} of ${player.need} XP to level ${player.level + 1}`), bar(),
        el('h2', {}, 'Your vehicle'),
        el('div', { class: 'tools' }, button('Repair, ' + money(info.prices.repair), 'repair', {}), button('Store it', 'store', {}, { class: 'quiet' }), inRace && button('Leave the race', 'leaveRace', {}, { class: 'quiet' })),
      ];
    } },
    garage: { title: 'Garage', name: 'Garage', draw() {
      if (looksFor !== null && player.garage[looksFor]) {
        const g = player.garage[looksFor], v = model(g.model), plate = g.plate;
        return [el('div', { class: 'tools' }, el('button', { type: 'button', class: 'quiet', onclick: () => { looksFor = null; draw(); } }, 'Back to the garage')),
          el('h2', {}, 'Looks for the ' + v.name), el('p', {}, 'Ready-made looks from the game. They show the next time you take the vehicle out.'),
          row('Standard', g.look ? '' : 'On it now', button('Put it back', 'look', { plate }, { class: 'quiet', disabled: !g.look })),
          v.looks.map((l) => row(l[1], g.look === l[0] ? 'On it now' : money(info.prices.look), button('Buy', 'look', { plate, look: l[0] }, { disabled: g.look === l[0] })))];
      }
      return player.garage.map((g, i) => {
        const v = model(g.model), look = v && v.looks && v.looks.find((l) => l[0] === g.look);
        return row(look ? look[1] : v ? v.name : g.model, (v ? v.class + ', ' : '') + 'plate ' + g.plate,
          button('Take out', 'spawn', { plate: g.plate }),
          v && v.looks && el('button', { type: 'button', class: 'quiet', onclick: () => { looksFor = i; draw(); } }, 'Looks'),
          button('Sell, ' + money((v ? v.price : 0) * info.prices.share), 'sell', { plate: g.plate }, { class: 'quiet', disabled: player.garage.length < 2 }));
      });
    } },
    shop: { title: 'Vehicle shop', name: 'Shop', draw() {
      const all = [...new Set(info.vehicles.map((v) => v.class))]; cls = cls || all[0];
      return [el('div', { class: 'chips' }, all.map((c) => el('button', { type: 'button', class: 'quiet', 'aria-pressed': String(c === cls), onclick: () => { cls = c; draw(); } }, c))),
        info.vehicles.filter((v) => v.class === cls).sort((a, b) => a.price - b.price).map((v) => row(v.name, v.looks ? v.looks.length + (v.looks.length > 1 ? ' looks' : ' look') + ' available' : '',
          el('span', { class: 'n' }, money(v.price)), button('Buy', 'buy', { model: v.model }, { disabled: player.cash < v.price })))];
    } },
    races: { title: 'Races', name: 'Races', draw() {
      const l = places('race');
      if (!l.length) return [el('p', {}, info.admin ? 'No race yet. Build the first one in the Admin tab: drive the route and place checkpoints as you go.' : 'No race on this server yet. An admin can build one from the menu.')];
      return l.flatMap((p) => [row(p.name, `${p.data.points.length - (p.data.loop ? 0 : 1)} checkpoints, ` + (p.data.loop ? `${p.data.laps} lap${p.data.laps > 1 ? 's' : ''}` : 'point to point'),
        button('Race', 'race', { id: p.id }), mark(p.data.points[0]),
        el('button', { type: 'button', class: 'quiet', onclick: async () => { course = course === p.id ? null : p.id; records = null; draw(); if (course) { const a = await ask('records', { id: p.id }); records = a.data || []; draw(); } } }, 'Best times')),
        course === p.id && (records === null ? el('p', {}, 'Loading…') : records.length ? records.map((r, i) => row(`${i + 1}. ${r.name}`, '', el('span', { class: 'n' }, clock(r.ms)))) : el('p', {}, 'Nobody has finished this race yet.'))]);
    } },
    travel: { title: 'Fast travel', name: 'Travel', draw() {
      const l = places('travel'), t = places('trap');
      return [l.length ? l.map((p) => row(p.name, money(info.prices.travel), button('Go', 'travel', { id: p.id }), mark(p.data))) : el('p', {}, 'No destination on this server yet.'),
        t.length > 0 && el('h2', {}, 'Speed traps'), t.map((p) => row(p.name, '', mark(p.data)))];
    } },
    leaders: { title: 'Top players', name: 'Leaderboard', async enter() { leaders = null; const a = await ask('leaders', {}); leaders = a.data || []; if (tab === 'leaders') draw(); }, draw() {
      if (!leaders) return [el('p', {}, 'Loading…')];
      return leaders.map((p, i) => row(`${i + 1}. ${p.name}`, p.wins + (p.wins === 1 ? ' race won' : ' races won'), el('span', { class: 'n' }, 'Level ' + p.level)));
    } },
    admin: { title: 'Admin', name: 'Admin', admin: true, draw() {
      const name = el('input', { maxLength: 40, placeholder: 'Ocean Drive' }), kind = el('select', {}, [['travel', 'Fast travel'], ['spawn', 'Respawn point'], ['trap', 'Speed trap']].map(([v, t]) => el('option', { value: v }, t)));
      const rname = el('input', { maxLength: 40, placeholder: 'Causeway sprint' }), loop = el('input', { type: 'checkbox' }), laps = el('input', { type: 'number', min: 1, max: 20, value: 3 });
      const hour = el('input', { type: 'number', min: 0, max: 23, value: 21 });
      return [el('h2', {}, 'Save a place where you stand'),
        el('div', { class: 'tools' }, el('label', {}, 'Name', name), el('label', {}, 'Kind', kind), button('Save here', 'admin:place', () => ({ name: name.value, kind: kind.value }))),
        el('h2', {}, 'Build a race'), el('p', {}, `The first point is the start line. Drive the route and use /vf_point at each checkpoint, or the button. Placed so far: ${draft}.`),
        el('div', { class: 'tools' }, button('Place a point here', 'admin:point', {}), button('Undo', 'admin:undo', {}, { class: 'quiet', disabled: !draft })),
        el('div', { class: 'tools' }, el('label', {}, 'Name', rname), el('label', { class: 'tick' }, loop, 'Loop'), el('label', {}, 'Laps', laps), button('Save the race', 'admin:saveRace', () => ({ name: rname.value, loop: loop.checked, laps: laps.value }), { disabled: draft < 3 })),
        el('h2', {}, 'Weather and time, for everyone'),
        el('div', { class: 'chips' }, info.weathers.map((w) => button(w[0], 'admin:weather', { weather: w[1] }, { class: 'quiet' }))),
        el('div', { class: 'tools' }, el('label', {}, 'Hour', hour), button('Set the time', 'admin:time', () => ({ hour: hour.value }), { class: 'quiet' })),
        el('h2', {}, 'Saved places'), (info.places || []).length ? info.places.map((p) => row(p.name, { race: 'Race', travel: 'Fast travel', spawn: 'Respawn point', trap: 'Speed trap' }[p.kind], removeButton(p))) : el('p', {}, 'Nothing saved yet.')];
    } },
  };
  // Asked twice: removing a race also removes its best times.
  function removeButton(p) {
    let sure = false;
    return el('button', { type: 'button', class: 'quiet', onclick: (e) => { if (!sure) { sure = true; e.currentTarget.textContent = 'Sure?'; } else ask('admin:remove', { id: p.id }); } }, 'Remove');
  }
  function bar() { const i = el('i'); i.style.width = (player.max ? 100 : Math.min(100, player.xp / player.need * 100)) + '%'; return el('div', { class: 'bar' }, i); }

  function draw() {
    if (!player) return;
    const at = $('body').scrollTop;
    $('tabs').replaceChildren(...Object.entries(pages).filter(([, p]) => !p.admin || info.admin).map(([k, p]) => el('button', { type: 'button', 'aria-current': String(k === tab), onclick: () => go(k) }, p.name)));
    $('title').textContent = pages[tab].title;
    $('wCash').textContent = money(player.cash); $('wLevel').textContent = 'Level ' + player.level;
    $('body').replaceChildren(...[pages[tab].draw()].flat(3).filter(Boolean));
    $('body').scrollTop = at;
  }
  // The Admin tab holds what is being typed: it is only drawn again for what it shows.
  function refresh() { if (!$('menu').hidden && tab !== 'admin') draw(); }
  function go(k) { tab = k; looksFor = null; draw(); $('body').scrollTop = 0; if (pages[k].enter) pages[k].enter(); }

  function showHud() {
    if (!player) return;
    $('hudCash').textContent = money(player.cash); $('hudLevel').textContent = 'Level ' + player.level;
    $('hudXp').style.width = (player.max ? 100 : Math.min(100, player.xp / player.need * 100)) + '%';
  }
  function every(ms, f) { clearInterval(raceTimer); f(); raceTimer = setInterval(f, ms); }
  function race(d) {
    if (d.state === 'next') { $('raceSub').textContent = `Checkpoint ${d.next} of ${d.total}`; return; }
    clearInterval(raceTimer); $('count').hidden = true;
    inRace = d.state !== 'none'; refresh();
    $('race').hidden = !inRace;
    if (!inRace) return;
    $('raceName').textContent = d.name;
    const from = performance.now(), left = () => Math.max(0, Math.ceil(d.seconds - (performance.now() - from) / 1000));
    if (d.state === 'lobby') { $('raceSub').textContent = 'Wait at the start line in a vehicle'; every(250, () => { $('raceMain').textContent = 'Starts in ' + left(); }); }
    if (d.state === 'countdown') { $('raceMain').textContent = 'Get ready'; $('raceSub').textContent = ''; $('count').hidden = false; every(100, () => { $('count').textContent = left() || 'GO'; }); }
    if (d.state === 'running') { $('raceSub').textContent = `Checkpoint ${d.next} of ${d.total}`; every(100, () => { $('raceMain').textContent = clock(performance.now() - from).slice(0, -1); }); }
  }

  // A question of ZEX: an amount to write, or a line to choose.
  function question(q) {
    const box = $('question');
    box.hidden = !q;
    if (!q) return box.replaceChildren();
    const give = (value, reason) => post('answer', value === undefined ? {} : { value, reason });
    const head = [el('h2', {}, q.title || ''), q.note && el('p', {}, q.note)], no = el('button', { type: 'button', class: 'quiet', onclick: () => give() }, 'Cancel');
    if (q.list) {
      box.replaceChildren(el('div', { class: 'card' }, head, el('div', { class: 'lines' }, q.list.map((l, i) => el('button', { type: 'button', class: 'quiet', onclick: () => give(i + 1) },
        el('span', {}, l.label, l.note && el('small', {}, l.note)), l.count !== undefined && l.count !== null && el('b', {}, String(l.count))))), no));
      box.querySelector('button').focus();
      return;
    }
    const n = el('input', { type: 'number', min: 1, step: 1, required: true }), why = q.reason && el('input', { required: true, maxLength: 120 });
    if (q.have) n.max = q.have;
    box.replaceChildren(el('form', { class: 'card', onsubmit: (e) => { e.preventDefault(); give(Number(n.value), why ? why.value : undefined); } }, head,
      el('label', {}, q.have ? 'Amount, ' + (q.count ? q.have : money(q.have)) + ' at most' : 'Amount', n), why && el('label', {}, q.reason, why),
      el('div', { class: 'tools' }, el('button', { class: 'act' }, q.ok || 'OK'), no)));
    n.focus();
  }

  const on = {
    open() { $('menu').hidden = false; tab = tab in pages && (tab !== 'admin' || info.admin) ? tab : 'home'; go(tab); },
    close() { $('menu').hidden = true; },
    player(p) { player = p; showHud(); refresh(); },
    start(d) { info.admin = d.admin; info.places = d.places; refresh(); },
    places(l) { info.places = l; if (!$('menu').hidden) draw(); },
    draft(n) { draft = n; if (!$('menu').hidden && tab === 'admin') draw(); },
    notify(d) { toast(d); },
    question,
    hud(d) { $('hud').hidden = !d.on; $('speed').hidden = d.speed === undefined || d.speed === null; $('speedNow').textContent = d.speed; $('speedUnit').textContent = info.unit; },
    race,
    raceDone(d) {
      race({ state: 'none' });
      const p = ['1st', '2nd', '3rd'][d.place - 1] || d.place + 'th';
      $('done').replaceChildren(el('strong', {}, d.of > 1 ? p + ' place' : 'Finished'), el('span', {}, `${d.name}: ${clock(d.ms)}`), d.cash > 0 && el('span', {}, '+' + money(d.cash)) || '');
      $('done').hidden = false; clearTimeout(doneTimer); doneTimer = setTimeout(() => { $('done').hidden = true; }, 7000);
    },
    dead(s) { $('dead').hidden = !s; if (s) $('deadText').textContent = `Back on your feet in ${s} seconds`; },
  };
  window.addEventListener('message', (e) => { const d = e.data; if (d && Object.hasOwn(on, d.action)) on[d.action](d.data); });
  window.addEventListener('keydown', (e) => {
    if (!$('question').hidden && e.key === 'Escape') { e.preventDefault(); post('answer', {}); return; }
    if (!$('menu').hidden && (e.key === 'Escape' || e.key === info.key)) { e.preventDefault(); post('close'); if (!inGame) on.close(); } });
  $('close').addEventListener('click', () => post('close'));

  window.vfBoot = async () => { const d = await post('ready'); Object.assign(info, d); if (!Array.isArray(info.places)) info.places = []; if (d.player) on.player(d.player); };
  if (inGame) window.vfBoot();
})();
