/**
 * CodePath App Shell, Router, Home Dashboard, Progress, Settings & Confetti
 * -------------------------------------------------------------------------
 * Keeps Learn Track ("codepath_learn") and CP Track ("codepath_cp") strictly
 * independent while presenting unified home summary cards, progress view,
 * and settings.
 */

const CodePathApp = (() => {
  const state = {
    route: 'home', // 'home' | 'learn' | 'cp' | 'progress' | 'settings'
    indexData: null
  };

  function escapeHtml(str) {
    if (str === null || str === undefined) return '';
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function getTodayISO() {
    const now = new Date();
    const y = now.getFullYear();
    const m = String(now.getMonth() + 1).padStart(2, '0');
    const d = String(now.getDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
  }

  function getElapsedDayNumber(startDateISO) {
    if (!startDateISO) return 1;
    const [sy, sm, sd] = startDateISO.split('-').map(Number);
    const start = new Date(sy, sm - 1, sd);
    const now = new Date();
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    return Math.max(1, Math.floor((today - start) / 86400000) + 1);
  }

  function computeStreak(activeDates) {
    if (!Array.isArray(activeDates) || activeDates.length === 0) return 0;
    const unique = new Set(activeDates);
    const now = new Date();
    const cursor = new Date(now.getFullYear(), now.getMonth(), now.getDate());

    const fmt = (dt) =>
      `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;

    if (!unique.has(fmt(cursor))) {
      cursor.setDate(cursor.getDate() - 1);
      if (!unique.has(fmt(cursor))) return 0;
    }

    let streak = 0;
    while (unique.has(fmt(cursor))) {
      streak += 1;
      cursor.setDate(cursor.getDate() - 1);
    }
    return streak;
  }

  function getInitials(name) {
    const clean = String(name || 'Coder').trim();
    if (!clean) return 'CP';
    const parts = clean.split(/\s+/);
    if (parts.length >= 2) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return clean.slice(0, 2).toUpperCase();
  }

  function showToast(message) {
    const container = document.getElementById('toast-container');
    if (!container) return;
    const toast = document.createElement('div');
    toast.className = 'toast';
    toast.textContent = message;
    container.appendChild(toast);
    setTimeout(() => toast.remove(), 2500);
  }

  /**
   * Lightweight canvas confetti celebration when a module or full day finishes.
   */
  function launchConfetti() {
    const canvas = document.getElementById('confetti-canvas');
    if (!canvas || !canvas.getContext) return;
    const ctx = canvas.getContext('2d');
    canvas.width = window.innerWidth;
    canvas.height = window.innerHeight;

    const isDark = document.documentElement.getAttribute('data-theme-mode') === 'dark';
    const palette = isDark
      ? ['#FFFFFF', '#D4D4D4', '#A3A3A3', '#737373']
      : ['#4F2DFF', '#2563EB', '#16A34A', '#EA580C', '#EC4899'];

    const pieces = Array.from({ length: 65 }, () => ({
      x: canvas.width * (0.2 + Math.random() * 0.6),
      y: canvas.height * 0.35 + Math.random() * 40,
      vx: (Math.random() - 0.5) * 9,
      vy: -Math.random() * 10 - 3,
      size: 5 + Math.random() * 5,
      color: palette[Math.floor(Math.random() * palette.length)],
      rot: Math.random() * Math.PI * 2,
      vRot: (Math.random() - 0.5) * 0.25,
      alpha: 1
    }));

    let frame = 0;
    function tick() {
      frame += 1;
      ctx.clearRect(0, 0, canvas.width, canvas.height);
      let alive = false;
      pieces.forEach((p) => {
        p.x += p.vx;
        p.y += p.vy;
        p.vy += 0.36;
        p.rot += p.vRot;
        p.alpha = Math.max(0, p.alpha - 0.014);
        if (p.alpha > 0 && p.y < canvas.height + 20) {
          alive = true;
          ctx.save();
          ctx.globalAlpha = p.alpha;
          ctx.translate(p.x, p.y);
          ctx.rotate(p.rot);
          ctx.fillStyle = p.color;
          ctx.fillRect(-p.size / 2, -p.size / 2, p.size, p.size * 0.65);
          ctx.restore();
        }
      });
      if (alive && frame < 110) {
        window.requestAnimationFrame(tick);
      } else {
        ctx.clearRect(0, 0, canvas.width, canvas.height);
      }
    }
    window.requestAnimationFrame(tick);
  }

  const THEMES = [
    { id: 'light', name: 'Light', mode: 'light', swatches: ['#F6F6FA', '#FFFFFF', '#4F2DFF'] },
    { id: 'dark', name: 'Dark', mode: 'dark', swatches: ['#0A0A0A', '#121212', '#FFFFFF'] },
    { id: 'amoled', name: 'AMOLED Black', mode: 'dark', swatches: ['#000000', '#0B0B0F', '#6366F1'] },
    { id: 'midnight', name: 'Midnight Blue', mode: 'dark', swatches: ['#0B1222', '#121C33', '#38BDF8'] },
    { id: 'forest', name: 'Forest Green', mode: 'dark', swatches: ['#0D1B14', '#13281E', '#10B981'] },
    { id: 'ocean', name: 'Ocean', mode: 'light', swatches: ['#EEF8FF', '#FFFFFF', '#0284C7'] },
    { id: 'sunset', name: 'Sunset', mode: 'light', swatches: ['#FFF7F0', '#FFFFFF', '#EA580C'] },
    { id: 'rose', name: 'Rose', mode: 'light', swatches: ['#FFF5F7', '#FFFFFF', '#E11D48'] },
    { id: 'lavender', name: 'Lavender', mode: 'light', swatches: ['#F6F4FF', '#FFFFFF', '#7C3AED'] },
    { id: 'coffee', name: 'Coffee', mode: 'dark', swatches: ['#1C1410', '#261C16', '#D97706'] },
    { id: 'solarized', name: 'Solarized', mode: 'light', swatches: ['#FDF6E3', '#FFFDF7', '#268BD2'] },
    { id: 'nord', name: 'Nord', mode: 'dark', swatches: ['#2E3440', '#3B4252', '#88C0D0'] }
  ];

  const UI_FONTS = [
    'Inter', 'Poppins', 'Roboto', 'Montserrat',
    'Nunito', 'Lora', 'Fira Sans', 'Space Grotesk'
  ];

  const CODE_FONTS = [
    'Fira Code', 'JetBrains Mono', 'Source Code Pro', 'Roboto Mono'
  ];

  const FONT_SIZES = [
    { id: 'small', label: 'Small', px: '14px' },
    { id: 'medium', label: 'Medium', px: '16px' },
    { id: 'large', label: 'Large', px: '18px' },
    { id: 'xlarge', label: 'Extra Large', px: '20px' }
  ];

  function applyAppearance(partial) {
    const current = CodePathStorage.getAppearance();
    const prefs = { ...current, ...(partial || {}) };
    const meta = THEMES.find((t) => t.id === prefs.theme) || THEMES[0];
    const sizeMeta = FONT_SIZES.find((s) => s.id === prefs.fontSize) || FONT_SIZES[1];

    const root = document.documentElement;
    root.setAttribute('data-theme', meta.id);
    root.setAttribute('data-theme-mode', meta.mode);
    root.style.setProperty('--font-body', `'${prefs.uiFont}', -apple-system, BlinkMacSystemFont, sans-serif`);
    root.style.setProperty('--font-heading', `'${prefs.uiFont === 'Lora' ? 'Lora' : prefs.uiFont}', -apple-system, BlinkMacSystemFont, sans-serif`);
    root.style.setProperty('--font-mono', `'${prefs.codeFont}', ui-monospace, SFMono-Regular, Menlo, Consolas, monospace`);
    root.style.setProperty('--font-base-size', sizeMeta.px);

    CodePathStorage.saveAppearance(prefs);

    const icon = document.getElementById('quick-theme-icon');
    const lightSheet = document.getElementById('hljs-light');
    const darkSheet = document.getElementById('hljs-dark');

    if (meta.mode === 'dark') {
      if (icon) icon.textContent = '☀️';
      if (lightSheet) lightSheet.disabled = true;
      if (darkSheet) darkSheet.disabled = false;
    } else {
      if (icon) icon.textContent = '🌙';
      if (lightSheet) lightSheet.disabled = false;
      if (darkSheet) darkSheet.disabled = true;
    }
    return prefs;
  }

  /**
   * Apply dark/light or named theme and sync highlight.js stylesheets.
   */
  function applyTheme(theme) {
    applyAppearance({ theme });
  }

  function setReadingProgressVisible(visible, pct = 0) {
    const wrap = document.getElementById('reading-progress-wrap');
    const fill = document.getElementById('reading-progress-fill');
    if (!wrap || !fill) return;
    wrap.hidden = !visible;
    fill.style.width = `${Math.max(0, Math.min(100, pct))}%`;
  }

  async function loadDataIndex() {
    if (state.indexData) return state.indexData;
    const res = await fetch('data/index.json');
    if (!res.ok) throw new Error(`Unable to load data/index.json (${res.status})`);
    state.indexData = await res.json();
    return state.indexData;
  }

  function navigate(route) {
    state.route = route;
    if (route !== 'learn') {
      setReadingProgressVisible(false);
    }
    document.querySelectorAll('.bnav-item').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.route === route);
    });
    window.scrollTo({ top: 0, behavior: 'smooth' });
    render();
  }

  /**
   * Build an animated circular SVG percentage ring.
   */
  function renderRingSvg(pct, strokeColor, displayLabel) {
    const r = 21;
    const c = 2 * Math.PI * r;
    const clamped = Math.max(0, Math.min(100, pct));
    const offset = c - (clamped / 100) * c;
    const isDark = document.documentElement.getAttribute('data-theme-mode') === 'dark';
    const finalStroke = isDark ? 'var(--accent)' : strokeColor;

    return `
      <div class="ring-wrap">
        <svg class="ring-svg" viewBox="0 0 54 54">
          <circle class="ring-bg" cx="27" cy="27" r="${r}"></circle>
          <circle class="ring-fg" cx="27" cy="27" r="${r}"
            stroke="${finalStroke}"
            stroke-dasharray="${c.toFixed(2)}"
            stroke-dashoffset="${offset.toFixed(2)}"></circle>
        </svg>
        <span class="ring-pct">${escapeHtml(displayLabel || `${clamped}%`)}</span>
      </div>
    `;
  }

  /**
   * Compute independent stats for Home, Daily Progress grid, and Progress tab.
   */
  function computeIndependentSummaries() {
    const learnData = CodePathStorage.getLearnState();
    const cpData = CodePathStorage.getCPState();

    // Learn summary
    let learnDone = 0;
    let learnTotal = 0;
    let learnModulesDone = 0;
    let learnModulesTotal = 0;
    let learnStreak = 0;
    let quizzesCompleted = 0;
    let quizzesTotal = 0;

    if (learnData && Array.isArray(learnData.schedule)) {
      const allTasks = learnData.schedule.flatMap((d) => d.tasks || []);
      learnTotal = allTasks.length;
      learnDone = allTasks.filter((t) => t.completed).length;
      learnModulesTotal = (learnData.modulesSnapshot || []).length;
      learnModulesDone = (learnData.completedModuleIds || []).length;
      learnStreak = computeStreak(learnData.activityDates);

      quizzesTotal = learnModulesTotal;
      quizzesCompleted = Object.values(learnData.quizScores || {}).filter(
        (q) => q && Object.keys(q.answers || {}).length > 0
      ).length;
    }

    // CP summary
    let cpDone = 0;
    let cpTotal = 0;
    let cpStreak = 0;

    if (cpData && Array.isArray(cpData.schedule)) {
      cpTotal = cpData.totalProblems || 0;
      cpDone = Array.isArray(cpData.solvedProblemIds) ? cpData.solvedProblemIds.length : 0;
      cpStreak = computeStreak(cpData.activityDates);
    }

    const totalDone = learnDone + cpDone;
    const totalTasks = learnTotal + cpTotal;
    const combinedPct = totalTasks > 0 ? Math.round((totalDone / totalTasks) * 100) : 0;
    const bestStreak = Math.max(learnStreak, cpStreak);

    return {
      learnData,
      cpData,
      learnDone,
      learnTotal,
      learnPct: learnTotal > 0 ? Math.round((learnDone / learnTotal) * 100) : 0,
      learnModulesDone,
      learnModulesTotal,
      learnStreak,
      quizzesCompleted,
      quizzesTotal,
      quizPct: quizzesTotal > 0 ? Math.round((quizzesCompleted / quizzesTotal) * 100) : 0,
      cpDone,
      cpTotal,
      cpPct: cpTotal > 0 ? Math.round((cpDone / cpTotal) * 100) : 0,
      cpStreak,
      totalDone,
      totalTasks,
      combinedPct,
      bestStreak
    };
  }

  /**
   * Render Home Screen: Name prompt (first launch), Greeting, Hero Rocket Card,
   * 2x2 Daily Progress Rings, and the two independent Track Cards.
   */
  function renderHome() {
    const main = document.getElementById('app-main');
    const profile = CodePathStorage.getProfile();
    const userName = profile && profile.name ? profile.name : '';
    const stats = computeIndependentSummaries();

    // First-launch onboarding prompt if user hasn't set a name yet
    const namePromptHtml = !userName
      ? `
        <div class="card page-enter" style="margin-bottom:1rem;border-color:var(--accent-border);">
          <h2 style="margin:0 0 0.25rem;font-size:1.05rem;">Welcome to CodePath! 👋</h2>
          <p style="margin:0 0 0.75rem;font-size:0.84rem;color:var(--text-secondary);">What should we call you?</p>
          <form id="home-name-form" style="display:flex;gap:0.5rem;">
            <input type="text" id="home-name-input" class="field-input" placeholder="Your first name" maxlength="24" required />
            <button type="submit" class="btn btn-primary btn-sm" style="flex-shrink:0;">Save</button>
          </form>
        </div>
      `
      : '';

    const displayGreetingName = userName || 'Coder';

    // Learn Track Card
    let learnCardHtml = '';
    if (stats.learnData) {
      const currentDay = Math.min(
        getElapsedDayNumber(stats.learnData.startDate),
        stats.learnData.config.deadline
      );
      learnCardHtml = `
        <div class="progress-wrap">
          <div class="progress-header">
            <span>${escapeHtml(stats.learnData.config.technologyName)} • Day ${currentDay}/${stats.learnData.config.deadline}</span>
            <span>${stats.learnPct}%</span>
          </div>
          <div class="progress-bar">
            <div class="progress-fill" style="width:${stats.learnPct}%"></div>
          </div>
        </div>
        <div class="btn-row">
          <button type="button" class="btn btn-primary" style="flex:1;" id="home-open-learn">Continue Plan →</button>
          <button type="button" class="btn btn-danger-outline btn-sm" id="home-reset-learn">Reset</button>
        </div>
      `;
    } else {
      learnCardHtml = `
        <p style="margin:0;font-size:0.86rem;color:var(--text-secondary);">Master a language step by step with detailed lessons, code examples, exercises, and quizzes.</p>
        <button type="button" class="btn btn-primary btn-full" id="home-open-learn">Start Learn Track →</button>
      `;
    }

    // CP Track Card
    let cpCardHtml = '';
    if (stats.cpData) {
      const currentDay = Math.min(
        getElapsedDayNumber(stats.cpData.startDate),
        stats.cpData.config.deadline
      );
      cpCardHtml = `
        <div class="progress-wrap">
          <div class="progress-header">
            <span>${escapeHtml(stats.cpData.config.platform)} • Day ${currentDay}/${stats.cpData.config.deadline}</span>
            <span>${stats.cpPct}%</span>
          </div>
          <div class="progress-bar">
            <div class="progress-fill orange" style="width:${stats.cpPct}%"></div>
          </div>
        </div>
        <div class="btn-row">
          <button type="button" class="btn btn-cp" style="flex:1;" id="home-open-cp">Continue Practice →</button>
          <button type="button" class="btn btn-danger-outline btn-sm" id="home-reset-cp">Reset</button>
        </div>
      `;
    } else {
      cpCardHtml = `
        <p style="margin:0;font-size:0.86rem;color:var(--text-secondary);">Solve curated LeetCode &amp; Codeforces problems by DSA topic with a 90-minute mock contest.</p>
        <button type="button" class="btn btn-cp btn-full" id="home-open-cp">Start CP Track →</button>
      `;
    }

    const streakPct = Math.min(100, stats.bestStreak * 15);

    main.innerHTML = `
      <div class="page-enter">
        ${namePromptHtml}

        <!-- Greeting -->
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>Hey, ${escapeHtml(displayGreetingName)}</h1>
            <p>Ready to make today count?</p>
          </div>
          <button type="button" class="avatar-circle pressable" id="home-avatar-btn" title="Profile & Settings">
            ${escapeHtml(getInitials(displayGreetingName))}
          </button>
        </div>

        <!-- Hero Card with SVG Rocket -->
        <section class="hero-card">
          <div class="hero-top">
            <div>
              <div class="hero-eyebrow">Overall Momentum</div>
              <div class="hero-title">${stats.totalDone} out of ${stats.totalTasks} tasks completed</div>
            </div>
            <div class="hero-rocket" aria-hidden="true">
              <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                <path d="M4.5 16.5c-1.5 1.26-2 5-2 5s3.74-.5 5-2c.71-.84.7-2.13-.09-2.91a2.18 2.18 0 0 0-2.91-.09z"></path>
                <path d="m12 15-3-3a22 22 0 0 1 2-3.95A12.88 12.88 0 0 1 22 2c0 2.72-.78 7.5-6 11a22.35 22.35 0 0 1-4 2z"></path>
                <path d="M9 12H4s.55-3.03 2-4c1.62-1.08 5 0 5 0"></path>
                <path d="M12 15v5s3.03-.55 4-2c1.08-1.62 0-5 0-5"></path>
              </svg>
            </div>
          </div>
          <div class="hero-progress-bar">
            <div class="hero-progress-fill" style="width:${stats.combinedPct}%"></div>
          </div>
        </section>

        <!-- 2x2 Daily Progress Grid -->
        <h2 class="section-heading">
          <span>Daily Progress</span>
          <span style="font-size:0.78rem;color:var(--text-muted);font-weight:600;">${stats.combinedPct}% overall</span>
        </h2>

        <section class="ring-grid">
          <div class="ring-card pressable">
            <div class="ring-card-top">
              <span class="ring-title">Learn</span>
              ${renderRingSvg(stats.learnPct, '#4F2DFF')}
            </div>
            <div class="pill-pair">
              <span class="mini-pill done">${stats.learnDone} Done</span>
              <span class="mini-pill">${Math.max(0, stats.learnTotal - stats.learnDone)} Left</span>
            </div>
          </div>

          <div class="ring-card pressable">
            <div class="ring-card-top">
              <span class="ring-title">CP</span>
              ${renderRingSvg(stats.cpPct, '#EA580C')}
            </div>
            <div class="pill-pair">
              <span class="mini-pill done">${stats.cpDone} Done</span>
              <span class="mini-pill">${Math.max(0, stats.cpTotal - stats.cpDone)} Left</span>
            </div>
          </div>

          <div class="ring-card pressable">
            <div class="ring-card-top">
              <span class="ring-title">Quizzes</span>
              ${renderRingSvg(stats.quizPct, '#16A34A')}
            </div>
            <div class="pill-pair">
              <span class="mini-pill done">${stats.quizzesCompleted} Done</span>
              <span class="mini-pill">${Math.max(0, stats.quizzesTotal - stats.quizzesCompleted)} Left</span>
            </div>
          </div>

          <div class="ring-card pressable">
            <div class="ring-card-top">
              <span class="ring-title">Streak</span>
              ${renderRingSvg(streakPct, '#EC4899', `${stats.bestStreak}d`)}
            </div>
            <div class="pill-pair">
              <span class="mini-pill done">🔥 ${stats.bestStreak}d Best</span>
              <span class="mini-pill">7d Goal</span>
            </div>
          </div>
        </section>

        <!-- Two Independent Track Cards -->
        <h2 class="section-heading">Your Tracks</h2>
        <section class="track-stack">
          <article class="track-home-card pressable">
            <div>
              <span class="track-kicker kicker-learn">Track 1 • Structured</span>
              <h3 style="margin:0.45rem 0 0;font-size:1.15rem;">Learn a Technology</h3>
            </div>
            ${learnCardHtml}
          </article>

          <article class="track-home-card pressable">
            <div>
              <span class="track-kicker kicker-cp">Track 2 • Algorithms</span>
              <h3 style="margin:0.45rem 0 0;font-size:1.15rem;">Competitive Programming</h3>
            </div>
            ${cpCardHtml}
          </article>
        </section>
      </div>
    `;

    // Wire Home Listeners
    document.getElementById('home-name-form')?.addEventListener('submit', (e) => {
      e.preventDefault();
      const input = document.getElementById('home-name-input');
      const name = input ? input.value.trim() : '';
      if (!name) return;
      CodePathStorage.saveProfile({ name });
      showToast(`Welcome, ${name}!`);
      renderHome();
    });

    document.getElementById('home-avatar-btn')?.addEventListener('click', () => navigate('settings'));
    document.getElementById('home-open-learn')?.addEventListener('click', () => navigate('learn'));
    document.getElementById('home-open-cp')?.addEventListener('click', () => navigate('cp'));

    document.getElementById('home-reset-learn')?.addEventListener('click', () => {
      if (window.confirm('Reset your Learn Track plan and progress? CP Track will not be affected.')) {
        CodePathStorage.clearLearnState();
        showToast('Learn Track reset');
        renderHome();
      }
    });

    document.getElementById('home-reset-cp')?.addEventListener('click', () => {
      if (window.confirm('Reset your CP Track plan and progress? Learn Track will not be affected.')) {
        CodePathStorage.clearCPState();
        showToast('CP Track reset');
        renderHome();
      }
    });
  }

  /**
   * Render Progress Tab (shows independent metrics for Learn and CP side by side).
   */
  function renderProgress() {
    const main = document.getElementById('app-main');
    const s = computeIndependentSummaries();

    const learnSection = s.learnData
      ? `
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:0.75rem;">
            <div>
              <span class="badge badge-accent">Learn Track</span>
              <h3 style="margin:0.35rem 0 0;">${escapeHtml(s.learnData.config.technologyName)} (${escapeHtml(s.learnData.config.level)})</h3>
            </div>
            ${renderRingSvg(s.learnPct, '#4F2DFF')}
          </div>
          <div class="pill-pair" style="margin-bottom:0.8rem;">
            <span class="mini-pill done">${s.learnModulesDone}/${s.learnModulesTotal} Modules</span>
            <span class="mini-pill">${s.quizzesCompleted} Quizzes Taken</span>
            <span class="mini-pill">🔥 ${s.learnStreak}d Streak</span>
          </div>
          <button type="button" class="btn btn-primary btn-sm btn-full" id="prog-open-learn">Open Learn Tasks →</button>
        </div>
      `
      : `
        <div class="card">
          <span class="badge badge-accent">Learn Track</span>
          <p style="font-size:0.86rem;color:var(--text-secondary);">No Learn plan active yet.</p>
          <button type="button" class="btn btn-secondary btn-sm" id="prog-open-learn">Start Learn Track</button>
        </div>
      `;

    let cpTopicsHtml = '';
    if (s.cpData && Array.isArray(s.cpData.topics)) {
      const solvedSet = new Set(s.cpData.solvedProblemIds || []);
      cpTopicsHtml = s.cpData.topics
        .map((t) => {
          const done = t.problems.filter((p) => solvedSet.has(p.id)).length;
          const total = t.problems.length;
          const pct = total > 0 ? Math.round((done / total) * 100) : 0;
          return `
            <div style="margin-top:0.65rem;">
              <div class="progress-header">
                <span>${escapeHtml(t.title)}</span>
                <span>${done}/${total}</span>
              </div>
              <div class="progress-bar" style="height:6px;">
                <div class="progress-fill orange" style="width:${pct}%"></div>
              </div>
            </div>
          `;
        })
        .join('');
    }

    const cpSection = s.cpData
      ? `
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:0.75rem;">
            <div>
              <span class="badge badge-orange">CP Track</span>
              <h3 style="margin:0.35rem 0 0;">${escapeHtml(s.cpData.config.platform)} • ${escapeHtml(s.cpData.config.language)}</h3>
            </div>
            ${renderRingSvg(s.cpPct, '#EA580C')}
          </div>
          <div class="pill-pair" style="margin-bottom:0.6rem;">
            <span class="mini-pill done">${s.cpDone}/${s.cpTotal} Solved</span>
            <span class="mini-pill">🔥 ${s.cpStreak}d Streak</span>
            <span class="mini-pill">${s.cpData.mockContest?.completed ? 'Contest Done' : 'Contest Pending'}</span>
          </div>
          ${cpTopicsHtml}
          <button type="button" class="btn btn-cp btn-sm btn-full" style="margin-top:0.9rem;" id="prog-open-cp">Open CP Practice →</button>
        </div>
      `
      : `
        <div class="card">
          <span class="badge badge-orange">CP Track</span>
          <p style="font-size:0.86rem;color:var(--text-secondary);">No CP plan active yet.</p>
          <button type="button" class="btn btn-secondary btn-sm" id="prog-open-cp">Start CP Track</button>
        </div>
      `;

    main.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>Progress</h1>
            <p>Independent stats for both tracks</p>
          </div>
        </div>
        ${learnSection}
        ${cpSection}
      </div>
    `;

    document.getElementById('prog-open-learn')?.addEventListener('click', () => navigate('learn'));
    document.getElementById('prog-open-cp')?.addEventListener('click', () => navigate('cp'));
  }

  /**
   * Render Settings Tab: Name, 12-Theme Live Picker, UI/Code Font Pickers, Size Slider & Resets.
   */
  function renderSettings() {
    const main = document.getElementById('app-main');
    const profile = CodePathStorage.getProfile() || {};
    const prefs = CodePathStorage.getAppearance();
    const activeThemeMeta = THEMES.find((t) => t.id === prefs.theme) || THEMES[0];
    const sizeIdx = Math.max(0, FONT_SIZES.findIndex((s) => s.id === prefs.fontSize));
    const sizeMeta = FONT_SIZES[sizeIdx] || FONT_SIZES[1];

    main.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>Settings</h1>
            <p>Personalize CodePath &amp; manage tracks</p>
          </div>
        </div>

        <div class="card">
          <h3 style="margin:0 0 0.65rem;font-size:1rem;">Profile</h3>
          <form id="settings-profile-form" style="display:flex;gap:0.5rem;">
            <input type="text" id="settings-name-input" class="field-input" value="${escapeHtml(profile.name || '')}" placeholder="Your name" maxlength="24" required />
            <button type="submit" class="btn btn-primary btn-sm">Save</button>
          </form>
        </div>

        <div class="card">
          <div class="switch-row">
            <div>
              <h3 style="margin:0;font-size:1rem;">Appearance</h3>
              <p style="margin:0.15rem 0 0;font-size:0.8rem;color:var(--text-muted);" id="settings-theme-desc">
                ${escapeHtml(activeThemeMeta.name)} (${activeThemeMeta.mode} mode)
              </p>
            </div>
            <button type="button" class="btn btn-primary btn-sm" id="settings-theme-btn">
              ${activeThemeMeta.mode === 'dark' ? 'Switch to Light' : 'Switch to Dark'}
            </button>
          </div>

          <div class="theme-swatch-grid">
            ${THEMES.map((t) => `
              <button type="button" class="theme-swatch-btn ${prefs.theme === t.id ? 'selected' : ''}" data-pick-theme="${t.id}">
                <div class="swatch-preview" style="background:${t.swatches[0]};">
                  <span class="swatch-dot" style="background:${t.swatches[1]};"></span>
                  <span class="swatch-dot" style="background:${t.swatches[2]};"></span>
                </div>
                <span class="swatch-name">${escapeHtml(t.name)}</span>
              </button>
            `).join('')}
          </div>

          <div style="margin-top:1.1rem;">
            <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">UI Font</div>
            <div class="pill-select">
              ${UI_FONTS.map((f) => `
                <button type="button" class="pill-option ${prefs.uiFont === f ? 'selected' : ''}" data-ui-font="${f}" style="font-family:'${f}',sans-serif;">${f}</button>
              `).join('')}
            </div>
          </div>

          <div style="margin-top:1rem;">
            <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Code Monospace Font</div>
            <div class="pill-select">
              ${CODE_FONTS.map((cf) => `
                <button type="button" class="pill-option ${prefs.codeFont === cf ? 'selected' : ''}" data-code-font="${cf}" style="font-family:'${cf}',monospace;">${cf}</button>
              `).join('')}
            </div>
          </div>

          <div style="margin-top:1rem;">
            <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:0.35rem;">
              <span style="font-size:0.82rem;font-weight:700;">Font Size</span>
              <span class="badge badge-neutral" id="settings-font-size-label">${sizeMeta.label} (${sizeMeta.px})</span>
            </div>
            <input type="range" min="0" max="${FONT_SIZES.length - 1}" step="1" value="${sizeIdx}" id="settings-font-slider" class="font-slider" aria-label="Font size" />
          </div>

          <div class="appearance-preview-box">
            <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.2rem;">Live Typography Preview</div>
            <div style="font-size:0.88rem;color:var(--text-secondary);">Clear headings and crisp prose scale smoothly across every lesson.</div>
            <div class="appearance-preview-code">def binary_search(arr, target): return mid</div>
          </div>
        </div>

        <div class="card">
          <h3 style="margin:0 0 0.35rem;font-size:1rem;">Data Management</h3>
          <p style="margin:0 0 0.85rem;font-size:0.82rem;color:var(--text-muted);">
            Learn and CP tracks are stored separately in your browser. Resetting one never affects the other.
          </p>
          <div style="display:flex;flex-direction:column;gap:0.55rem;">
            <button type="button" class="btn btn-danger-outline btn-full" id="settings-reset-learn">Reset Learn Track ("codepath_learn")</button>
            <button type="button" class="btn btn-danger-outline btn-full" id="settings-reset-cp">Reset CP Track ("codepath_cp")</button>
          </div>
        </div>
      </div>
    `;

    document.getElementById('settings-profile-form')?.addEventListener('submit', (e) => {
      e.preventDefault();
      const val = document.getElementById('settings-name-input')?.value.trim();
      if (!val) return;
      CodePathStorage.saveProfile({ name: val });
      showToast('Name updated');
    });

    document.getElementById('settings-theme-btn')?.addEventListener('click', () => {
      const isDark = (document.documentElement.getAttribute('data-theme-mode') || 'light') === 'dark';
      applyTheme(isDark ? 'light' : 'dark');
      renderSettings();
    });

    main.querySelectorAll('[data-pick-theme]').forEach((btn) => {
      btn.addEventListener('click', () => {
        applyAppearance({ theme: btn.dataset.pickTheme });
        renderSettings();
      });
    });

    main.querySelectorAll('[data-ui-font]').forEach((btn) => {
      btn.addEventListener('click', () => {
        applyAppearance({ uiFont: btn.dataset.uiFont });
        renderSettings();
      });
    });

    main.querySelectorAll('[data-code-font]').forEach((btn) => {
      btn.addEventListener('click', () => {
        applyAppearance({ codeFont: btn.dataset.codeFont });
        renderSettings();
      });
    });

    document.getElementById('settings-font-slider')?.addEventListener('input', (e) => {
      const idx = Number(e.target.value);
      const chosen = FONT_SIZES[idx] || FONT_SIZES[1];
      applyAppearance({ fontSize: chosen.id });
      const lbl = document.getElementById('settings-font-size-label');
      if (lbl) lbl.textContent = `${chosen.label} (${chosen.px})`;
    });

    document.getElementById('settings-reset-learn')?.addEventListener('click', () => {
      if (window.confirm('Clear all Learn Track data? CP Track will remain untouched.')) {
        CodePathStorage.clearLearnState();
        showToast('Learn Track cleared');
      }
    });

    document.getElementById('settings-reset-cp')?.addEventListener('click', () => {
      if (window.confirm('Clear all CP Track data? Learn Track will remain untouched.')) {
        CodePathStorage.clearCPState();
        CodePathStorage.clearDSAState();
        showToast('CP Track cleared');
      }
    });
  }

  function render() {
    const main = document.getElementById('app-main');
    if (state.route === 'home') {
      renderHome();
    } else if (state.route === 'learn') {
      LearnTrack.render(main);
    } else if (state.route === 'cp') {
      CPTrack.render(main);
    } else if (state.route === 'progress') {
      renderProgress();
    } else if (state.route === 'settings') {
      renderSettings();
    }
  }

  function init() {
    applyAppearance(CodePathStorage.getAppearance());

    document.getElementById('quick-theme-toggle')?.addEventListener('click', () => {
      const isDark = (document.documentElement.getAttribute('data-theme-mode') || 'light') === 'dark';
      applyTheme(isDark ? 'light' : 'dark');
      if (state.route === 'settings' || state.route === 'home' || state.route === 'progress') {
        render();
      }
    });

    document.getElementById('nav-home-brand')?.addEventListener('click', () => navigate('home'));

    document.querySelectorAll('.bnav-item').forEach((btn) => {
      btn.addEventListener('click', () => navigate(btn.dataset.route));
    });

    render();
  }

  document.addEventListener('DOMContentLoaded', init);

  return {
    escapeHtml,
    getTodayISO,
    getElapsedDayNumber,
    computeStreak,
    showToast,
    launchConfetti,
    setReadingProgressVisible,
    loadDataIndex,
    getActiveRoute: () => state.route,
    navigate,
    render
  };
})();
