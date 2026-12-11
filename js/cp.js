/**
 * CodePath — Competitive Programming (CP) Track Module
 * ----------------------------------------------------
 * Strictly independent from Learn Track ("codepath_cp" only).
 * Features:
 * - 3-step Setup Wizard with progress dots
 * - Horizontal Date Strip & Vertical Timeline with BREAK dividers
 * - Topics & Progress view with concept notes
 * - Last-week 90-minute Mock Contest (3 problems + live countdown timer)
 */

const CPTrack = (() => {
  const ui = {
    cpSection: 'practice', // 'practice' | 'dsa'
    activeTab: 'daily', // 'daily' | 'topics' | 'contest'
    wizardStep: 1, // 1 | 2 | 3
    selectedDay: null,
    setupDraft: {
      platform: 'Both',
      level: 'Beginner',
      deadline: 30,
      dailyGoal: 2,
      language: 'Python'
    },
    cachedTopicsJson: null,
    cachedDsaJson: null,
    dsaLoading: false,
    dsaLoadError: '',
    dsaTopicId: null,
    dsaQuery: '',
    dsaDiffFilter: 'All',
    dsaCatFilter: 'All',
    dsaCodeLang: 'python',
    dsaQuizAnswers: {},
    timerIntervalId: null
  };

  async function loadDsaData() {
    if (ui.cachedDsaJson) return ui.cachedDsaJson;
    const indexData = await CodePathApp.loadDataIndex();
    const path = (indexData.cp && indexData.cp.dsaFile) || 'data/cp/dsa.json';
    const res = await fetch(path);
    if (!res.ok) throw new Error(`Failed to load ${path} (${res.status})`);
    const json = await res.json();
    ui.cachedDsaJson = json;
    return json;
  }

  function makeDsaProblemId(topicId, problem) {
    const slug = (problem.title || 'prob')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '');
    return `${topicId}__${slug}`;
  }

  function renderSectionSwitcherHtml() {
    return `
      <div class="seg-tabs" style="margin-bottom:0.85rem;">
        <button type="button" class="seg-btn ${ui.cpSection === 'practice' ? 'active' : ''}" data-cp-section="practice">Practice Plan</button>
        <button type="button" class="seg-btn ${ui.cpSection === 'dsa' ? 'active' : ''}" data-cp-section="dsa">Learn Algorithms &amp; DSA</button>
      </div>
    `;
  }

  function bindSectionSwitcher(container) {
    container.querySelectorAll('[data-cp-section]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const nextSec = btn.dataset.cpSection;
        if (nextSec && nextSec !== ui.cpSection) {
          ui.cpSection = nextSec;
          ui.dsaTopicId = null;
          render(container);
        }
      });
    });
  }

  async function loadTopicsData() {
    if (ui.cachedTopicsJson) return ui.cachedTopicsJson;
    const indexData = await CodePathApp.loadDataIndex();
    const path = (indexData.cp && indexData.cp.topicsFile) || 'data/cp/topics.json';
    const res = await fetch(path);
    if (!res.ok) throw new Error(`Failed to load ${path} (${res.status})`);
    const json = await res.json();
    ui.cachedTopicsJson = json;
    return json;
  }

  function matchesFilter(problem, platform, level) {
    const pPlatform = (problem.platform || '').toLowerCase();
    const wantPlatform = platform.toLowerCase();
    const platformOk = wantPlatform === 'both' || pPlatform === wantPlatform;
    const pLevel = (problem.level || '').toLowerCase();
    return platformOk && pLevel === level.toLowerCase();
  }

  function makeProblemId(topicId, problem) {
    const slug = (problem.title || 'prob')
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-|-$/g, '');
    return `${topicId}__${problem.platform || 'cp'}__${slug}`;
  }

  async function generatePlan(draft) {
    let topicsData;
    try {
      topicsData = await loadTopicsData();
    } catch (err) {
      CodePathApp.showToast(`Error loading CP topics: ${err.message}`);
      return;
    }

    const allTopics = topicsData.topics || [];
    const filteredTopics = [];
    const problemPool = [];

    allTopics.forEach((topic) => {
      const matched = (topic.problems || [])
        .filter((p) => matchesFilter(p, draft.platform, draft.level))
        .map((p) => ({
          id: makeProblemId(topic.id, p),
          topicId: topic.id,
          topicTitle: topic.title,
          title: p.title,
          platform: p.platform,
          link: p.link,
          difficulty: p.difficulty,
          tag: p.tag || topic.title,
          level: p.level
        }));

      if (matched.length > 0) {
        filteredTopics.push({
          id: topic.id,
          title: topic.title,
          note: topic.note,
          problems: matched
        });
        matched.forEach((mp) => problemPool.push(mp));
      }
    });

    if (problemPool.length === 0) {
      CodePathApp.showToast(`No ${draft.level} problems found for ${draft.platform} yet. Try Beginner!`);
      return;
    }

    const deadline = draft.deadline;
    const dailyGoal = draft.dailyGoal;
    const lastWeekStart = Math.max(2, deadline - 6);
    const regularEndDay = lastWeekStart - 1;

    const sessions = [];
    for (let i = 0; i < problemPool.length; i += dailyGoal) {
      sessions.push(problemPool.slice(i, i + dailyGoal));
    }

    const scheduleMap = new Map();
    const numSessions = sessions.length;
    for (let s = 0; s < numSessions; s++) {
      const dayNum =
        numSessions <= regularEndDay
          ? 1 + Math.floor((s * regularEndDay) / numSessions)
          : 1 + (s % regularEndDay);

      if (!scheduleMap.has(dayNum)) {
        scheduleMap.set(dayNum, { day: dayNum, problemIds: [], isMockContestDay: false });
      }
      sessions[s].forEach((prob) => scheduleMap.get(dayNum).problemIds.push(prob.id));
    }

    const contestProblems = [];
    const usedTopics = new Set();
    for (const prob of [...problemPool].reverse()) {
      if (contestProblems.length >= 3) break;
      if (!usedTopics.has(prob.topicId)) {
        contestProblems.push(prob);
        usedTopics.add(prob.topicId);
      }
    }
    for (const prob of problemPool) {
      if (contestProblems.length >= 3) break;
      if (!contestProblems.some((cp) => cp.id === prob.id)) contestProblems.push(prob);
    }

    const contestDay = Math.min(deadline, lastWeekStart + 2);
    if (!scheduleMap.has(contestDay)) {
      scheduleMap.set(contestDay, { day: contestDay, problemIds: [], isMockContestDay: true });
    } else {
      scheduleMap.get(contestDay).isMockContestDay = true;
    }

    const schedule = Array.from(scheduleMap.values()).sort((a, b) => a.day - b.day);

    const cpState = {
      version: 2,
      startDate: CodePathApp.getTodayISO(),
      config: {
        platform: draft.platform,
        level: draft.level,
        deadline: draft.deadline,
        dailyGoal: draft.dailyGoal,
        language: draft.language
      },
      topics: filteredTopics,
      totalProblems: problemPool.length,
      schedule,
      solvedProblemIds: [],
      activityDates: [],
      mockContest: {
        scheduledDay: contestDay,
        lastWeekStart,
        problems: contestProblems,
        durationSeconds: 90 * 60,
        remainingSeconds: 90 * 60,
        running: false,
        lastTickAt: null,
        completed: false
      }
    };

    CodePathStorage.saveCPState(cpState);
    ui.activeTab = 'daily';
    ui.selectedDay = schedule[0] ? schedule[0].day : 1;
    CodePathApp.showToast(`CP ${draft.deadline}-day plan created!`);
    CodePathApp.render();
  }

  function toggleProblemSolved(problemId, dayNumberForCelebration = null) {
    const plan = CodePathStorage.getCPState();
    if (!plan) return;

    const solvedSet = new Set(plan.solvedProblemIds || []);
    let nowSolved = false;
    if (solvedSet.has(problemId)) {
      solvedSet.delete(problemId);
    } else {
      solvedSet.add(problemId);
      nowSolved = true;
    }
    plan.solvedProblemIds = Array.from(solvedSet);

    if (nowSolved) {
      const today = CodePathApp.getTodayISO();
      if (!plan.activityDates.includes(today)) plan.activityDates.push(today);

      if (dayNumberForCelebration !== null) {
        const dayObj = plan.schedule.find((d) => d.day === dayNumberForCelebration);
        if (dayObj && dayObj.problemIds.length > 0 && dayObj.problemIds.every((id) => solvedSet.has(id))) {
          CodePathApp.launchConfetti();
          CodePathApp.showToast(`Day ${dayNumberForCelebration} problems completed!`);
        }
      }
    }

    CodePathStorage.saveCPState(plan);
    CodePathApp.render();
  }

  function formatTimer(totalSeconds) {
    const sec = Math.max(0, Math.floor(totalSeconds));
    const h = Math.floor(sec / 3600);
    const m = Math.floor((sec % 3600) / 60);
    const s = sec % 60;
    const pad = (n) => String(n).padStart(2, '0');
    return h > 0 ? `${pad(h)}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`;
  }

  function stopTimerInterval() {
    if (ui.timerIntervalId) {
      clearInterval(ui.timerIntervalId);
      ui.timerIntervalId = null;
    }
  }

  function syncContestTimer(plan) {
    if (!plan || !plan.mockContest) return;
    const mc = plan.mockContest;
    if (mc.running && mc.lastTickAt) {
      const elapsed = Math.floor((Date.now() - mc.lastTickAt) / 1000);
      if (elapsed > 0) {
        mc.remainingSeconds = Math.max(0, mc.remainingSeconds - elapsed);
        mc.lastTickAt = Date.now();
        if (mc.remainingSeconds === 0) {
          mc.running = false;
          mc.lastTickAt = null;
        }
        CodePathStorage.saveCPState(plan);
      }
    }
  }

  function ensureTimerInterval() {
    stopTimerInterval();
    const plan = CodePathStorage.getCPState();
    if (!plan || !plan.mockContest || !plan.mockContest.running) return;

    ui.timerIntervalId = setInterval(() => {
      const latest = CodePathStorage.getCPState();
      if (!latest || !latest.mockContest || !latest.mockContest.running) {
        stopTimerInterval();
        return;
      }
      syncContestTimer(latest);
      const readout = document.getElementById('cp-contest-timer-readout');
      if (readout) readout.textContent = formatTimer(latest.mockContest.remainingSeconds);
      if (!latest.mockContest.running) {
        stopTimerInterval();
        CodePathApp.showToast('Time is up for the 90-minute Mock Contest!');
        CodePathApp.render();
      }
    }, 1000);
  }

  function buildProblemMap(plan) {
    const map = new Map();
    (plan.topics || []).forEach((t) => {
      (t.problems || []).forEach((p) => map.set(p.id, p));
    });
    return map;
  }

  /**
   * Render step-by-step Setup Wizard with progress dots.
   */
  function renderSetupWizard(container) {
    stopTimerInterval();
    const platforms = ['LeetCode', 'Codeforces', 'Both'];
    const languages = ['Python', 'Java', 'C++', 'JavaScript'];
    const levels = [
      { name: 'Beginner', sub: 'LC Easy / CF 800' },
      { name: 'Intermediate', sub: 'LC Medium / CF 1000-1400' },
      { name: 'Advanced', sub: 'LC Med-Hard / CF 1400-1800' }
    ];
    const deadlines = [30, 60, 90];
    const goals = [2, 3, 5];

    const dotsHtml = [1, 2, 3]
      .map((step) => `<span class="w-dot ${ui.wizardStep === step ? 'active' : ''}"></span>`)
      .join('');

    let stepContent = '';
    if (ui.wizardStep === 1) {
      stepContent = `
        <h2 style="margin:0 0 0.25rem;font-size:1.1rem;">1. Platform &amp; Language</h2>
        <p style="margin:0 0 0.9rem;font-size:0.82rem;color:var(--text-muted);">Choose where you solve and your preferred language.</p>
        <div style="margin-bottom:1rem;">
          <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Platform</div>
          <div class="pill-select">
            ${platforms
              .map(
                (p) =>
                  `<button type="button" class="pill-option ${ui.setupDraft.platform === p ? 'selected' : ''}" data-cp-platform="${p}">${p}</button>`
              )
              .join('')}
          </div>
        </div>
        <div>
          <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Language</div>
          <div class="pill-select">
            ${languages
              .map(
                (lang) =>
                  `<button type="button" class="pill-option ${ui.setupDraft.language === lang ? 'selected' : ''}" data-cp-lang="${lang}">${lang}</button>`
              )
              .join('')}
          </div>
        </div>
      `;
    } else if (ui.wizardStep === 2) {
      const nonBeginnerNotice =
        ui.setupDraft.level !== 'Beginner'
          ? `<div class="banner banner-warning" style="margin-top:0.85rem;"><span>Sample problems are currently populated for <strong>Beginner</strong> level. Choose Beginner for the full 11-topic problem set.</span></div>`
          : '';
      stepContent = `
        <h2 style="margin:0 0 0.25rem;font-size:1.1rem;">2. Difficulty Tier</h2>
        <p style="margin:0 0 0.9rem;font-size:0.82rem;color:var(--text-muted);">Select the rating tier matching your experience.</p>
        <div style="display:flex;flex-direction:column;gap:0.55rem;">
          ${levels
            .map(
              (l) => `
            <button type="button" class="option-card ${ui.setupDraft.level === l.name ? 'selected' : ''}" data-cp-level="${l.name}">
              <span class="option-title">${l.name}</span>
              <span class="option-sub">${l.sub}</span>
            </button>
          `
            )
            .join('')}
        </div>
        ${nonBeginnerNotice}
      `;
    } else {
      stepContent = `
        <h2 style="margin:0 0 0.25rem;font-size:1.1rem;">3. Deadline &amp; Daily Goal</h2>
        <p style="margin:0 0 0.9rem;font-size:0.82rem;color:var(--text-muted);">Includes a 90-minute Mock Contest in your final week.</p>
        <div style="margin-bottom:1rem;">
          <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Deadline</div>
          <div class="pill-select">
            ${deadlines
              .map(
                (d) =>
                  `<button type="button" class="pill-option ${ui.setupDraft.deadline === d ? 'selected' : ''}" data-cp-deadline="${d}">${d} days</button>`
              )
              .join('')}
          </div>
        </div>
        <div>
          <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Daily Goal</div>
          <div class="pill-select">
            ${goals
              .map(
                (g) =>
                  `<button type="button" class="pill-option ${ui.setupDraft.dailyGoal === g ? 'selected' : ''}" data-cp-goal="${g}">${g} problems/day</button>`
              )
              .join('')}
          </div>
        </div>
      `;
    }

    container.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>CP &amp; DSA</h1>
            <p>Practice Plans • Algorithms Library</p>
          </div>
        </div>

        ${renderSectionSwitcherHtml()}

        <div class="wizard-dots">${dotsHtml}</div>

        <div class="card">
          <h2 style="margin:0 0 0.35rem;font-size:1.05rem;">CP Practice Setup (Step ${ui.wizardStep} of 3)</h2>
          <form id="cp-setup-form">
            ${stepContent}
            <div class="btn-row" style="margin-top:1.2rem;justify-content:space-between;">
              ${
                ui.wizardStep > 1
                  ? '<button type="button" class="btn btn-secondary" id="cp-wiz-back">← Back</button>'
                  : '<span></span>'
              }
              ${
                ui.wizardStep < 3
                  ? '<button type="button" class="btn btn-cp" id="cp-wiz-next">Next →</button>'
                  : '<button type="submit" class="btn btn-cp">Generate CP Plan →</button>'
              }
            </div>
          </form>
        </div>
      </div>
    `;

    container.querySelectorAll('[data-cp-platform]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.platform = btn.dataset.cpPlatform;
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-cp-lang]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.language = btn.dataset.cpLang;
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-cp-level]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.level = btn.dataset.cpLevel;
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-cp-deadline]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.deadline = Number(btn.dataset.cpDeadline);
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-cp-goal]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.dailyGoal = Number(btn.dataset.cpGoal);
        renderSetupWizard(container);
      });
    });

    document.getElementById('cp-wiz-back')?.addEventListener('click', () => {
      ui.wizardStep = Math.max(1, ui.wizardStep - 1);
      renderSetupWizard(container);
    });

    document.getElementById('cp-wiz-next')?.addEventListener('click', () => {
      ui.wizardStep = Math.min(3, ui.wizardStep + 1);
      renderSetupWizard(container);
    });

    document.getElementById('cp-setup-form')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      await generatePlan(ui.setupDraft);
    });

    bindSectionSwitcher(container);
  }

  function renderProblemCompactCard(prob, isSolved, language, dayNum = null) {
    const platformLabel = prob.platform === 'leetcode' ? 'LeetCode' : 'Codeforces';
    const checkSvg = isSolved
      ? '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="20 6 9 17 4 12"></polyline></svg>'
      : '';

    return `
      <div style="display:flex;align-items:center;justify-content:space-between;gap:0.6rem;padding:0.7rem;border-radius:14px;background:var(--bg-subtle);border:1px solid var(--border);${isSolved ? 'opacity:0.68;' : ''}">
        <div style="display:flex;align-items:flex-start;gap:0.6rem;min-width:0;">
          <button type="button" class="check-btn cp-problem-cb ${isSolved ? 'checked' : ''}" data-problem-id="${CodePathApp.escapeHtml(prob.id)}" ${dayNum !== null ? `data-day="${dayNum}"` : ''} aria-label="Mark ${CodePathApp.escapeHtml(prob.title)} solved">${checkSvg}</button>
          <div style="min-width:0;">
            <div class="task-title" style="${isSolved ? 'text-decoration:line-through;' : ''}">${CodePathApp.escapeHtml(prob.title)}</div>
            <div style="display:flex;flex-wrap:wrap;gap:0.3rem;margin-top:0.25rem;">
              <span class="badge badge-orange">${platformLabel}</span>
              <span class="badge badge-neutral">${CodePathApp.escapeHtml(prob.difficulty)}</span>
              <span class="badge badge-neutral">${CodePathApp.escapeHtml(language)}</span>
            </div>
          </div>
        </div>
        <a class="btn btn-secondary btn-sm" href="${CodePathApp.escapeHtml(prob.link)}" target="_blank" rel="noopener noreferrer">Solve ↗</a>
      </div>
    `;
  }

  function renderMockContestHtml(plan, solvedSet) {
    const mc = plan.mockContest;
    if (!mc) return '<div class="card"><p>No mock contest configured.</p></div>';

    const problemsHtml = (mc.problems || [])
      .map((prob) => renderProblemCompactCard(prob, solvedSet.has(prob.id), plan.config.language))
      .join('');

    return `
      <div class="card">
        <div style="display:flex;justify-content:space-between;align-items:center;gap:0.5rem;margin-bottom:0.7rem;">
          <div>
            <h3 style="margin:0;font-size:1.02rem;">Mock Contest (Day ${mc.scheduledDay})</h3>
            <p style="margin:0.15rem 0 0;font-size:0.8rem;color:var(--text-muted);">3 problems • 90 minutes</p>
          </div>
          ${mc.completed ? '<span class="badge badge-green">Completed</span>' : '<span class="badge badge-orange">90m</span>'}
        </div>

        <div class="contest-timer-box">
          <div style="font-size:0.74rem;font-weight:700;text-transform:uppercase;color:var(--text-muted);">Time Remaining</div>
          <div class="timer-readout" id="cp-contest-timer-readout">${formatTimer(mc.remainingSeconds)}</div>
          <div class="btn-row" style="justify-content:center;">
            <button type="button" class="btn btn-cp btn-sm" id="cp-timer-toggle">${mc.running ? '⏸ Pause' : '▶ Start'}</button>
            <button type="button" class="btn btn-secondary btn-sm" id="cp-timer-reset">Reset</button>
            <button type="button" class="btn ${mc.completed ? 'btn-success' : 'btn-secondary'} btn-sm" id="cp-contest-complete">
              ${mc.completed ? '✓ Done' : 'Finish'}
            </button>
          </div>
        </div>

        <div style="display:flex;flex-direction:column;gap:0.55rem;">${problemsHtml}</div>
      </div>
    `;
  }

  function renderDashboard(container, plan) {
    syncContestTimer(plan);

    const currentDay = CodePathApp.getElapsedDayNumber(plan.startDate);
    const displayDay = Math.min(currentDay, plan.config.deadline);
    const solvedSet = new Set(plan.solvedProblemIds || []);
    const problemMap = buildProblemMap(plan);

    const solvedCount = solvedSet.size;
    const totalProblems = plan.totalProblems || problemMap.size;
    const pct = totalProblems > 0 ? Math.round((solvedCount / totalProblems) * 100) : 0;
    const streak = CodePathApp.computeStreak(plan.activityDates);

    if (ui.selectedDay === null || !plan.schedule.some((d) => d.day === ui.selectedDay)) {
      const upcoming = plan.schedule.find((d) => d.day >= displayDay) || plan.schedule[0];
      ui.selectedDay = upcoming ? upcoming.day : 1;
    }

    let bodyHtml = '';
    if (ui.activeTab === 'topics') {
      bodyHtml = (plan.topics || [])
        .map((topic) => {
          const tSolved = topic.problems.filter((p) => solvedSet.has(p.id)).length;
          const tTotal = topic.problems.length;
          const tPct = tTotal > 0 ? Math.round((tSolved / tTotal) * 100) : 0;
          return `
            <div class="card">
              <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:0.45rem;">
                <h3 style="margin:0;font-size:0.98rem;">${CodePathApp.escapeHtml(topic.title)}</h3>
                <span class="badge ${tSolved === tTotal ? 'badge-green' : 'badge-orange'}">${tSolved}/${tTotal}</span>
              </div>
              <div class="progress-bar" style="height:6px;margin-bottom:0.65rem;">
                <div class="progress-fill orange" style="width:${tPct}%"></div>
              </div>
              <div class="callout-box" style="margin:0 0 0.7rem;border-left-color:var(--cat-orange);">
                ${CodePathApp.escapeHtml(topic.note)}
              </div>
              <div style="display:flex;flex-direction:column;gap:0.5rem;">
                ${topic.problems.map((p) => renderProblemCompactCard(p, solvedSet.has(p.id), plan.config.language)).join('')}
              </div>
            </div>
          `;
        })
        .join('');
    } else if (ui.activeTab === 'contest') {
      bodyHtml = renderMockContestHtml(plan, solvedSet);
    } else {
      // Horizontal date strip + Vertical Timeline
      const dateStripHtml = `
        <div class="date-strip" id="cp-date-strip">
          ${plan.schedule
            .map((d) => {
              const allDone = d.problemIds.length > 0 && d.problemIds.every((id) => solvedSet.has(id));
              return `
                <button type="button" class="date-pill ${d.day === ui.selectedDay ? 'selected' : ''}" data-cp-day="${d.day}">
                  <span class="date-pill-sub">${d.isMockContestDay ? 'MOCK' : 'DAY'}</span>
                  <span class="date-pill-num">${d.day}</span>
                  ${allDone ? '<span class="date-pill-dot"></span>' : ''}
                </button>
              `;
            })
            .join('')}
        </div>
      `;

      const dayObj = plan.schedule.find((d) => d.day === ui.selectedDay);
      if (!dayObj) {
        bodyHtml = `${dateStripHtml}<div class="card"><p>No tasks scheduled on this day.</p></div>`;
      } else {
        const probs = dayObj.problemIds.map((id) => problemMap.get(id)).filter(Boolean);
        const timelineItems = probs
          .map((prob, idx) => {
            const isSolved = solvedSet.has(prob.id);
            const timeLabel = `${String(9 + idx).padStart(2, '0')}:00`;
            const checkSvg = isSolved
              ? '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="20 6 9 17 4 12"></polyline></svg>'
              : '';
            const breakHtml = idx === 1 ? '<div class="break-divider">BREAK</div>' : '';

            return `
              ${breakHtml}
              <div class="timeline-item">
                <div class="timeline-time">${timeLabel}</div>
                <div class="timeline-card type-cp ${isSolved ? 'done' : ''} pressable">
                  <div class="timeline-top">
                    <div style="min-width:0;">
                      <div class="timeline-dot-row">
                        <span class="type-dot dot-cp"></span>
                        <span>${prob.platform === 'leetcode' ? 'LeetCode' : 'Codeforces'} • ${CodePathApp.escapeHtml(prob.topicTitle)}</span>
                      </div>
                      <div class="task-title" style="margin-top:0.25rem;">${CodePathApp.escapeHtml(prob.title)}</div>
                    </div>
                    <button type="button" class="check-btn cp-problem-cb ${isSolved ? 'checked' : ''}" data-problem-id="${CodePathApp.escapeHtml(prob.id)}" data-day="${dayObj.day}">${checkSvg}</button>
                  </div>
                  <div style="display:flex;justify-content:space-between;align-items:center;gap:0.4rem;">
                    <span class="badge badge-neutral">${CodePathApp.escapeHtml(prob.difficulty)} • ${CodePathApp.escapeHtml(plan.config.language)}</span>
                    <a class="btn btn-secondary btn-sm" href="${CodePathApp.escapeHtml(prob.link)}" target="_blank" rel="noopener noreferrer">Open ↗</a>
                  </div>
                </div>
              </div>
            `;
          })
          .join('');

        const contestBlock = dayObj.isMockContestDay
          ? `
            <div class="break-divider">BREAK</div>
            <div class="timeline-item">
              <div class="timeline-time">14:00</div>
              <div class="timeline-card type-project pressable">
                <div class="timeline-dot-row">
                  <span class="type-dot dot-project"></span>
                  <span>Mock Contest</span>
                </div>
                <div class="task-title">3 Problems in 90 Minutes</div>
                <button type="button" class="btn btn-cp btn-sm open-contest-btn">Launch Timer →</button>
              </div>
            </div>
          `
          : '';

        bodyHtml = `
          ${dateStripHtml}
          <div class="timeline">${timelineItems}${contestBlock}</div>
        `;
      }
    }

    container.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>CP &amp; DSA</h1>
            <p>${CodePathApp.escapeHtml(plan.config.platform)} • ${CodePathApp.escapeHtml(plan.config.language)} • 🔥 ${streak}d streak</p>
          </div>
          <button type="button" class="btn btn-danger-outline btn-sm" id="cp-reset-btn">Reset</button>
        </div>

        ${renderSectionSwitcherHtml()}

        <div class="card" style="margin-bottom:0.9rem;">
          <div class="progress-wrap">
            <div class="progress-header">
              <span>Day ${displayDay}/${plan.config.deadline} • ${solvedCount}/${totalProblems} solved</span>
              <span>${pct}%</span>
            </div>
            <div class="progress-bar">
              <div class="progress-fill orange" style="width:${pct}%"></div>
            </div>
          </div>
        </div>

        <div class="seg-tabs">
          <button type="button" class="seg-btn ${ui.activeTab === 'daily' ? 'active' : ''}" data-cp-tab="daily">Daily Tasks</button>
          <button type="button" class="seg-btn ${ui.activeTab === 'topics' ? 'active' : ''}" data-cp-tab="topics">Topics (${(plan.topics || []).length})</button>
          <button type="button" class="seg-btn ${ui.activeTab === 'contest' ? 'active' : ''}" data-cp-tab="contest">Mock (90m)</button>
        </div>

        ${bodyHtml}
      </div>
    `;

    document.getElementById('cp-reset-btn')?.addEventListener('click', () => {
      if (window.confirm('Reset your CP Track plan and progress? Learn Track will stay untouched.')) {
        stopTimerInterval();
        CodePathStorage.clearCPState();
        ui.wizardStep = 1;
        CodePathApp.showToast('CP Track reset');
        CodePathApp.render();
      }
    });

    container.querySelectorAll('[data-cp-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.activeTab = btn.dataset.cpTab;
        render(container);
      });
    });

    container.querySelectorAll('[data-cp-day]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.selectedDay = Number(btn.dataset.cpDay);
        render(container);
      });
    });

    container.querySelectorAll('.open-contest-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.activeTab = 'contest';
        render(container);
      });
    });

    container.querySelectorAll('.cp-problem-cb').forEach((btn) => {
      btn.addEventListener('click', () => {
        const dayAttr = btn.dataset.day ? Number(btn.dataset.day) : null;
        toggleProblemSolved(btn.dataset.problemId, dayAttr);
      });
    });

    // Mock Contest Timer buttons
    document.getElementById('cp-timer-toggle')?.addEventListener('click', () => {
      const latest = CodePathStorage.getCPState();
      if (!latest || !latest.mockContest) return;
      syncContestTimer(latest);
      if (latest.mockContest.running) {
        latest.mockContest.running = false;
        latest.mockContest.lastTickAt = null;
      } else {
        if (latest.mockContest.remainingSeconds <= 0) {
          latest.mockContest.remainingSeconds = latest.mockContest.durationSeconds;
        }
        latest.mockContest.running = true;
        latest.mockContest.lastTickAt = Date.now();
      }
      CodePathStorage.saveCPState(latest);
      render(container);
    });

    document.getElementById('cp-timer-reset')?.addEventListener('click', () => {
      const latest = CodePathStorage.getCPState();
      if (!latest || !latest.mockContest) return;
      latest.mockContest.running = false;
      latest.mockContest.lastTickAt = null;
      latest.mockContest.remainingSeconds = latest.mockContest.durationSeconds;
      CodePathStorage.saveCPState(latest);
      render(container);
    });

    document.getElementById('cp-contest-complete')?.addEventListener('click', () => {
      const latest = CodePathStorage.getCPState();
      if (!latest || !latest.mockContest) return;
      latest.mockContest.completed = !latest.mockContest.completed;
      latest.mockContest.running = false;
      latest.mockContest.lastTickAt = null;
      if (latest.mockContest.completed) {
        const today = CodePathApp.getTodayISO();
        if (!latest.activityDates.includes(today)) latest.activityDates.push(today);
        CodePathApp.launchConfetti();
        CodePathApp.showToast('Mock Contest completed!');
      }
      CodePathStorage.saveCPState(latest);
      render(container);
    });

    ensureTimerInterval();
    bindSectionSwitcher(container);
  }

  function renderDsaTopicPage(container, topic, allTopics, dsaState) {
    const completedSet = new Set(dsaState.completedTopicIds || []);
    const solvedSet = new Set(dsaState.solvedProblemIds || []);
    const isCompleted = completedSet.has(topic.id);
    const probs = topic.problems || [];
    const solvedInTopic = probs.filter((p) => solvedSet.has(makeDsaProblemId(topic.id, p))).length;
    const diffBadge =
      topic.difficulty === 'Beginner' ? 'badge-green' : topic.difficulty === 'Intermediate' ? 'badge-orange' : 'badge-pink';
    const langKey = ui.dsaCodeLang === 'java' ? 'java' : 'python';
    const activeCode = (topic.code && topic.code[langKey]) || '';
    const quizList = topic.quiz || [];
    const userAnswers = ui.dsaQuizAnswers[topic.id] || {};
    let quizCorrectCount = 0;
    let quizAnsweredCount = 0;
    quizList.forEach((q, qi) => {
      if (userAnswers[qi] !== undefined) {
        quizAnsweredCount += 1;
        if (userAnswers[qi] === q.answer) quizCorrectCount += 1;
      }
    });

    const idx = allTopics.findIndex((t) => t.id === topic.id);
    const nextTopic = idx >= 0 && idx + 1 < allTopics.length ? allTopics[idx + 1] : null;

    container.innerHTML = `
      <div class="page-enter">
        <div class="btn-row" style="justify-content:space-between;margin-bottom:0.85rem;">
          <button type="button" class="btn btn-secondary btn-sm" id="dsa-back-btn">← All Topics</button>
          <button type="button" class="btn ${isCompleted ? 'btn-accent' : 'btn-cp'} btn-sm" id="dsa-top-complete-btn">
            ${isCompleted ? '✓ Completed' : 'Mark Complete'}
          </button>
        </div>

        <div class="card" style="margin-bottom:0.85rem;">
          <div style="display:flex;gap:0.4rem;flex-wrap:wrap;margin-bottom:0.45rem;">
            <span class="badge badge-neutral">${CodePathApp.escapeHtml(topic.category)}</span>
            <span class="badge ${diffBadge}">${CodePathApp.escapeHtml(topic.difficulty)}</span>
            <span class="badge badge-accent">${solvedInTopic}/${probs.length} solved</span>
          </div>
          <h1 style="margin:0 0 0.35rem;font-size:1.3rem;">${CodePathApp.escapeHtml(topic.title)}</h1>
          <p style="margin:0;font-size:0.86rem;">${CodePathApp.escapeHtml(topic.summary)}</p>
        </div>

        <div class="jump-menu">
          <a href="#dsa-sec-explain" class="pill-option" style="text-decoration:none;white-space:nowrap;">1. Intuition</a>
          <a href="#dsa-sec-trace" class="pill-option" style="text-decoration:none;white-space:nowrap;">2. Trace</a>
          <a href="#dsa-sec-complex" class="pill-option" style="text-decoration:none;white-space:nowrap;">3. Complexity</a>
          <a href="#dsa-sec-code" class="pill-option" style="text-decoration:none;white-space:nowrap;">4. Code</a>
          <a href="#dsa-sec-mistakes" class="pill-option" style="text-decoration:none;white-space:nowrap;">5. Pitfalls</a>
          <a href="#dsa-sec-problems" class="pill-option" style="text-decoration:none;white-space:nowrap;">6. Problems</a>
          <a href="#dsa-sec-quiz" class="pill-option" style="text-decoration:none;white-space:nowrap;">7. Quiz</a>
        </div>

        <div id="dsa-sec-explain" class="card dsa-section" style="margin-bottom:0.85rem;">
          <h2 class="section-title" style="margin-top:0;">Explanation &amp; Intuition</h2>
          <p style="font-size:0.88rem;line-height:1.6;">${CodePathApp.escapeHtml(topic.explanation)}</p>
          <div class="banner banner-accent" style="margin-top:0.7rem;margin-bottom:0;">
            <div>
              <strong>Simple Example</strong>
              <p style="margin:0.25rem 0 0;font-size:0.83rem;">${CodePathApp.escapeHtml(topic.simpleExample)}</p>
            </div>
          </div>
        </div>

        <div id="dsa-sec-trace" class="card dsa-section" style="margin-bottom:0.85rem;">
          <h2 class="section-title" style="margin-top:0;">Step-by-Step Walkthrough</h2>
          ${(topic.walkthrough || [])
            .map((step) => `<div class="dsa-trace-step">${CodePathApp.escapeHtml(step)}</div>`)
            .join('')}
        </div>

        <div id="dsa-sec-complex" class="card dsa-section" style="margin-bottom:0.85rem;">
          <h2 class="section-title" style="margin-top:0;">Time &amp; Space Complexity</h2>
          <div class="complexity-grid">
            <div class="complexity-pill">
              <div style="font-size:0.72rem;font-weight:700;color:var(--text-muted);text-transform:uppercase;">Time</div>
              <div style="font-weight:700;font-size:0.88rem;margin-top:0.2rem;font-family:var(--font-mono);">${CodePathApp.escapeHtml((topic.complexity && topic.complexity.time) || '')}</div>
            </div>
            <div class="complexity-pill">
              <div style="font-size:0.72rem;font-weight:700;color:var(--text-muted);text-transform:uppercase;">Space</div>
              <div style="font-weight:700;font-size:0.88rem;margin-top:0.2rem;font-family:var(--font-mono);">${CodePathApp.escapeHtml((topic.complexity && topic.complexity.space) || '')}</div>
            </div>
          </div>
        </div>

        <div id="dsa-sec-code" class="card dsa-section" style="margin-bottom:0.85rem;">
          <div style="display:flex;justify-content:space-between;align-items:center;gap:0.5rem;margin-bottom:0.65rem;flex-wrap:wrap;">
            <h2 class="section-title" style="margin:0;">Implementation</h2>
            <div class="seg-tabs" style="margin:0;min-width:150px;">
              <button type="button" class="seg-btn ${langKey === 'python' ? 'active' : ''}" data-dsa-lang="python">Python</button>
              <button type="button" class="seg-btn ${langKey === 'java' ? 'active' : ''}" data-dsa-lang="java">Java</button>
            </div>
          </div>
          <div class="code-card" style="margin:0;">
            <div class="code-header">
              <span>${langKey === 'python' ? 'Python 3' : 'Java 17+'}</span>
              <button type="button" class="btn btn-secondary btn-sm" id="dsa-copy-code">Copy</button>
            </div>
            <pre><code class="language-${langKey}" id="dsa-code-el">${CodePathApp.escapeHtml(activeCode)}</code></pre>
          </div>
        </div>

        <div id="dsa-sec-mistakes" class="card dsa-section" style="margin-bottom:0.85rem;">
          <h2 class="section-title" style="margin-top:0;">When to Use &amp; Common Mistakes</h2>
          <div style="margin-bottom:0.75rem;">
            <div style="font-size:0.78rem;font-weight:700;color:var(--cat-green);margin-bottom:0.35rem;">WHEN TO USE</div>
            <ul style="margin:0;padding-left:1.15rem;font-size:0.85rem;">
              ${(topic.whenToUse || []).map((w) => `<li style="margin-bottom:0.3rem;">${CodePathApp.escapeHtml(w)}</li>`).join('')}
            </ul>
          </div>
          <div>
            <div style="font-size:0.78rem;font-weight:700;color:var(--cat-pink);margin-bottom:0.35rem;">COMMON MISTAKES</div>
            <ul style="margin:0;padding-left:1.15rem;font-size:0.85rem;">
              ${(topic.commonMistakes || []).map((m) => `<li style="margin-bottom:0.3rem;">${CodePathApp.escapeHtml(m)}</li>`).join('')}
            </ul>
          </div>
        </div>

        <div id="dsa-sec-problems" class="card dsa-section" style="margin-bottom:0.85rem;">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:0.65rem;">
            <h2 class="section-title" style="margin:0;">Practice Problems (${probs.length})</h2>
            <span class="badge badge-neutral">${solvedInTopic}/${probs.length} done</span>
          </div>
          ${probs
            .map((p) => {
              const pid = makeDsaProblemId(topic.id, p);
              const isSolved = solvedSet.has(pid);
              const checkSvg = isSolved
                ? '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="20 6 9 17 4 12"></polyline></svg>'
                : '';
              return `
                <div class="timeline-card type-cp ${isSolved ? 'done' : ''}" style="margin-bottom:0.55rem;">
                  <div class="timeline-top">
                    <div style="min-width:0;">
                      <div class="task-title" style="font-size:0.88rem;">${CodePathApp.escapeHtml(p.title)}</div>
                      <span class="badge badge-neutral" style="margin-top:0.25rem;">${CodePathApp.escapeHtml(p.platform)} • ${CodePathApp.escapeHtml(p.difficulty)}</span>
                    </div>
                    <div style="display:flex;align-items:center;gap:0.45rem;">
                      <a class="btn btn-secondary btn-sm" href="${CodePathApp.escapeHtml(p.link)}" target="_blank" rel="noopener noreferrer">Solve ↗</a>
                      <button type="button" class="check-btn dsa-problem-cb ${isSolved ? 'checked' : ''}" data-dsa-pid="${CodePathApp.escapeHtml(pid)}" aria-label="Toggle solved">${checkSvg}</button>
                    </div>
                  </div>
                </div>
              `;
            })
            .join('')}
        </div>

        <div id="dsa-sec-quiz" class="card dsa-section" style="margin-bottom:0.9rem;">
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:0.65rem;">
            <h2 class="section-title" style="margin:0;">Quick Quiz</h2>
            <span class="badge badge-accent">${quizCorrectCount}/${quizList.length}</span>
          </div>
          ${quizList
            .map((q, qi) => {
              const picked = userAnswers[qi];
              return `
                <div style="padding:0.75rem 0;${qi > 0 ? 'border-top:1px solid var(--border);' : ''}">
                  <div style="font-weight:700;font-size:0.86rem;margin-bottom:0.5rem;">Q${qi + 1}. ${CodePathApp.escapeHtml(q.q)}</div>
                  <div style="display:flex;flex-direction:column;gap:0.35rem;">
                    ${(q.options || [])
                      .map((opt, oi) => {
                        let cls = 'option-card';
                        if (picked !== undefined) {
                          if (oi === q.answer) cls += ' selected';
                          else if (oi === picked) cls += ' wrong';
                        }
                        return `
                          <button type="button" class="${cls}" style="padding:0.55rem 0.75rem;font-size:0.82rem;${picked === oi && oi !== q.answer ? 'border-color:var(--danger);background:var(--danger-soft);' : ''}" data-dsa-qi="${qi}" data-dsa-oi="${oi}">
                            ${CodePathApp.escapeHtml(opt)}
                          </button>
                        `;
                      })
                      .join('')}
                  </div>
                  ${
                    picked !== undefined
                      ? `<div style="margin-top:0.45rem;font-size:0.8rem;color:${picked === q.answer ? 'var(--cat-green)' : 'var(--danger)'};font-weight:600;">
                           ${picked === q.answer ? '✓ Correct!' : '✕ Not quite.'} ${CodePathApp.escapeHtml(q.explanation || '')}
                         </div>`
                      : ''
                  }
                </div>
              `;
            })
            .join('')}
        </div>

        <div class="btn-row" style="justify-content:space-between;margin-bottom:1.25rem;">
          <button type="button" class="btn ${isCompleted ? 'btn-accent' : 'btn-cp'}" id="dsa-bottom-complete-btn" style="flex:1;">
            ${isCompleted ? '✓ Marked Complete (Tap to Undo)' : 'Mark Topic Complete ✓'}
          </button>
          ${nextTopic ? `<button type="button" class="btn btn-secondary" id="dsa-next-topic-btn">Next →</button>` : ''}
        </div>
      </div>
    `;

    // Syntax highlighting if highlight.js is present
    const codeEl = document.getElementById('dsa-code-el');
    if (codeEl && window.hljs && typeof window.hljs.highlightElement === 'function') {
      try {
        window.hljs.highlightElement(codeEl);
      } catch (_err) {
        // Ignore highlight error gracefully
      }
    }

    document.getElementById('dsa-back-btn')?.addEventListener('click', () => {
      ui.dsaTopicId = null;
      renderDsaLibrary(container);
    });

    const toggleComplete = () => {
      const st = CodePathStorage.getDSAState();
      const set = new Set(st.completedTopicIds || []);
      if (set.has(topic.id)) {
        set.delete(topic.id);
        CodePathApp.showToast('Topic unmarked');
      } else {
        set.add(topic.id);
        CodePathApp.launchConfetti();
        CodePathApp.showToast(`${topic.title} completed!`);
      }
      st.completedTopicIds = Array.from(set);
      CodePathStorage.saveDSAState(st);
      renderDsaLibrary(container);
    };

    document.getElementById('dsa-top-complete-btn')?.addEventListener('click', toggleComplete);
    document.getElementById('dsa-bottom-complete-btn')?.addEventListener('click', toggleComplete);

    document.getElementById('dsa-next-topic-btn')?.addEventListener('click', () => {
      if (nextTopic) {
        ui.dsaTopicId = nextTopic.id;
        window.scrollTo({ top: 0, behavior: 'smooth' });
        renderDsaLibrary(container);
      }
    });

    container.querySelectorAll('[data-dsa-lang]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.dsaCodeLang = btn.dataset.dsaLang;
        renderDsaLibrary(container);
      });
    });

    document.getElementById('dsa-copy-code')?.addEventListener('click', () => {
      if (navigator.clipboard && activeCode) {
        navigator.clipboard.writeText(activeCode).then(
          () => CodePathApp.showToast('Code copied!'),
          () => CodePathApp.showToast('Copy failed')
        );
      } else {
        CodePathApp.showToast('Code ready to copy');
      }
    });

    container.querySelectorAll('.dsa-problem-cb').forEach((btn) => {
      btn.addEventListener('click', () => {
        const pid = btn.dataset.dsaPid;
        const st = CodePathStorage.getDSAState();
        const set = new Set(st.solvedProblemIds || []);
        if (set.has(pid)) set.delete(pid);
        else {
          set.add(pid);
          CodePathApp.showToast('Problem checked off!');
        }
        st.solvedProblemIds = Array.from(set);
        CodePathStorage.saveDSAState(st);
        renderDsaLibrary(container);
      });
    });

    container.querySelectorAll('[data-dsa-qi]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const qi = Number(btn.dataset.dsaQi);
        const oi = Number(btn.dataset.dsaOi);
        if (!ui.dsaQuizAnswers[topic.id]) ui.dsaQuizAnswers[topic.id] = {};
        ui.dsaQuizAnswers[topic.id][qi] = oi;
        const st = CodePathStorage.getDSAState();
        let score = 0;
        quizList.forEach((qq, idxQ) => {
          if (ui.dsaQuizAnswers[topic.id][idxQ] === qq.answer) score += 1;
        });
        st.quizScores = st.quizScores || {};
        st.quizScores[topic.id] = score;
        CodePathStorage.saveDSAState(st);
        renderDsaLibrary(container);
      });
    });
  }

  function renderDsaLibrary(container) {
    if (!ui.cachedDsaJson) {
      if (!ui.dsaLoading) {
        ui.dsaLoading = true;
        ui.dsaLoadError = '';
        loadDsaData()
          .then(() => {
            ui.dsaLoading = false;
            render(container);
          })
          .catch((err) => {
            ui.dsaLoading = false;
            ui.dsaLoadError = err.message || 'Unable to load DSA library.';
            render(container);
          });
      }
      container.innerHTML = `
        <div class="page-enter">
          ${renderSectionSwitcherHtml()}
          <div class="card">
            <h2 style="margin:0 0 0.4rem;">Algorithms &amp; DSA Library</h2>
            <p style="margin:0;color:var(--text-muted);">${ui.dsaLoadError ? CodePathApp.escapeHtml(ui.dsaLoadError) : 'Loading 55 DSA topics...'}</p>
          </div>
        </div>
      `;
      bindSectionSwitcher(container);
      return;
    }

    const allTopics = ui.cachedDsaJson.topics || [];
    const dsaState = CodePathStorage.getDSAState();

    if (ui.dsaTopicId) {
      const selectedTopic = allTopics.find((t) => t.id === ui.dsaTopicId);
      if (selectedTopic) {
        renderDsaTopicPage(container, selectedTopic, allTopics, dsaState);
        return;
      }
      ui.dsaTopicId = null;
    }

    const completedSet = new Set(dsaState.completedTopicIds || []);
    const solvedSet = new Set(dsaState.solvedProblemIds || []);
    const totalTopics = allTopics.length;
    const completedCount = allTopics.filter((t) => completedSet.has(t.id)).length;
    const totalProbs = allTopics.reduce((acc, t) => acc + (t.problems ? t.problems.length : 0), 0);
    const solvedProbsCount = (dsaState.solvedProblemIds || []).length;
    const pct = totalTopics > 0 ? Math.round((completedCount / totalTopics) * 100) : 0;

    const categories = ['All'];
    allTopics.forEach((t) => {
      if (t.category && !categories.includes(t.category)) categories.push(t.category);
    });
    const difficulties = ['All', 'Beginner', 'Intermediate', 'Advanced'];

    const q = ui.dsaQuery.trim().toLowerCase();
    const filtered = allTopics.filter((t) => {
      if (ui.dsaDiffFilter !== 'All' && t.difficulty !== ui.dsaDiffFilter) return false;
      if (ui.dsaCatFilter !== 'All' && t.category !== ui.dsaCatFilter) return false;
      if (!q) return true;
      return (
        (t.title || '').toLowerCase().includes(q) ||
        (t.summary || '').toLowerCase().includes(q) ||
        (t.category || '').toLowerCase().includes(q)
      );
    });

    container.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>Algorithms &amp; DSA</h1>
            <p>${completedCount}/${totalTopics} topics completed • ${solvedProbsCount}/${totalProbs} problems solved</p>
          </div>
        </div>

        ${renderSectionSwitcherHtml()}

        <div class="card" style="margin-bottom:0.85rem;">
          <div class="progress-wrap">
            <div class="progress-header">
              <span>DSA Mastery Checklist</span>
              <span>${pct}%</span>
            </div>
            <div class="progress-bar">
              <div class="progress-fill orange" style="width:${pct}%"></div>
            </div>
          </div>
        </div>

        <div class="dsa-search-bar">
          <input type="search" id="dsa-search-input" class="input" placeholder="Search algorithms, trees, DP, graphs..." value="${CodePathApp.escapeHtml(ui.dsaQuery)}" />
          <div class="pill-select">
            ${difficulties
              .map(
                (d) =>
                  `<button type="button" class="pill-option ${ui.dsaDiffFilter === d ? 'selected' : ''}" data-dsa-diff="${d}" style="padding:0.35rem 0.7rem;font-size:0.78rem;">${d}</button>`
              )
              .join('')}
          </div>
          <div class="jump-menu" style="margin-bottom:0;">
            ${categories
              .map(
                (c) =>
                  `<button type="button" class="pill-option ${ui.dsaCatFilter === c ? 'selected' : ''}" data-dsa-cat="${CodePathApp.escapeHtml(c)}" style="padding:0.32rem 0.65rem;font-size:0.76rem;white-space:nowrap;">${CodePathApp.escapeHtml(c)}</button>`
              )
              .join('')}
          </div>
        </div>

        <div style="font-size:0.78rem;color:var(--text-muted);margin-bottom:0.55rem;">
          Showing ${filtered.length} of ${totalTopics} topics
        </div>

        ${
          filtered.length === 0
            ? `<div class="card"><p style="margin:0;">No DSA topics match "${CodePathApp.escapeHtml(ui.dsaQuery)}" with the current filters.</p></div>`
            : filtered
                .map((t) => {
                  const done = completedSet.has(t.id);
                  const tProbs = t.problems || [];
                  const tSolved = tProbs.filter((p) => solvedSet.has(makeDsaProblemId(t.id, p))).length;
                  const diffCls =
                    t.difficulty === 'Beginner' ? 'badge-green' : t.difficulty === 'Intermediate' ? 'badge-orange' : 'badge-pink';
                  const checkSvg = done
                    ? '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="20 6 9 17 4 12"></polyline></svg>'
                    : '';
                  return `
                    <div class="dsa-topic-card" data-open-dsa="${CodePathApp.escapeHtml(t.id)}">
                      <div style="min-width:0;flex:1;">
                        <div style="display:flex;align-items:center;gap:0.35rem;flex-wrap:wrap;margin-bottom:0.25rem;">
                          <span class="badge badge-neutral">${CodePathApp.escapeHtml(t.category)}</span>
                          <span class="badge ${diffCls}">${CodePathApp.escapeHtml(t.difficulty)}</span>
                          <span style="font-size:0.72rem;color:var(--text-muted);">${tSolved}/${tProbs.length} probs</span>
                        </div>
                        <div style="font-weight:700;font-size:0.92rem;">${CodePathApp.escapeHtml(t.title)}</div>
                        <div style="font-size:0.78rem;color:var(--text-secondary);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${CodePathApp.escapeHtml(t.summary)}</div>
                      </div>
                      <button type="button" class="check-btn dsa-list-cb ${done ? 'checked' : ''}" data-dsa-toggle="${CodePathApp.escapeHtml(t.id)}" aria-label="Mark topic complete">${checkSvg}</button>
                    </div>
                  `;
                })
                .join('')
        }
      </div>
    `;

    bindSectionSwitcher(container);

    const searchInput = document.getElementById('dsa-search-input');
    searchInput?.addEventListener('input', (e) => {
      ui.dsaQuery = e.target.value;
      const pos = e.target.selectionStart;
      renderDsaLibrary(container);
      const nextInput = document.getElementById('dsa-search-input');
      if (nextInput) {
        nextInput.focus();
        try {
          nextInput.setSelectionRange(pos, pos);
        } catch (_err) {
          // Non-text search input fallback
        }
      }
    });

    container.querySelectorAll('[data-dsa-diff]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.dsaDiffFilter = btn.dataset.dsaDiff;
        renderDsaLibrary(container);
      });
    });

    container.querySelectorAll('[data-dsa-cat]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.dsaCatFilter = btn.dataset.dsaCat;
        renderDsaLibrary(container);
      });
    });

    container.querySelectorAll('.dsa-list-cb').forEach((btn) => {
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        const tid = btn.dataset.dsaToggle;
        const st = CodePathStorage.getDSAState();
        const set = new Set(st.completedTopicIds || []);
        if (set.has(tid)) set.delete(tid);
        else {
          set.add(tid);
          CodePathApp.launchConfetti();
          CodePathApp.showToast('Topic completed!');
        }
        st.completedTopicIds = Array.from(set);
        CodePathStorage.saveDSAState(st);
        renderDsaLibrary(container);
      });
    });

    container.querySelectorAll('[data-open-dsa]').forEach((card) => {
      card.addEventListener('click', () => {
        ui.dsaTopicId = card.dataset.openDsa;
        renderDsaLibrary(container);
      });
    });
  }

  function render(container) {
    if (!container) return;
    if (ui.cpSection === 'dsa') {
      renderDsaLibrary(container);
      return;
    }
    const plan = CodePathStorage.getCPState();
    if (!plan || !plan.config || !Array.isArray(plan.schedule)) {
      renderSetupWizard(container);
    } else {
      renderDashboard(container, plan);
    }
  }

  return {
    render
  };
})();
