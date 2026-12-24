import * as THREE from '../vendor/three.module.min.js';
import { buildVillage, LOCATIONS, SOLIDS, WORLD_HALF_X, WORLD_HALF_Z } from './world.js';

(() => {
  'use strict';

  // ==================== SAFE STORAGE ====================
  const SAVE_KEY = 'bocil_sim_3d_v1';
  const memStore = {};
  function safeGet(k) { try { return localStorage.getItem(k); } catch (_) { return memStore[k] || null; } }
  function safeSet(k, v) { memStore[k] = v; try { localStorage.setItem(k, v); } catch (_) {} }
  function safeRemove(k) { delete memStore[k]; try { localStorage.removeItem(k); } catch (_) {} }

  // ==================== AUDIO ====================
  let audioCtx = null;
  let soundEnabled = true;
  function ensureAudio() {
    if (!soundEnabled) return null;
    if (!audioCtx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (AC) audioCtx = new AC();
    }
    if (audioCtx && audioCtx.state === 'suspended') audioCtx.resume().catch(() => {});
    return audioCtx;
  }
  function tone(freq, dur = 0.08, type = 'sine', vol = 0.06, slide = 0) {
    const c = ensureAudio();
    if (!c) return;
    const now = c.currentTime;
    const o = c.createOscillator(), g = c.createGain();
    o.type = type;
    o.frequency.setValueAtTime(freq, now);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(40, freq + slide), now + dur);
    g.gain.setValueAtTime(vol, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + dur);
    o.connect(g); g.connect(c.destination);
    o.start(now); o.stop(now + dur + 0.01);
  }
  function sfx(k) {
    if (!soundEnabled) return;
    if (k === 'tap') tone(520, 0.05, 'triangle', 0.05, 80);
    else if (k === 'coin') { tone(880, 0.08, 'sine', 0.07); setTimeout(() => tone(1174, 0.14, 'sine', 0.07), 70); }
    else if (k === 'bell') { tone(740, 0.22, 'triangle', 0.07); setTimeout(() => tone(987, 0.3, 'triangle', 0.07), 150); }
    else if (k === 'splash') { tone(320, 0.12, 'sine', 0.06, -120); setTimeout(() => tone(460, 0.1, 'sine', 0.05, -180), 60); }
    else if (k === 'closed') { tone(230, 0.12, 'square', 0.04, -50); setTimeout(() => tone(185, 0.16, 'square', 0.04, -30), 110); }
    else if (k === 'ps') { tone(220, 0.16, 'triangle', 0.06, 220); setTimeout(() => tone(440, 0.18, 'sine', 0.06, 110), 130); setTimeout(() => tone(660, 0.22, 'sine', 0.05), 260); }
    else if (k === 'sleep') { tone(392, 0.2, 'sine', 0.05); setTimeout(() => tone(330, 0.2, 'sine', 0.05), 180); setTimeout(() => tone(261, 0.32, 'sine', 0.05), 360); }
  }

  // ==================== GAME STATE ====================
  const DAYS = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const ITEM_META = {
    cabai: { name: 'Cabai Merah', emoji: '🌶️', sell: 2500 },
    sawi: { name: 'Sayur Sawi', emoji: '🥬', sell: 2000 },
    jambu: { name: 'Jambu Air', emoji: '🍎', sell: 1500 },
    kumbang: { name: 'Kumbang Tanduk', emoji: '🪲', sell: 3000 },
    batu: { name: 'Batu Sungai', emoji: '🪨', sell: 1000 },
    ikan: { name: 'Ikan Kecil', emoji: '🐟', sell: 2000 },
    ketapel: { name: 'Ketapel Kayu', emoji: '🪵', sell: 0 }
  };

  function defaultState() {
    return {
      day: 1,
      minute: 6 * 60 + 15, // 06:15 crisp morning light
      energy: 92,
      mood: 84,
      money: 5000,
      pintar: 10,
      kebugaran: 10,
      teman: 10,
      attendedSchoolToday: false,
      garden: { stage: 1, wateredToday: false, crop: 'cabai' },
      inventory: { cabai: 0, sawi: 0, jambu: 1, kumbang: 0, batu: 0, ikan: 0, ketapel: 0 },
      px: -7.2,
      pz: -1.2,
      lastCurfewWarnDay: 0
    };
  }

  let state = loadState();
  function loadState() {
    try {
      const raw = safeGet(SAVE_KEY);
      if (raw) {
        const p = JSON.parse(raw);
        if (p && typeof p.day === 'number') {
          return Object.assign(defaultState(), p, {
            garden: Object.assign(defaultState().garden, p.garden || {}),
            inventory: Object.assign(defaultState().inventory, p.inventory || {})
          });
        }
      }
    } catch (_) {}
    return defaultState();
  }
  function saveState() { safeSet(SAVE_KEY, JSON.stringify(state)); }

  // ==================== THREE.JS SETUP ====================
  const canvas = document.getElementById('gameCanvas');
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.08;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x9bd2e8);
  scene.fog = new THREE.FogExp2(0xc4e2eb, 0.011);

  // 2.5D Oblique Diorama Camera (Harvest Moon / Warung Life Simulator angle!)
  const camera = new THREE.PerspectiveCamera(36, 16 / 9, 0.5, 160);
  let camZoom = 1.0; // 0.65 (close) .. 1.45 (wide overview)
  const camTarget = new THREE.Vector3(-4, 0.5, -1);

  // Lighting rig
  const hemiLight = new THREE.HemisphereLight(0xd9f0ff, 0x628044, 0.85);
  scene.add(hemiLight);

  const sunLight = new THREE.DirectionalLight(0xfff1cc, 1.55);
  sunLight.position.set(16, 26, 14);
  sunLight.castShadow = true;
  sunLight.shadow.mapSize.set(1024, 1024);
  sunLight.shadow.camera.near = 2;
  sunLight.shadow.camera.far = 75;
  sunLight.shadow.camera.left = -26;
  sunLight.shadow.camera.right = 26;
  sunLight.shadow.camera.top = 24;
  sunLight.shadow.camera.bottom = -24;
  sunLight.shadow.bias = -0.0005;
  scene.add(sunLight);

  const world = buildVillage(scene);
  world.player.root.position.set(state.px, 0, state.pz);
  world.updateGardenVisual(state.garden);

  // ==================== VIEWPORT & RESIZE ====================
  let viewW = 1, viewH = 1;
  function measureViewport() {
    const r = canvas.getBoundingClientRect();
    const w = Math.round(r.width || document.documentElement.clientWidth || window.innerWidth || 0);
    const h = Math.round(r.height || document.documentElement.clientHeight || window.innerHeight || 0);
    return { w, h };
  }
  function resize() {
    const { w, h } = measureViewport();
    if (w < 10 || h < 10) return;
    if (w !== viewW || h !== viewH) {
      viewW = w;
      viewH = h;
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      renderer.setPixelRatio(dpr);
      renderer.setSize(w, h, false);
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
      positionFloatingPanels();
    }
  }
  window.addEventListener('resize', resize);
  if (typeof ResizeObserver !== 'undefined') new ResizeObserver(resize).observe(canvas);
  resize();

  // ==================== SCHEDULE HELPERS ====================
  function isWeekend() { return ((state.day - 1) % 7) === 6; }
  function formatTime(min) {
    const m = Math.floor(min);
    return `${String(Math.floor(m / 60) % 24).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
  }
  function getPhaseInfo(min) {
    if (min < 360) return { name: 'Subuh', icon: '🌄', bg: '#f2b88b' };
    if (min < 600) return { name: 'Pagi', icon: '🌤️', bg: '#ffe694' };
    if (min < 870) return { name: 'Siang', icon: '☀️', bg: '#ffd25a' };
    if (min < 1020) return { name: 'Sore', icon: '🌇', bg: '#f59f5c' };
    if (min < 1110) return { name: 'Magrib', icon: '🌆', bg: '#c988a3' };
    return { name: 'Malam', icon: '🌙', bg: '#8ea8df' };
  }
  function getLocStatus(loc) {
    if (loc.id === 'rumah') return { open: true, label: state.minute >= 1020 ? 'Tidur & Ganti Hari' : 'Istirahat di Rumah' };
    if (loc.id === 'sekolah') {
      if (isWeekend()) return { open: false, reason: 'Hari Minggu! Sekolah libur, bebas main hari ini!' };
      if (state.attendedSchoolToday) return { open: false, reason: 'Kamu sudah ikut pelajaran hari ini.' };
      if (state.minute < loc.openMin) return { open: false, reason: 'Sekolah belum dibuka. Mulai jam 07:00!' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah jam 12:00, sekolah sudah pulang!' };
      return { open: true, label: 'Masuk Kelas' };
    }
    if (loc.id === 'sungai') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Air masih terlalu dingin pagi-pagi!' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah lewat jam 15:00! Air sungai mulai dingin & nanti dimarahin Ibu kalau mandi sore-sore.' };
      return { open: true, label: 'Mandi Sungai' };
    }
    if (loc.id === 'lapangan') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Teman-teman belum kumpul. Main bola mulai jam 12:00!' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah jam 17:00! Hari mulai gelap, teman-teman sudah pulang.' };
      return { open: true, label: 'Main Bola' };
    }
    if (loc.id === 'ps') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Rental PS Bang Jeko baru buka jam 12:00 siang!' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah jam 17:00! Kata Bang Jeko bocil wajib pulang dulu sebelum magrib!' };
      return { open: true, label: 'Main PS' };
    }
    if (loc.id === 'alas') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Alas masih berkabut, tunggu jam 08:00 dulu.' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah jam 16:30! Alas mulai gelap dan seram, jangan masuk.' };
      return { open: true, label: 'Masuk Alas' };
    }
    if (loc.id === 'kebun') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Masih gelap, tunggu jam 05:30.' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah jam 17:00, lanjutkan berkebun besok pagi.' };
      return { open: true, label: state.garden.stage === 3 ? 'Panen Kebun!' : 'Cek Kebun' };
    }
    if (loc.id === 'warung') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Warung Bu Siti baru buka jam 06:00.' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Warung Bu Siti sudah tutup (jam 20:00).' };
      return { open: true, label: 'Mampir Warung' };
    }
    if (loc.id === 'posronda') {
      if (state.minute < loc.openMin) return { open: false, reason: 'Pos Ronda baru ramai mulai jam 17:00 sore.' };
      if (state.minute >= loc.closeMin) return { open: false, reason: 'Sudah malam banget, bapak-bapak sudah istirahat.' };
      return { open: true, label: 'Nongkrong Ronda' };
    }
    return { open: true, label: 'Interaksi' };
  }

  function clampStat(v) { return Math.max(0, Math.min(100, Math.round(v))); }
  function advanceMinutes(delta) {
    state.minute += delta;
    if (state.minute >= 17 * 60 && state.lastCurfewWarnDay !== state.day) {
      state.lastCurfewWarnDay = state.day;
      sfx('bell');
    }
    if (state.minute >= 21 * 60 + 30 && !modalOpen) sleepNextDay(true);
  }

  // ==================== PROJECTED 3D LABELS ====================
  const labelsContainer = document.getElementById('worldLabels');
  const labelEls = new Map();
  for (const loc of LOCATIONS) {
    const el = document.createElement('button');
    el.type = 'button';
    el.className = 'world-label';
    el.innerHTML = `<span class="wl-dot"></span><span>${loc.icon} ${loc.name}</span>`;
    el.addEventListener('click', (e) => {
      e.stopPropagation();
      if (!started || modalOpen) return;
      ensureAudio();
      sfx('tap');
      const d = Math.hypot(playerPos.x - loc.ix, playerPos.z - loc.iz);
      if (d < loc.radius) interactWith(loc);
      else {
        setTapTarget(loc.ix, loc.iz, loc.id);
        showToast(`Jalan ke ${loc.name}...`);
      }
    });
    labelsContainer.appendChild(el);
    labelEls.set(loc.id, el);
  }

  const floatPops = [];
  function spawnFloat3D(x, y, z, text) {
    const el = document.createElement('div');
    el.className = 'float-pop';
    el.textContent = text;
    document.body.appendChild(el);
    floatPops.push({ el, pos: new THREE.Vector3(x, y, z), life: 1.5 });
  }

  const projVec = new THREE.Vector3();
  function updateLabels(dt) {
    for (const loc of LOCATIONS) {
      const el = labelEls.get(loc.id);
      if (!started || modalOpen) {
        el.style.display = 'none';
        continue;
      }
      projVec.set(loc.x, loc.labelY, loc.z).project(camera);
      if (projVec.z > 1) { el.style.display = 'none'; continue; }
      const sx = (projVec.x * 0.5 + 0.5) * viewW;
      const sy = (-projVec.y * 0.5 + 0.5) * viewH;
      if (sx < -60 || sx > viewW + 60 || sy < 40 || sy > viewH - 35) {
        el.style.display = 'none';
        continue;
      }
      el.style.display = 'inline-flex';
      el.style.left = `${sx}px`;
      el.style.top = `${sy}px`;
      const st = getLocStatus(loc);
      el.classList.toggle('closed', !st.open && loc.id !== 'rumah');
    }

    for (let i = floatPops.length - 1; i >= 0; i--) {
      const f = floatPops[i];
      f.life -= dt;
      f.pos.y += dt * 1.4;
      projVec.copy(f.pos).project(camera);
      f.el.style.left = `${(projVec.x * 0.5 + 0.5) * viewW}px`;
      f.el.style.top = `${(-projVec.y * 0.5 + 0.5) * viewH}px`;
      f.el.style.opacity = String(Math.max(0, Math.min(1, f.life / 0.5)));
      if (f.life <= 0) {
        f.el.remove();
        floatPops.splice(i, 1);
      }
    }
  }

  // ==================== UI & MODALS ====================
  let started = false;
  let modalOpen = false;
  let speedMul = 1;
  let toastTimer = null;

  function showToast(msg) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 2600);
  }

  function positionFloatingPanels() {
    const top = document.querySelector('.hud-top');
    if (!top) return;
    const topPx = Math.max(54, Math.round(top.getBoundingClientRect().bottom + 7));
    const sched = document.getElementById('scheduleBox');
    const curfew = document.getElementById('curfewBanner');
    if (sched) {
      sched.style.top = `${topPx}px`;
      sched.style.maxHeight = `${Math.max(100, (viewH || 320) - topPx - 92)}px`;
    }
    if (curfew) curfew.style.top = `${topPx}px`;
  }

  function findNearestLocation() {
    let best = null, bestD = Infinity;
    for (const loc of LOCATIONS) {
      const d = Math.hypot(playerPos.x - loc.ix, playerPos.z - loc.iz);
      if (d < loc.radius && d < bestD) { best = loc; bestD = d; }
    }
    return best;
  }

  function updateHUD() {
    document.getElementById('clockText').textContent = formatTime(state.minute);
    const dayName = DAYS[(state.day - 1) % 7];
    document.getElementById('dateText').textContent = `Hari ${state.day} · ${dayName}${isWeekend() ? ' (Libur!)' : ''}`;
    const phase = getPhaseInfo(state.minute);
    document.getElementById('phaseIcon').textContent = phase.icon;
    const pill = document.getElementById('phasePill');
    pill.textContent = phase.name;
    pill.style.background = phase.bg;

    document.getElementById('energyBar').style.width = `${state.energy}%`;
    document.getElementById('moodBar').style.width = `${state.mood}%`;
    document.getElementById('moneyText').textContent = `Rp${state.money.toLocaleString('id-ID')}`;

    const curfew = document.getElementById('curfewBanner');
    if (started && state.minute >= 1020 && !modalOpen) {
      curfew.style.display = 'block';
      curfew.textContent = state.minute >= 1200
        ? '⚠️ Malam banget! Segera pulang tidur sebelum dicari Ibu!'
        : '🏠 Sudah jam 17:00! Rental PS & bola tutup — waktunya pulang!';
    } else curfew.style.display = 'none';

    positionFloatingPanels();

    const list = document.getElementById('scheduleList');
    if (list) {
      list.innerHTML = '';
      for (const loc of LOCATIONS) {
        const st = getLocStatus(loc);
        const row = document.createElement('div');
        row.className = 'sched-item';
        row.innerHTML = `
          <span class="sched-dot ${st.open ? 'dot-open' : 'dot-closed'}"></span>
          <span class="sched-name">${loc.icon} ${loc.name}</span>
          <span class="sched-hours">${loc.hoursLabel}</span>
        `;
        row.addEventListener('click', () => {
          sfx('tap');
          setTapTarget(loc.ix, loc.iz, loc.id);
          showToast(`Jalan ke ${loc.name}...`);
          if (viewW < 920) document.getElementById('scheduleBox').classList.add('collapsed');
        });
        list.appendChild(row);
      }
    }

    const near = findNearestLocation();
    const btn = document.getElementById('actionBtn');
    const lbl = document.getElementById('actionLabel');
    const sub = document.getElementById('actionSub');
    if (near) {
      const st = getLocStatus(near);
      btn.classList.remove('inactive');
      btn.classList.toggle('closed-state', !st.open && near.id !== 'rumah');
      lbl.textContent = `${near.icon} ${st.open ? st.label : 'Tutup'}`;
      sub.textContent = `${near.name} (${near.hoursLabel})`;
    } else {
      btn.classList.add('inactive');
      btn.classList.remove('closed-state');
      lbl.textContent = 'Dekati Lokasi';
      sub.textContent = 'Ketuk label / tanah';
    }
  }

  const modalOverlay = document.getElementById('modalOverlay');
  function openModal({ title, tag = 'BUKA', closed = false, body = '', choices = [] }) {
    modalOpen = true;
    clearTapTarget();
    joyVec.x = joyVec.y = 0;
    document.getElementById('modalTitle').textContent = title;
    const tagEl = document.getElementById('modalTag');
    tagEl.textContent = tag;
    tagEl.className = 'modal-tag' + (closed ? ' closed' : '');
    document.getElementById('modalBody').innerHTML = body;
    const list = document.getElementById('modalChoices');
    list.innerHTML = '';
    for (const ch of choices) {
      const b = document.createElement('button');
      b.className = 'choice-btn';
      b.disabled = !!ch.disabled;
      b.innerHTML = `<div><div class="choice-main">${ch.title}</div>${ch.desc ? `<div class="choice-desc">${ch.desc}</div>` : ''}</div>${ch.cost ? `<span class="choice-cost">${ch.cost}</span>` : ''}`;
      b.addEventListener('click', () => { if (!ch.disabled) ch.onClick(); });
      list.appendChild(b);
    }
    modalOverlay.classList.remove('hidden');
  }
  function closeModal() { modalOpen = false; modalOverlay.classList.add('hidden'); updateHUD(); }
  document.getElementById('modalCloseBtn').addEventListener('click', () => { sfx('tap'); closeModal(); });

  function interactWith(loc) {
    const st = getLocStatus(loc);
    if (!st.open && loc.id !== 'rumah') {
      sfx('closed');
      openModal({
        title: `${loc.icon} ${loc.name}`,
        tag: `TUTUP · ${loc.hoursLabel}`,
        closed: true,
        body: `<p style="margin:0;">${st.reason}</p><p style="margin:8px 0 0;font-size:12px;color:#7c5130;">Sekarang jam <b>${formatTime(state.minute)}</b>. Cek <b>Jadwal</b> buat aktivitas lain yang buka!</p>`,
        choices: []
      });
      return;
    }
    sfx('tap');

    if (loc.id === 'sekolah') {
      const late = state.minute >= 510;
      openModal({
        title: '🏫 SD Negeri 01',
        tag: late ? 'TERLAMBAT' : 'JAM SEKOLAH',
        body: late ? 'Datang lewat jam 08:30, untung Pak Guru cuma ngingetin supaya besok lebih pagi!' : 'Bel berbunyi nyaring! Teman-teman sudah rapi di kelas.',
        choices: [
          {
            title: '📚 Belajar Tekun di Kelas', desc: 'Catat pelajaran IPA & Matematika', cost: '-25 Energi',
            disabled: state.energy < 20,
            onClick: () => {
              sfx('bell'); state.energy = clampStat(state.energy - 25); state.mood = clampStat(state.mood - 4);
              state.pintar += late ? 4 : 7; state.attendedSchoolToday = true;
              advanceMinutes(Math.max(90, 720 - state.minute));
              spawnFloat3D(playerPos.x, 2.5, playerPos.z, '+Pintar! 📚');
              saveState(); closeModal(); showToast('Pulang sekolah! Waktunya main atau bantu kebun.');
            }
          },
          {
            title: '😄 Ngobrol & Jajan Kantin', desc: 'Makan gorengan bareng Budi', cost: '-Rp1.000',
            disabled: state.money < 1000,
            onClick: () => {
              sfx('coin'); state.money -= 1000; state.energy = clampStat(state.energy - 10);
              state.mood = clampStat(state.mood + 16); state.teman += 5; state.pintar += 2; state.attendedSchoolToday = true;
              advanceMinutes(Math.max(90, 720 - state.minute));
              spawnFloat3D(playerPos.x, 2.5, playerPos.z, '+Mood & Teman!');
              saveState(); closeModal(); showToast('Pulang sekolah hati senang!');
            }
          }
        ]
      });
    } else if (loc.id === 'kebun') {
      const g = state.garden;
      const stages = ['Kosong', 'Bibit Kecil', 'Mulai Besar', 'SIAP PANEN!'];
      const choices = [];
      if (g.stage === 3) {
        choices.push({
          title: `🧺 Panen ${ITEM_META[g.crop].name}`, desc: 'Ambil hasil kebun untuk dijual ke Warung Bu Siti', cost: '+2 Panen',
          onClick: () => {
            sfx('coin'); state.inventory[g.crop] = (state.inventory[g.crop] || 0) + 2;
            g.stage = 0; g.wateredToday = false; state.energy = clampStat(state.energy - 10); state.mood = clampStat(state.mood + 8);
            world.updateGardenVisual(g); advanceMinutes(30);
            spawnFloat3D(loc.x, 2.2, loc.z, `+2 ${ITEM_META[g.crop].emoji}`);
            saveState(); closeModal(); showToast(`Panen 2 ${ITEM_META[g.crop].name}!`);
          }
        });
      }
      if (g.stage === 0) {
        choices.push({
          title: '🌶️ Tanam Bibit Cabai', desc: 'Tumbuh dalam 3 hari jika disiram', cost: '-Rp1.000', disabled: state.money < 1000,
          onClick: () => { sfx('tap'); state.money -= 1000; g.crop = 'cabai'; g.stage = 1; g.wateredToday = false; world.updateGardenVisual(g); advanceMinutes(20); saveState(); closeModal(); showToast('Bibit cabai ditanam!'); }
        });
        choices.push({
          title: '🥬 Tanam Bibit Sawi', desc: 'Tumbuh segar di kebun', cost: '-Rp800', disabled: state.money < 800,
          onClick: () => { sfx('tap'); state.money -= 800; g.crop = 'sawi'; g.stage = 1; g.wateredToday = false; world.updateGardenVisual(g); advanceMinutes(20); saveState(); closeModal(); showToast('Bibit sawi ditanam!'); }
        });
      }
      if (g.stage > 0 && g.stage < 3) {
        choices.push({
          title: g.wateredToday ? '✅ Sudah Disiram Hari Ini' : '💧 Timba Air Sumur & Siram',
          desc: 'Bantu Ibu merawat kebun (+upah Rp1.000!)',
          cost: g.wateredToday ? 'Selesai' : '+Rp1.000',
          disabled: g.wateredToday || state.energy < 12,
          onClick: () => {
            sfx('splash'); g.wateredToday = true; state.energy = clampStat(state.energy - 12);
            state.mood = clampStat(state.mood + 6); state.money += 1000; world.updateGardenVisual(g); advanceMinutes(35);
            spawnFloat3D(loc.x, 2.2, loc.z, '+Rp1.000 💧');
            saveState(); closeModal(); showToast('Kebun segar! Ibu kasih uang jajan Rp1.000.');
          }
        });
      }
      openModal({
        title: '🌱 Kebun & Sumur', tag: stages[g.stage],
        body: `Status: <b>${stages[g.stage]}</b>${g.stage > 0 ? ` (${ITEM_META[g.crop].emoji} ${ITEM_META[g.crop].name})` : ''}. Siram tiap hari supaya tanaman 3D tumbuh besar!`,
        choices
      });
    } else if (loc.id === 'sungai') {
      openModal({
        title: '🌊 Sungai Desa', tag: 'TUTUP 15:00',
        body: `Air jernih sejuk! Sisa waktu sebelum jam 15:00: <b>${Math.max(0, Math.round(900 - state.minute))} menit</b>.`,
        choices: [
          {
            title: '🏊 Mandi & Ciprat-Ciprat Air', desc: 'Segarkan badan & pikiran', cost: '+20 Mood · +15 ⚡',
            onClick: () => { sfx('splash'); state.mood = clampStat(state.mood + 20); state.energy = clampStat(state.energy + 15); advanceMinutes(50); spawnFloat3D(playerPos.x, 2.3, playerPos.z, 'Segar! 🌊'); saveState(); closeModal(); showToast('Seger banget! Naik sebelum jam 3 sore ya.'); }
          },
          {
            title: '🐟 Cari Ikan / Batu Sungai', desc: 'Bisa dijual ke Warung Bu Siti', cost: '-10 Energi', disabled: state.energy < 10,
            onClick: () => {
              sfx('splash'); const k = Math.random() < 0.55 ? 'ikan' : 'batu';
              state.inventory[k] = (state.inventory[k] || 0) + 1; state.energy = clampStat(state.energy - 10); state.mood = clampStat(state.mood + 8);
              advanceMinutes(45); spawnFloat3D(playerPos.x, 2.3, playerPos.z, `+1 ${ITEM_META[k].emoji}`); saveState(); closeModal(); showToast(`Dapat 1 ${ITEM_META[k].name}!`);
            }
          }
        ]
      });
    } else if (loc.id === 'lapangan') {
      openModal({
        title: '⚽ Lapangan Bola', tag: 'TUTUP 17:00',
        body: 'Budi & anak-anak kampung sudah pasang gawang! Mau ikut tanding?',
        choices: [{
          title: '⚽ Main Bola Bareng Teman', desc: 'Latih kebugaran & persahabatan', cost: '-22 ⚡ · +18 Mood', disabled: state.energy < 22,
          onClick: () => {
            sfx('bell'); state.energy = clampStat(state.energy - 22); state.mood = clampStat(state.mood + 18); state.kebugaran += 6; state.teman += 5;
            ballVel.set((Math.random() > 0.5 ? 1 : -1) * 5.2, 0, (Math.random() - 0.5) * 3.4);
            advanceMinutes(60); spawnFloat3D(playerPos.x, 2.5, playerPos.z, 'GOL!! ⚽'); saveState(); closeModal(); showToast('Seru banget! Kamu cetak gol!');
          }
        }]
      });
    } else if (loc.id === 'alas') {
      openModal({
        title: '🌳 Alas (Hutan Desa)', tag: 'TUTUP 16:30',
        body: 'Pohon rindang penuh jambu liar & kumbang tanduk. Keluar sebelum jam 16:30 ya!',
        choices: [{
          title: '🔍 Jelajah & Cari Koleksi', desc: 'Bisa dapat jambu, kumbang, koin, atau ketapel!', cost: '-20 Energi', disabled: state.energy < 20,
          onClick: () => {
            sfx('tap'); state.energy = clampStat(state.energy - 20); state.mood = clampStat(state.mood + 12);
            const r = Math.random(); let txt = '';
            if (r < 0.35) { state.inventory.jambu += 2; txt = '2 Jambu Air 🍎'; }
            else if (r < 0.65) { state.inventory.kumbang += 1; txt = '1 Kumbang Tanduk 🪲'; }
            else if (r < 0.85) { state.money += 1500; txt = 'uang Rp1.500 💰'; }
            else { state.inventory.ketapel = 1; txt = 'Ketapel Kayu 🪵'; }
            advanceMinutes(60); spawnFloat3D(playerPos.x, 2.5, playerPos.z, txt); saveState(); closeModal(); showToast(`Dapat ${txt}!`);
          }
        }]
      });
    } else if (loc.id === 'ps') {
      openModal({
        title: '🎮 Rental PS Bang Jeko', tag: 'TUTUP 17:00',
        body: `Pintu rolling door sudah terbuka! Uang jajan: <b>Rp${state.money.toLocaleString('id-ID')}</b>.`,
        choices: [
          {
            title: '⚽ Winning Eleven (1 Jam)', desc: 'Tanding seru bareng Raka!', cost: '-Rp2.000', disabled: state.money < 2000,
            onClick: () => { sfx('ps'); state.money -= 2000; state.energy = clampStat(state.energy - 8); state.mood = clampStat(state.mood + 30); state.teman += 4; advanceMinutes(60); spawnFloat3D(playerPos.x, 2.5, playerPos.z, 'NOSTALGIA! 🎮'); saveState(); closeModal(); showToast('Menang dramatis 2-1 di menit akhir!'); }
          },
          {
            title: '🏁 CTR / Downhill (1 Jam)', desc: 'Balapan seru bikin lupa waktu!', cost: '-Rp2.000', disabled: state.money < 2000,
            onClick: () => { sfx('ps'); state.money -= 2000; state.energy = clampStat(state.energy - 10); state.mood = clampStat(state.mood + 32); advanceMinutes(60); spawnFloat3D(playerPos.x, 2.5, playerPos.z, 'JUARA 1! 🏆'); saveState(); closeModal(); showToast('Juara 1! Ingat cek jam sebelum jam 17:00.'); }
          }
        ]
      });
    } else if (loc.id === 'warung') {
      const choices = [{
        title: '🍧 Beli Es Lilin & Cilok', desc: 'Pulihkan energi & mood', cost: '-Rp1.500', disabled: state.money < 1500,
        onClick: () => { sfx('coin'); state.money -= 1500; state.energy = clampStat(state.energy + 28); state.mood = clampStat(state.mood + 14); advanceMinutes(15); spawnFloat3D(playerPos.x, 2.4, playerPos.z, '+Energi! 🍧'); saveState(); closeModal(); showToast('Segar banget es lilin Bu Siti!'); }
      }];
      let total = 0; const parts = [];
      for (const [k, m] of Object.entries(ITEM_META)) {
        const q = state.inventory[k] || 0;
        if (q > 0 && m.sell > 0) { total += q * m.sell; parts.push(`${m.emoji}${q}`); }
      }
      if (total > 0) {
        choices.push({
          title: `💰 Jual Koleksi (${parts.join(' ')})`, desc: 'Tukar hasil kebun & alas jadi uang jajan!', cost: `+Rp${total.toLocaleString('id-ID')}`,
          onClick: () => {
            sfx('coin'); for (const [k, m] of Object.entries(ITEM_META)) { if (m.sell > 0) state.inventory[k] = 0; }
            state.money += total; advanceMinutes(15); spawnFloat3D(playerPos.x, 2.4, playerPos.z, `+Rp${total.toLocaleString('id-ID')}`); saveState(); closeModal(); showToast(`Dapat Rp${total.toLocaleString('id-ID')} dari Bu Siti!`);
          }
        });
      }
      openModal({ title: '🏪 Warung Bu Siti', tag: 'BUKA 06–20', body: `Lampu bohlam hangat & toples kerupuk. Uangmu: <b>Rp${state.money.toLocaleString('id-ID')}</b>.`, choices });
    } else if (loc.id === 'posronda') {
      openModal({
        title: '🏮 Pos Ronda Desa', tag: '17:00–21:00',
        body: 'Lentera menyala keemasan di tengah malam desa yang adem. Bapak-bapak mulai ngopi.',
        choices: [{
          title: '☕ Dengar Cerita Ronda', desc: 'Suasana syahdu kampung malam hari', cost: '+12 Mood',
          onClick: () => { sfx('tap'); state.mood = clampStat(state.mood + 12); state.teman += 4; advanceMinutes(40); spawnFloat3D(playerPos.x, 2.4, playerPos.z, 'Adem! 🏮'); saveState(); closeModal(); showToast('Malam desa terasa damai.'); }
        }]
      });
    } else if (loc.id === 'rumah') {
      const canSleep = state.minute >= 1020;
      const choices = [];
      if (!canSleep) {
        choices.push({
          title: '🛋️ Istirahat Sebentar', desc: 'Rebahan di teras rumah', cost: '+22 Energi',
          onClick: () => { sfx('tap'); state.energy = clampStat(state.energy + 22); state.mood = clampStat(state.mood + 6); advanceMinutes(45); saveState(); closeModal(); showToast('Badan lebih segar!'); }
        });
      }
      choices.push({
        title: '😴 Tidur & Lanjut Besok Pagi', desc: 'Simpan progres, kebun tumbuh jika disiram, dapat uang jajan!', cost: '06:00',
        onClick: () => sleepNextDay(false)
      });
      openModal({
        title: '🏠 Rumah Keluarga', tag: canSleep ? 'WAKTUNYA PULANG' : 'ISTIRAHAT',
        body: canSleep ? 'Wangi masakan Ibu dari dapur! Mau tidur untuk ganti hari?' : 'Rumah teduh beratap genteng.',
        choices
      });
    }
  }

  function sleepNextDay(forced) {
    sfx('sleep');
    const log = [];
    if (state.garden.stage > 0 && state.garden.stage < 3 && state.garden.wateredToday) {
      state.garden.stage += 1;
      log.push(state.garden.stage === 3 ? '🌱 Kebunmu SIAP PANEN!' : '🌱 Tanaman kebun makin besar!');
    }
    state.garden.wateredToday = false;
    world.updateGardenVisual(state.garden);
    const allowance = forced ? 1500 : 3000;
    state.money += allowance;
    log.push(`💰 Uang jajan pagi: +Rp${allowance.toLocaleString('id-ID')}`);
    state.day += 1; state.minute = 360;
    state.energy = forced ? 75 : 95;
    state.mood = forced ? clampStat(state.mood - 8) : clampStat(Math.max(state.mood, 82));
    state.attendedSchoolToday = false;
    playerPos.set(-11.5, 0, -2.0);
    state.px = playerPos.x; state.pz = playerPos.z;
    saveState();
    openModal({
      title: `🌄 Hari ${state.day} — ${DAYS[(state.day - 1) % 7]}`,
      tag: isWeekend() ? 'HARI LIBUR!' : 'PAGI CERAH',
      body: `<p style="margin:0 0 6px;">${forced ? 'Semalam kemalaman dan dijemput Ibu!' : 'Ayam berkokok menyambut pagi baru yang cerah!'}</p><ul style="margin:0;padding-left:18px;">${log.map(x => `<li>${x}</li>`).join('')}</ul>`,
      choices: [{ title: '☀️ Mulai Hari Baru', cost: '06:00', onClick: closeModal }]
    });
  }

  function openBagModal() {
    sfx('tap');
    const cards = Object.entries(ITEM_META).map(([k, m]) => `<div class="inv-card"><div class="inv-emoji">${m.emoji}</div><div class="inv-name">${m.name}</div><div class="inv-qty">×${state.inventory[k] || 0}${m.sell ? ` · Rp${m.sell.toLocaleString('id-ID')}` : ''}</div></div>`).join('');
    openModal({
      title: '🎒 Tas & Catatan Bocil', tag: `Hari ${state.day}`,
      body: `<div class="stat-summary"><div class="stat-box"><strong>${state.pintar}</strong><span>📚 Pintar</span></div><div class="stat-box"><strong>${state.kebugaran}</strong><span>⚽ Bugar</span></div><div class="stat-box"><strong>${state.teman}</strong><span>🤝 Teman</span></div></div><div class="inv-grid">${cards}</div>`,
      choices: []
    });
  }

  // ==================== MOVEMENT & CONTROLS ====================
  const playerPos = world.player.root.position;
  let tapTarget = null, pendingLocId = null;
  const ballVel = new THREE.Vector3();
  const keys = {};
  const joyVec = { x: 0, y: 0 };
  let joyActive = false, joyId = null;

  function setTapTarget(x, z, locId = null) {
    tapTarget = new THREE.Vector2(Math.max(-22, Math.min(16, x)), Math.max(-15.5, Math.min(15.5, z)));
    pendingLocId = locId;
    world.targetRing.position.set(tapTarget.x, 0.08, tapTarget.y);
    world.targetRing.visible = true;
  }
  function clearTapTarget() {
    tapTarget = null;
    pendingLocId = null;
    world.targetRing.visible = false;
  }

  function isBlocked(nx, nz) {
    if (nx < -22.8 || nx > 16.5 || nz < -15.5 || nz > 15.8) return true;
    for (const [x1, x2, z1, z2] of SOLIDS) {
      if (nx > x1 - 0.55 && nx < x2 + 0.55 && nz > z1 - 0.55 && nz < z2 + 0.55) return true;
    }
    // River strip except bamboo bridge (-11.7 .. -8.7)
    const onBridge = nx > -11.8 && nx < -8.6 && nz > 2.6 && nz < 7.2;
    if (!onBridge) {
      if (nz > 3.55 && nz < 6.25 && nx < -4.2) return true;
      if (nx > -5.5 && nx < -2.3 && nz > 5.0 && nz < 14.5) {
        const lineX = -4.2 + (nz - 5.0) * 0.24;
        if (Math.abs(nx - lineX) < 1.35) return true;
      }
    }
    return false;
  }

  // Raycast click/tap on 3D ground
  const raycaster = new THREE.Raycaster();
  const pointer = new THREE.Vector2();
  canvas.addEventListener('pointerdown', (e) => {
    if (!started || modalOpen) return;
    ensureAudio();
    const r = canvas.getBoundingClientRect();
    pointer.x = ((e.clientX - r.left) / r.width) * 2 - 1;
    pointer.y = -((e.clientY - r.top) / r.height) * 2 + 1;
    raycaster.setFromCamera(pointer, camera);
    const hits = raycaster.intersectObject(world.pickPlane);
    if (hits.length > 0) {
      const pt = hits[0].point;
      setTapTarget(pt.x, pt.z, null);
    }
  });

  // Virtual Joystick
  const joyEl = document.getElementById('joystick');
  const joyKnob = document.getElementById('joyKnob');
  function moveJoy(cx, cy) {
    const r = joyEl.getBoundingClientRect();
    const maxR = r.width * 0.35;
    let dx = cx - (r.left + r.width / 2), dy = cy - (r.top + r.height / 2);
    const d = Math.hypot(dx, dy);
    if (d > maxR) { dx = (dx / d) * maxR; dy = (dy / d) * maxR; }
    joyKnob.style.transform = `translate(${dx}px, ${dy}px)`;
    joyVec.x = dx / maxR; joyVec.y = dy / maxR;
    if (d > 6) clearTapTarget();
  }
  joyEl.addEventListener('pointerdown', (e) => {
    if (!started || modalOpen) return;
    e.stopPropagation(); ensureAudio();
    joyActive = true; joyId = e.pointerId; joyEl.setPointerCapture(e.pointerId);
    moveJoy(e.clientX, e.clientY);
  });
  joyEl.addEventListener('pointermove', (e) => { if (joyActive && e.pointerId === joyId) moveJoy(e.clientX, e.clientY); });
  function endJoy(e) { if (e.pointerId !== joyId) return; joyActive = false; joyId = null; joyVec.x = joyVec.y = 0; joyKnob.style.transform = 'translate(0,0)'; }
  joyEl.addEventListener('pointerup', endJoy);
  joyEl.addEventListener('pointercancel', endJoy);

  window.addEventListener('keydown', (e) => {
    const k = e.key.toLowerCase(); keys[k] = true;
    if ((k === 'e' || k === ' ' || k === 'enter') && started && !modalOpen) {
      const n = findNearestLocation(); if (n) { e.preventDefault(); interactWith(n); }
    }
  });
  window.addEventListener('keyup', (e) => { keys[e.key.toLowerCase()] = false; });

  // HUD buttons
  document.getElementById('startBtn').addEventListener('click', () => {
    ensureAudio(); sfx('bell'); started = true;
    document.getElementById('titleScreen').classList.add('hidden');
    document.getElementById('hud').classList.remove('hidden');
    resize();
    if (viewW >= 1040) document.getElementById('scheduleBox').classList.remove('collapsed');
    else document.getElementById('scheduleBox').classList.add('collapsed');
    updateHUD();
    showToast('Selamat datang di Bocil Simulator 3D! Ketuk label atau tanah untuk jalan.');
  });

  const resetBtn = document.getElementById('resetSaveBtn');
  if (safeGet(SAVE_KEY)) resetBtn.style.display = 'inline-block';
  resetBtn.addEventListener('click', () => {
    safeRemove(SAVE_KEY); state = defaultState();
    playerPos.set(state.px, 0, state.pz); world.updateGardenVisual(state.garden);
    resetBtn.style.display = 'none'; showToast('Progres direset ke Hari 1.');
  });

  document.querySelectorAll('.speed-btn').forEach(b => b.addEventListener('click', () => {
    sfx('tap'); speedMul = Number(b.dataset.speed);
    document.querySelectorAll('.speed-btn').forEach(x => x.classList.toggle('active', x === b));
  }));
  document.getElementById('schedToggleBtn').addEventListener('click', () => { sfx('tap'); document.getElementById('scheduleBox').classList.toggle('collapsed'); });
  document.getElementById('bagBtn').addEventListener('click', openBagModal);
  document.getElementById('soundBtn').addEventListener('click', () => {
    soundEnabled = !soundEnabled;
    document.getElementById('soundBtn').textContent = soundEnabled ? '🔊' : '🔇';
    if (soundEnabled) sfx('tap');
  });
  document.getElementById('actionBtn').addEventListener('click', () => { const n = findNearestLocation(); if (n) interactWith(n); });
  document.getElementById('zoomInBtn').addEventListener('click', () => { camZoom = Math.max(0.62, camZoom - 0.14); sfx('tap'); });
  document.getElementById('zoomOutBtn').addEventListener('click', () => { camZoom = Math.min(1.5, camZoom + 0.14); sfx('tap'); });

  // ==================== DAY-NIGHT 3D LIGHTING ====================
  const cSkyMorning = new THREE.Color(0x9bd2e8);
  const cSkyGold = new THREE.Color(0xf2a766);
  const cSkyNight = new THREE.Color(0x162042);
  const cSunDay = new THREE.Color(0xfff3cf);
  const cSunGold = new THREE.Color(0xff9c4a);
  const cSunNight = new THREE.Color(0x637ec2);
  const tmpSky = new THREE.Color();

  function updateAtmosphere(min, elapsed) {
    // 0 = bright day, 1 = full cozy night
    let nightFactor = 0;
    let goldFactor = 0;
    if (min < 420) {
      goldFactor = Math.max(0, 1 - (min - 340) / 80);
    } else if (min >= 870 && min < 1030) {
      goldFactor = (min - 870) / 160;
    } else if (min >= 1030 && min < 1140) {
      const t = (min - 1030) / 110;
      goldFactor = 1 - t;
      nightFactor = t;
    } else if (min >= 1140) {
      nightFactor = 1;
    }

    tmpSky.copy(cSkyMorning).lerp(cSkyGold, goldFactor * 0.85).lerp(cSkyNight, nightFactor);
    scene.background.copy(tmpSky);
    scene.fog.color.copy(tmpSky);
    scene.fog.density = 0.0085 + nightFactor * 0.0075 + goldFactor * 0.002;

    // Arc sun across sky
    const sunProg = Math.max(0, Math.min(1, (min - 330) / 720));
    const sunAngle = Math.PI * (0.12 + sunProg * 0.76);
    sunLight.position.set(Math.cos(sunAngle) * 28, Math.sin(sunAngle) * 26 + 4, 14);
    sunLight.color.copy(cSunDay).lerp(cSunGold, goldFactor).lerp(cSunNight, nightFactor);
    sunLight.intensity = 1.65 - nightFactor * 1.15 - goldFactor * 0.2;
    hemiLight.intensity = 0.88 - nightFactor * 0.56;
    hemiLight.color.setHex(nightFactor > 0.5 ? 0x4b64a8 : 0xdcf1ff);

    // Warm glowing streetlamps, rumah porch, warung bulb, pos ronda lantern!
    const lampOn = min >= 1015 ? Math.min(1, (min - 1005) / 55) : 0;
    for (const l of world.lampLights) l.intensity = lampOn * 28;
    for (const b of world.lampBulbs) b.material.color.setHex(lampOn > 0.1 ? 0xffe285 : 0xe4eaed);
    for (const w of world.emissiveWindows) {
      w.emissiveIntensity = lampOn * 2.2;
      w.color.setHex(lampOn > 0.2 ? 0xffd275 : 0x7aa6bd);
    }
    for (const s of world.schoolWindows) s.emissiveIntensity = (min >= 420 && min < 720) ? 0.5 : 0;

    // Rental PS rolling shutter opens 12:00–17:00!
    const psOpen = min >= 720 && min < 1020;
    const targetShutterY = psOpen ? 2.55 : 1.1;
    world.psShutter.position.y += (targetShutterY - world.psShutter.position.y) * 0.1;
    world.psShutter.scale.y += ((psOpen ? 0.18 : 1.0) - world.psShutter.scale.y) * 0.1;
    world.psLight.intensity = psOpen ? 10 : 0;

    // Fireflies drift & glow softly at dusk/night!
    world.ffMat.opacity = Math.max(0, Math.min(0.95, (nightFactor + goldFactor * 0.25) * 0.95));
    const arr = world.fireflies.geometry.attributes.position.array;
    for (let i = 0; i < world.ffSeeds.length; i++) {
      const s = world.ffSeeds[i];
      arr[i * 3] = s.x + Math.sin(elapsed * 0.8 + s.phase) * 0.9;
      arr[i * 3 + 1] = s.y + Math.sin(elapsed * 1.5 + s.phase * 1.4) * 0.35;
      arr[i * 3 + 2] = s.z + Math.cos(elapsed * 0.7 + s.phase) * 0.9;
    }
    world.fireflies.geometry.attributes.position.needsUpdate = true;

    // NPC hangout visibility (12:00–17:00)
    const hang = min >= 720 && min < 1020;
    world.npcBudi.root.visible = hang;
    world.npcRaka.root.visible = hang;
  }

  // ==================== MAIN UPDATE & RENDER LOOP ====================
  let elapsed = 0, walkPhase = 0, hudTimer = 0;
  let lastT = performance.now();

  function frame(now) {
    requestAnimationFrame(frame);
    const dt = Math.min(0.05, (now - lastT) / 1000);
    lastT = now;
    elapsed += dt;
    resize();

    if (started && !modalOpen && speedMul > 0) {
      advanceMinutes(dt * 1.9 * speedMul);
    }

    // Player movement
    let moving = false;
    if (started && !modalOpen) {
      let mx = joyVec.x, mz = joyVec.y;
      if (keys['w'] || keys['arrowup']) mz -= 1;
      if (keys['s'] || keys['arrowdown']) mz += 1;
      if (keys['a'] || keys['arrowleft']) mx -= 1;
      if (keys['d'] || keys['arrowright']) mx += 1;

      if (Math.hypot(mx, mz) > 0.08) {
        const len = Math.hypot(mx, mz);
        if (len > 1) { mx /= len; mz /= len; }
      } else if (tapTarget) {
        const dx = tapTarget.x - playerPos.x;
        const dz = tapTarget.y - playerPos.z;
        const d = Math.hypot(dx, dz);
        if (d < 0.45) {
          const id = pendingLocId;
          clearTapTarget();
          if (id) {
            const loc = LOCATIONS.find(l => l.id === id);
            if (loc) interactWith(loc);
          }
        } else {
          mx = dx / d; mz = dz / d;
        }
      }

      const spd = 6.2;
      const nx = playerPos.x + mx * spd * dt;
      const nz = playerPos.z + mz * spd * dt;
      if (!isBlocked(nx, playerPos.z)) playerPos.x = nx;
      if (!isBlocked(playerPos.x, nz)) playerPos.z = nz;

      moving = Math.hypot(mx, mz) > 0.08;
      if (moving) {
        const targetRot = Math.atan2(mx, mz);
        let diff = targetRot - world.player.root.rotation.y;
        while (diff > Math.PI) diff -= Math.PI * 2;
        while (diff < -Math.PI) diff += Math.PI * 2;
        world.player.root.rotation.y += diff * Math.min(1, dt * 12);
        walkPhase += dt * 12;
      }

      // Kick soccer ball when near!
      const bdx = world.ball.position.x - playerPos.x;
      const bdz = world.ball.position.z - playerPos.z;
      const bd = Math.hypot(bdx, bdz);
      if (bd < 0.95 && bd > 0.01) {
        ballVel.set((bdx / bd) * 5.2, 0, (bdz / bd) * 5.2);
      }

      state.px = playerPos.x; state.pz = playerPos.z;
    }

    // Chibi limb animation
    const swing = moving ? Math.sin(walkPhase) * 0.65 : 0;
    const bob = moving ? Math.abs(Math.sin(walkPhase)) * 0.1 : Math.sin(elapsed * 2.5) * 0.02;
    world.player.leftLeg.rotation.x = swing;
    world.player.rightLeg.rotation.x = -swing;
    world.player.leftArm.rotation.x = -swing * 0.85;
    world.player.rightArm.rotation.x = swing * 0.85;
    world.player.body.position.y = bob;

    // Ball physics
    world.ball.position.addScaledVector(ballVel, dt);
    world.ball.rotation.x += ballVel.z * dt * 2.2;
    world.ball.rotation.z -= ballVel.x * dt * 2.2;
    ballVel.multiplyScalar(Math.pow(0.18, dt));
    world.ball.position.x = Math.max(-16.8, Math.min(-7.2, world.ball.position.x));
    world.ball.position.z = Math.max(6.7, Math.min(12.9, world.ball.position.z));

    // Ambient river, flag, trees, chickens
    world.waterTex.offset.x -= dt * 0.24;
    world.flagGroup.rotation.y = Math.sin(elapsed * 3.8) * 0.22;
    for (const s of world.swayObjects) {
      s.obj.rotation.z = Math.sin(elapsed * 1.4 + s.phase) * 0.04;
    }
    for (const c of world.chickens) {
      if (c.wait > 0) {
        c.wait -= dt;
        if (c.wait <= 0) { c.tx = -2.2 + Math.random() * 5.2; c.tz = -1.6 + Math.random() * 2.6; }
      } else {
        const dx = c.tx - c.mesh.position.x, dz = c.tz - c.mesh.position.z, d = Math.hypot(dx, dz);
        if (d < 0.2) c.wait = 1.5 + Math.random() * 2;
        else {
          c.mesh.position.x += (dx / d) * 1.05 * dt;
          c.mesh.position.z += (dz / d) * 1.05 * dt;
          c.mesh.rotation.y = Math.atan2(dx, dz) - Math.PI / 2;
        }
      }
    }
    if (world.targetRing.visible) {
      const s = 1 + Math.sin(elapsed * 7) * 0.16;
      world.targetRing.scale.set(s, s, 1);
    }

    // Atmosphere & lighting
    updateAtmosphere(state.minute, elapsed);

    // Smooth 2.5D diorama camera follow (gentle scenic orbit on title screen!)
    const tx = started ? playerPos.x : Math.sin(elapsed * 0.14) * 5.5 - 1.5;
    const tz = started ? playerPos.z : Math.cos(elapsed * 0.11) * 2.5 - 0.5;
    camTarget.x += (tx - camTarget.x) * Math.min(1, dt * 5);
    camTarget.z += (tz - camTarget.z) * Math.min(1, dt * 5);

    const dist = 24 * camZoom;
    camera.position.set(camTarget.x + dist * 0.32, dist * 0.78, camTarget.z + dist * 0.88);
    camera.lookAt(camTarget.x, 0.5, camTarget.z);

    renderer.render(scene, camera);
    updateLabels(dt);

    hudTimer += dt;
    if (hudTimer >= 0.25) {
      hudTimer = 0;
      if (started) updateHUD();
    }
  }

  // Expose tiny helper for automated visual verification (morning / golden hour / night)
  window.__bocilDebug = {
    setMinute(m) { state.minute = m; updateHUD(); },
    start() { document.getElementById('startBtn').click(); },
    focus(x, z, zoom = 1.0) { playerPos.set(x, 0, z); camTarget.set(x, 0.5, z); camZoom = zoom; }
  };

  requestAnimationFrame(frame);
})();
