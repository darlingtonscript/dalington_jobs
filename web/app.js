(() => {
  const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'dalington_jobs';
  const post = (ev, data = {}) =>
    fetch(`https://${RES}/${ev}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data) })
      .then(r => r.json()).catch(() => ({}));

  const $ = id => document.getElementById(id);
  const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const money = n => '$' + Math.round(n).toLocaleString('en-US');

  let jobs = [], profile = {}, session = null, sel = null, vehSel = null, routeSel = null;
  let progTimer = null;

  const defaults = () => {
    const j = jobs.find(x => x.id === sel);
    if (!j) return;
    const lvl = (profile[j.id] || {}).level || 1;
    const v = j.vehicles.find(v => v.minLevel <= lvl);
    vehSel = v ? v.index : null;
    const r = j.routes.find(r => r.minLevel <= lvl);
    routeSel = r ? r.index : null;
  };

  function renderJobs() {
    $('jobs').innerHTML = jobs.map(j => {
      const p = profile[j.id] || { level: 1 };
      const live = session && session.job === j.id;
      return `<button class="job ${j.id === sel ? 'sel' : ''} ${live ? 'live' : ''}" data-job="${esc(j.id)}" style="--accent:${esc(j.color)}">
        <span class="ico">${esc(j.icon)}</span><b>${esc(j.label)}</b>
        <small>${live ? 'On shift' : 'Level ' + p.level}</small></button>`;
    }).join('');
  }

  function renderDetail() {
    const j = jobs.find(x => x.id === sel);
    const el = $('detail');
    if (!j) { el.innerHTML = ''; return; }
    const p = profile[j.id] || { level: 1, curXp: 0, needXp: 1, shifts: 0, done: 0, earned: 0 };
    const mine = session && session.job === j.id;
    const other = session && session.job !== j.id;
    const otherJob = other ? jobs.find(x => x.id === session.job) : null;
    const pct = p.maxed ? 100 : Math.min(100, (p.curXp / Math.max(1, p.needXp)) * 100);

    let html = `<div style="--accent:${esc(j.color)};display:contents">
      <div class="title"><span class="ico">${esc(j.icon)}</span><h2>${esc(j.label)}</h2><span class="lvl">Level ${p.level}</span></div>
      <p class="desc">${esc(j.description)}</p>
      <div>
        <div class="xp-row"><span>${p.maxed ? 'Max level reached' : 'Progress to level ' + (p.level + 1)}</span><span>${p.maxed ? '' : p.curXp + ' / ' + p.needXp + ' XP'}</span></div>
        <div class="bar"><i style="width:${pct}%"></i></div>
      </div>
      <div class="stats">
        <div class="stat"><b>${p.shifts}</b><span>Shifts worked</span></div>
        <div class="stat"><b>${p.done}</b><span>Tasks completed</span></div>
        <div class="stat"><b>${money(p.earned)}</b><span>Total earned</span></div>
      </div>`;

    if (other) {
      html += `<div class="note">You are on shift as <b>${esc(otherJob ? otherJob.label : session.job)}</b>. Clock out before starting a different job.</div>
        <div class="actions"><button class="btn danger" data-act="clockOut">Clock out</button></div></div>`;
      el.innerHTML = html; return;
    }

    if (!mine) {
      html += `<div><h3>Choose your vehicle</h3><div class="chips">` + j.vehicles.map(v => {
        const locked = v.minLevel > p.level;
        return `<button class="chip ${v.index === vehSel ? 'sel' : ''}" data-veh="${v.index}" ${locked ? 'disabled' : ''}>${esc(v.label)}<em>${locked ? 'Needs level ' + v.minLevel : ''}</em></button>`;
      }).join('') + `</div></div>`;
    }

    if (j.kind === 'route') {
      html += `<div><h3>${mine ? 'Pick your next route' : 'Choose a route'}</h3><div class="routes">` + j.routes.map(r => {
        const locked = r.minLevel > p.level;
        const pay = r.payMin === r.payMax ? money(r.payMin) : money(r.payMin) + ' – ' + money(r.payMax);
        return `<button class="route ${r.index === routeSel ? 'sel' : ''}" data-route="${r.index}" ${locked ? 'disabled' : ''}>
          <b>${esc(r.label)}</b><span class="pay">${pay}</span>
          <small>${r.stops} stop${r.stops === 1 ? '' : 's'}</small><small style="text-align:right">${locked ? 'Needs level ' + r.minLevel : 'Level bonus applies'}</small></button>`;
      }).join('') + `</div></div>`;
    } else {
      html += `<div class="note">Passengers are dispatched to you automatically. Fares start at ${money(j.fareBase || 0)} plus ${money(j.farePerKm || 0)} per kilometre, and tips are possible.</div>`;
    }

    html += `<div class="actions">`;
    if (!mine) {
      const ok = vehSel != null && (j.kind !== 'route' || routeSel != null);
      html += `<button class="btn primary" data-act="start" ${ok ? '' : 'disabled'}>Clock in and start</button>`;
    } else {
      if (session.hasTask) {
        html += `<button class="btn" data-act="cancel">Cancel current task</button>`;
      } else if (j.kind === 'route') {
        html += `<button class="btn primary" data-act="route" ${routeSel != null ? '' : 'disabled'}>Start route</button>`;
      } else {
        html += `<button class="btn primary" data-act="route">Request a passenger</button>`;
      }
      html += `<button class="btn danger" data-act="clockOut">Clock out</button>`;
    }
    html += `</div></div>`;
    el.innerHTML = html;
  }

  const render = () => { renderJobs(); renderDetail(); };

  document.addEventListener('click', e => {
    const t = e.target.closest('[data-job],[data-veh],[data-route],[data-act]');
    if (!t) return;
    if (t.dataset.job) { sel = t.dataset.job; defaults(); render(); }
    else if (t.dataset.veh) { vehSel = +t.dataset.veh; renderDetail(); }
    else if (t.dataset.route) { routeSel = +t.dataset.route; renderDetail(); }
    else if (t.dataset.act === 'start') post('startShift', { job: sel, vehicle: vehSel, route: routeSel || 0 });
    else if (t.dataset.act === 'route') post('startRoute', { route: routeSel || 0 });
    else if (t.dataset.act === 'cancel') post('cancelTask');
    else if (t.dataset.act === 'clockOut') post('clockOut');
  });

  $('closeBtn').addEventListener('click', () => post('close'));
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && !$('menu').classList.contains('hidden')) post('close'); });

  const handlers = {
    open(d) {
      jobs = d.jobs || []; profile = d.profile || {}; session = d.session || null;
      $('place').textContent = d.place || '';
      sel = (session && jobs.some(j => j.id === session.job)) ? session.job : (jobs[0] && jobs[0].id);
      defaults(); render();
      $('menu').classList.remove('hidden');
    },
    close() { $('menu').classList.add('hidden'); },
    profile(d) { profile = d.profile || profile; session = d.session || null; render(); },
    hud(d) {
      const h = $('hud');
      if (!d.visible) { h.classList.add('hidden'); return; }
      h.classList.remove('hidden');
      $('hudIcon').textContent = d.icon || '';
      $('hudJob').textContent = d.job || '';
      $('hudLvl').textContent = 'Lv ' + (d.level || 1);
      $('hudTask').textContent = d.task || '';
      $('hudDist').textContent = d.dist != null ? d.dist + ' m away' : '';
      $('hudEarned').textContent = 'Shift ' + money(d.earned || 0);
      $('hudXp').style.width = (d.maxed ? 100 : Math.min(100, ((d.cur || 0) / Math.max(1, d.need || 1)) * 100)) + '%';
    },
    progress(d) {
      clearInterval(progTimer);
      $('progLabel').textContent = d.label || '';
      const fill = $('progFill'), start = performance.now(), dur = Math.max(300, d.duration || 1000);
      fill.style.width = '0%';
      $('progress').classList.remove('hidden');
      progTimer = setInterval(() => {
        const pc = Math.min(100, ((performance.now() - start) / dur) * 100);
        fill.style.width = pc + '%';
        if (pc >= 100) clearInterval(progTimer);
      }, 40);
    },
    progressEnd() { clearInterval(progTimer); $('progress').classList.add('hidden'); },
  };

  window.addEventListener('message', e => {
    const m = e.data;
    if (m && handlers[m.action]) handlers[m.action](m.data || {});
  });
})();
