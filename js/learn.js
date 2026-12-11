/**
 * CodePath — Learn Track Module
 * -----------------------------
 * Strictly independent from CP Track ("codepath_learn" only).
 * Features:
 * - 3-step Setup Wizard with progress dots & 14-technology card grid
 * - Prerequisite prep-block splitting (React/Node.js -> JS, Flutter -> Dart)
 * - 30/60/90-day scaling, horizontal Date Strip, vertical Timeline + BREAK dividers
 * - Behind detection & Reschedule
 * - Detailed Module Page: reading-progress bar, jump menu, objectives,
 *   structured sections (content, mistakes, tips, Key takeaways),
 *   examples with expected output + highlight.js + Copy, difficulty-badged exercises,
 *   mini challenge, 8-question quiz with explanations, cheatsheet, confetti completion.
 */

const LearnTrack = (() => {
  const ui = {
    view: 'dashboard', // 'dashboard' | 'module'
    activeTab: 'daily', // 'daily' | 'all' | 'modules'
    wizardStep: 1, // 1 | 2 | 3
    selectedDay: null,
    activeModuleId: null,
    setupDraft: {
      techId: 'python',
      level: 'beginner',
      deadline: 30,
      hoursPerDay: 2,
      knowsPrereq: null
    },
    cachedTechModules: {},
    scrollListenerAttached: false
  };

  function handleReadingScroll() {
    if (ui.view !== 'module') {
      CodePathApp.setReadingProgressVisible(false);
      return;
    }
    const doc = document.documentElement;
    const scrollTop = window.scrollY || doc.scrollTop || 0;
    const maxScroll = Math.max(1, doc.scrollHeight - window.innerHeight);
    const pct = Math.round((scrollTop / maxScroll) * 100);
    CodePathApp.setReadingProgressVisible(true, pct);
  }

  function ensureScrollListener() {
    if (ui.scrollListenerAttached) return;
    window.addEventListener('scroll', handleReadingScroll, { passive: true });
    ui.scrollListenerAttached = true;
  }

  async function fetchTechJson(techEntry) {
    if (ui.cachedTechModules[techEntry.id]) return ui.cachedTechModules[techEntry.id];
    const res = await fetch(techEntry.dataFile);
    if (!res.ok) throw new Error(`Failed to load ${techEntry.dataFile} (${res.status})`);
    const data = await res.json();
    ui.cachedTechModules[techEntry.id] = data;
    return data;
  }

  async function ensurePlanModulesLoaded(planState) {
    const indexData = await CodePathApp.loadDataIndex();
    const techIds = new Set([planState.config.techId]);
    if (planState.config.prereqTechId && planState.config.includePrep) {
      techIds.add(planState.config.prereqTechId);
    }

    const loaded = [];
    for (const tid of techIds) {
      const entry = indexData.learn.find((t) => t.id === tid);
      if (entry && entry.available) {
        try {
          const json = await fetchTechJson(entry);
          if (Array.isArray(json.modules)) {
            json.modules.forEach((m) => loaded.push({ ...m, techId: tid, techName: entry.name }));
          }
        } catch (err) {
          console.warn('[LearnTrack] Could not load modules for', tid, err);
        }
      }
    }
    return loaded;
  }

  function formatProse(text) {
    if (!text) return '';
    return String(text)
      .split(/\n\s*\n/)
      .map((para) => {
        let safe = CodePathApp.escapeHtml(para.trim());
        safe = safe.replace(/`([^`]+)`/g, '<code>$1</code>');
        safe = safe.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
        safe = safe.replace(/\n/g, '<br>');
        return `<p>${safe}</p>`;
      })
      .join('');
  }

  function buildScaledTaskUnits(modules, deadline, hoursPerDay, isPrep = false, overallDeadline = deadline) {
    const totalAvailableHours = deadline * hoursPerDay;

    let selected = overallDeadline === 30
      ? modules.filter((m) => !m.optional)
      : [...modules];

    if (selected.length === 0) selected = [...modules];

    let runningHours = 0;
    const fitted = [];
    for (const mod of selected) {
      const modHours = Number(mod.hours) || 1;
      if (fitted.length === 0 || runningHours + modHours <= totalAvailableHours * 1.15) {
        fitted.push(mod);
        runningHours += modHours;
      }
    }

    const units = [];
    let counter = 1;

    fitted.forEach((mod, idx) => {
      const modHours = Number(mod.hours) || 1;
      const prefix = isPrep ? '[Prep] ' : '';

      if (overallDeadline === 30 && fitted.length >= deadline) {
        units.push({
          id: `lt-${counter++}`,
          moduleId: mod.id,
          techId: mod.techId,
          title: `${prefix}${mod.title}`,
          kind: 'Lesson & Practice',
          taskType: 'lesson',
          hours: modHours,
          completed: false
        });
      } else {
        const part1Hours = Math.max(0.5, Math.round(modHours * 0.5 * 10) / 10);
        const part2Hours = Math.max(0.5, Math.round((modHours - part1Hours) * 10) / 10);

        units.push({
          id: `lt-${counter++}`,
          moduleId: mod.id,
          techId: mod.techId,
          title: `${prefix}${mod.title} — Lesson & Examples`,
          kind: 'Lesson',
          taskType: 'lesson',
          hours: part1Hours,
          completed: false
        });

        units.push({
          id: `lt-${counter++}`,
          moduleId: mod.id,
          techId: mod.techId,
          title: `${prefix}${mod.title} — Exercises & Quiz`,
          kind: 'Quiz & Practice',
          taskType: idx % 2 === 0 ? 'practice' : 'quiz',
          hours: part2Hours,
          completed: false
        });

        if (overallDeadline === 90 && !isPrep) {
          const isProject = mod.id.includes('project') || idx === fitted.length - 1;
          units.push({
            id: `lt-${counter++}`,
            moduleId: mod.id,
            techId: mod.techId,
            title: isProject
              ? `Build & Extend: ${mod.title}`
              : `Deep Practice: ${mod.title}`,
            kind: isProject ? 'Project' : 'Extra Practice',
            taskType: isProject ? 'project' : 'practice',
            hours: 1,
            completed: false
          });
        }
      }
    });

    return units;
  }

  function distributeTasksAcrossDays(tasks, startDay, endDay, hoursPerDay) {
    const totalDays = Math.max(1, endDay - startDay + 1);
    const daysMap = new Map();
    for (let d = startDay; d <= endDay; d++) {
      daysMap.set(d, { day: d, tasks: [] });
    }

    if (tasks.length === 0) return Array.from(daysMap.values());

    const n = tasks.length;
    for (let i = 0; i < n; i++) {
      const idealOffset = Math.floor((i * totalDays) / n);
      const targetDay = startDay + Math.min(totalDays - 1, idealOffset);

      let placed = false;
      for (let d = targetDay; d <= endDay; d++) {
        const bucket = daysMap.get(d);
        const currentHours = bucket.tasks.reduce((s, t) => s + (t.hours || 1), 0);
        if (bucket.tasks.length < 3 && (bucket.tasks.length === 0 || currentHours + (tasks[i].hours || 1) <= hoursPerDay + 0.5)) {
          bucket.tasks.push(tasks[i]);
          placed = true;
          break;
        }
      }

      if (!placed) {
        let bestDay = startDay;
        let minLen = Infinity;
        for (let d = startDay; d <= endDay; d++) {
          const len = daysMap.get(d).tasks.length;
          if (len < minLen) {
            minLen = len;
            bestDay = d;
          }
        }
        daysMap.get(bestDay).tasks.push(tasks[i]);
      }
    }

    // Assign clean timeline time labels per day
    const result = [];
    for (const dayObj of daysMap.values()) {
      if (dayObj.tasks.length > 0) {
        dayObj.tasks.forEach((t, idx) => {
          t.timeSlot = `${String(9 + idx * 2).padStart(2, '0')}:00`;
        });
        result.push(dayObj);
      }
    }
    return result;
  }

  async function generatePlan(draft) {
    const indexData = await CodePathApp.loadDataIndex();
    const techEntry = indexData.learn.find((t) => t.id === draft.techId);
    if (!techEntry || !techEntry.available) {
      CodePathApp.showToast('Selected technology is coming soon.');
      return;
    }

    const techJson = await fetchTechJson(techEntry);
    const levelLower = draft.level.toLowerCase();
    const levelModules = (techJson.modules || []).filter(
      (m) => (m.level || 'beginner').toLowerCase() === levelLower
    );

    if (levelModules.length === 0) {
      CodePathApp.showToast(`No ${draft.level} modules available for ${techEntry.name} yet.`);
      return;
    }

    const mainModules = levelModules.map((m) => ({
      ...m,
      techId: techEntry.id,
      techName: techEntry.name
    }));

    const includePrep = Boolean(techEntry.prerequisite && draft.knowsPrereq === false);
    let schedule = [];
    let allPlanModules = [...mainModules];

    if (includePrep) {
      const prepEntry = indexData.learn.find((t) => t.id === techEntry.prerequisite);
      const prepDays = Math.max(5, Math.round(draft.deadline * 0.25));
      const mainStartDay = prepDays + 1;

      let prepModules = [];
      if (prepEntry && prepEntry.available) {
        const prepJson = await fetchTechJson(prepEntry);
        prepModules = (prepJson.modules || [])
          .filter((m) => (m.level || 'beginner').toLowerCase() === 'beginner')
          .slice(0, 6)
          .map((m) => ({ ...m, techId: prepEntry.id, techName: prepEntry.name }));
        allPlanModules = [...prepModules, ...mainModules];
      }

      const prepTasks = buildScaledTaskUnits(prepModules, prepDays, draft.hoursPerDay, true, draft.deadline);
      const mainTasks = buildScaledTaskUnits(
        mainModules,
        draft.deadline - prepDays,
        draft.hoursPerDay,
        false,
        draft.deadline
      ).map((t, i) => ({ ...t, id: `lt-main-${i + 1}` }));

      schedule = [
        ...distributeTasksAcrossDays(prepTasks, 1, prepDays, draft.hoursPerDay),
        ...distributeTasksAcrossDays(mainTasks, mainStartDay, draft.deadline, draft.hoursPerDay)
      ];
    } else {
      const tasks = buildScaledTaskUnits(mainModules, draft.deadline, draft.hoursPerDay, false, draft.deadline);
      schedule = distributeTasksAcrossDays(tasks, 1, draft.deadline, draft.hoursPerDay);
    }

    const scheduledModuleIds = new Set(schedule.flatMap((d) => d.tasks.map((t) => t.moduleId)));
    const includedModules = allPlanModules.filter((m) => scheduledModuleIds.has(m.id));

    const planState = {
      version: 2,
      startDate: CodePathApp.getTodayISO(),
      config: {
        techId: techEntry.id,
        technologyName: techEntry.name,
        level: draft.level,
        deadline: draft.deadline,
        hoursPerDay: draft.hoursPerDay,
        prereqTechId: techEntry.prerequisite || null,
        includePrep
      },
      modulesSnapshot: includedModules.map((m) => ({
        id: m.id,
        title: m.title,
        level: m.level,
        hours: m.hours,
        optional: Boolean(m.optional),
        techId: m.techId,
        techName: m.techName
      })),
      schedule,
      completedModuleIds: [],
      quizScores: {},
      activityDates: []
    };

    CodePathStorage.saveLearnState(planState);
    ui.view = 'dashboard';
    ui.activeTab = 'daily';
    ui.selectedDay = schedule[0] ? schedule[0].day : 1;
    CodePathApp.showToast(`${techEntry.name} ${draft.deadline}-day plan ready!`);
    CodePathApp.render();
  }

  function toggleTask(taskId) {
    const plan = CodePathStorage.getLearnState();
    if (!plan) return;

    let targetModuleId = null;
    let nowCompleted = false;
    let completedDayObj = null;

    plan.schedule.forEach((day) => {
      day.tasks.forEach((task) => {
        if (task.id === taskId) {
          task.completed = !task.completed;
          targetModuleId = task.moduleId;
          nowCompleted = task.completed;
          if (nowCompleted && day.tasks.every((t) => t.completed)) {
            completedDayObj = day;
          }
        }
      });
    });

    if (targetModuleId) {
      const relatedTasks = plan.schedule.flatMap((d) =>
        d.tasks.filter((t) => t.moduleId === targetModuleId)
      );
      const allDone = relatedTasks.length > 0 && relatedTasks.every((t) => t.completed);
      const completedSet = new Set(plan.completedModuleIds || []);
      if (allDone) completedSet.add(targetModuleId);
      else completedSet.delete(targetModuleId);
      plan.completedModuleIds = Array.from(completedSet);
    }

    if (nowCompleted) {
      const today = CodePathApp.getTodayISO();
      if (!plan.activityDates.includes(today)) plan.activityDates.push(today);
      if (completedDayObj) {
        CodePathApp.launchConfetti();
        CodePathApp.showToast(`Day ${completedDayObj.day} completed!`);
      }
    }

    CodePathStorage.saveLearnState(plan);
    CodePathApp.render();
  }

  function markModuleComplete(moduleId) {
    const plan = CodePathStorage.getLearnState();
    if (!plan) return;

    const completedSet = new Set(plan.completedModuleIds || []);
    completedSet.add(moduleId);
    plan.completedModuleIds = Array.from(completedSet);

    plan.schedule.forEach((day) => {
      day.tasks.forEach((task) => {
        if (task.moduleId === moduleId) task.completed = true;
      });
    });

    const today = CodePathApp.getTodayISO();
    if (!plan.activityDates.includes(today)) plan.activityDates.push(today);

    CodePathStorage.saveLearnState(plan);
    CodePathApp.launchConfetti();
    CodePathApp.showToast('Module completed! 🎉');
    CodePathApp.render();
  }

  function rescheduleRemaining() {
    const plan = CodePathStorage.getLearnState();
    if (!plan) return;

    const currentDay = CodePathApp.getElapsedDayNumber(plan.startDate);
    const deadline = plan.config.deadline;
    const targetEndDay = Math.max(currentDay, deadline);

    const completedBuckets = [];
    const remainingTasks = [];

    plan.schedule.forEach((dayObj) => {
      const done = dayObj.tasks.filter((t) => t.completed);
      const todo = dayObj.tasks.filter((t) => !t.completed);
      if (done.length > 0) completedBuckets.push({ day: dayObj.day, tasks: done });
      todo.forEach((t) => remainingTasks.push(t));
    });

    const newBuckets = distributeTasksAcrossDays(
      remainingTasks,
      currentDay,
      targetEndDay,
      plan.config.hoursPerDay
    );

    const mergedMap = new Map();
    completedBuckets.forEach((b) => mergedMap.set(b.day, { day: b.day, tasks: [...b.tasks] }));
    newBuckets.forEach((b) => {
      if (mergedMap.has(b.day)) mergedMap.get(b.day).tasks.push(...b.tasks);
      else mergedMap.set(b.day, { day: b.day, tasks: [...b.tasks] });
    });

    plan.schedule = Array.from(mergedMap.values()).sort((a, b) => a.day - b.day);
    if (targetEndDay > plan.config.deadline) plan.config.deadline = targetEndDay;

    ui.selectedDay = currentDay;
    CodePathStorage.saveLearnState(plan);
    CodePathApp.showToast(`Rescheduled ${remainingTasks.length} remaining task(s).`);
    CodePathApp.render();
  }

  /**
   * Render Step-by-Step Setup Wizard with Progress Dots & 14-Tech Card Grid.
   */
  async function renderSetupWizard(container) {
    CodePathApp.setReadingProgressVisible(false);
    let indexData;
    try {
      indexData = await CodePathApp.loadDataIndex();
    } catch (err) {
      container.innerHTML = `<div class="card"><p>Error loading technologies: ${CodePathApp.escapeHtml(err.message)}</p></div>`;
      return;
    }
    if (CodePathApp.getActiveRoute() !== 'learn') return;

    const techs = indexData.learn || [];
    const selectedTech = techs.find((t) => t.id === ui.setupDraft.techId) || techs[0];
    if (selectedTech) ui.setupDraft.techId = selectedTech.id;

    const needsPrereq = Boolean(selectedTech && selectedTech.prerequisite);
    const prereqTech = needsPrereq ? techs.find((t) => t.id === selectedTech.prerequisite) : null;

    const dotsHtml = [1, 2, 3]
      .map((s) => `<span class="w-dot ${ui.wizardStep === s ? 'active' : ''}"></span>`)
      .join('');

    let stepHtml = '';
    if (ui.wizardStep === 1) {
      const cardsHtml = techs
        .map((t) => {
          const isSelected = t.id === ui.setupDraft.techId;
          const badge = t.available
            ? '<span class="badge badge-green">Ready</span>'
            : '<span class="badge badge-neutral">Coming soon</span>';
          return `
            <button type="button" class="option-card ${isSelected ? 'selected' : ''} ${t.available ? '' : 'coming-soon'}" data-tech-id="${CodePathApp.escapeHtml(t.id)}">
              <div style="display:flex;justify-content:space-between;align-items:center;gap:0.25rem;">
                <span class="option-title">${CodePathApp.escapeHtml(t.name)}</span>
                ${badge}
              </div>
              <span class="option-sub">${CodePathApp.escapeHtml(t.type)}${t.prerequisite ? ` • needs ${CodePathApp.escapeHtml(t.prerequisite)}` : ''}</span>
            </button>
          `;
        })
        .join('');

      const comingSoonBanner =
        selectedTech && !selectedTech.available
          ? `<div class="banner banner-warning" style="margin-top:0.85rem;"><span><strong>${CodePathApp.escapeHtml(selectedTech.name)}</strong> is coming soon! Python, JavaScript, Java, Dart, PHP, React, Node.js, and Flutter are ready now.</span></div>`
          : '';

      const prereqPromptHtml = needsPrereq
        ? `
          <div class="callout-box" style="margin-top:0.85rem;">
            <div style="font-weight:700;margin-bottom:0.4rem;">Do you know ${CodePathApp.escapeHtml(prereqTech ? prereqTech.name : selectedTech.prerequisite)}?</div>
            <p style="margin:0 0 0.5rem;font-size:0.78rem;color:var(--text-secondary);">If not, we will add a prep block at the start and split your deadline.</p>
            <div class="pill-select">
              <button type="button" class="pill-option ${ui.setupDraft.knowsPrereq === true ? 'selected' : ''}" data-prereq="yes">Yes</button>
              <button type="button" class="pill-option ${ui.setupDraft.knowsPrereq === false ? 'selected' : ''}" data-prereq="no">No, add prep</button>
            </div>
          </div>
        `
        : '';

      stepHtml = `
        <h2 style="margin:0 0 0.25rem;font-size:1.1rem;">1. Choose Technology</h2>
        <p style="margin:0 0 0.85rem;font-size:0.82rem;color:var(--text-muted);">11 languages &amp; 3 frameworks supported in catalog.</p>
        <div class="tech-grid">${cardsHtml}</div>
        ${prereqPromptHtml}
        ${comingSoonBanner}
      `;
    } else if (ui.wizardStep === 2) {
      const supportedLevels = Array.isArray(selectedTech.levels) && selectedTech.levels.length > 0
        ? selectedTech.levels.map((lv) => lv.toLowerCase())
        : ['beginner'];
      const levels = [
        { id: 'beginner', label: 'Beginner', sub: 'Core fundamentals & CLI mini project' },
        { id: 'intermediate', label: 'Intermediate', sub: 'OOP, decorators, APIs & CLI app' },
        { id: 'advanced', label: 'Advanced', sub: 'Async, concurrency, testing & REST API' }
      ];
      const levelSupported = supportedLevels.includes(ui.setupDraft.level);
      stepHtml = `
        <h2 style="margin:0 0 0.25rem;font-size:1.1rem;">2. Skill Level</h2>
        <p style="margin:0 0 0.85rem;font-size:0.82rem;color:var(--text-muted);">Pick your starting level for ${CodePathApp.escapeHtml(selectedTech.name)}.</p>
        <div style="display:flex;flex-direction:column;gap:0.55rem;">
          ${levels
            .map((l) => {
              const ready = supportedLevels.includes(l.id);
              const badge = ready
                ? '<span class="badge badge-green">Ready</span>'
                : '<span class="badge badge-neutral">Coming soon</span>';
              return `
                <button type="button" class="option-card ${ui.setupDraft.level === l.id ? 'selected' : ''} ${ready ? '' : 'coming-soon'}" data-level="${l.id}">
                  <div style="display:flex;justify-content:space-between;align-items:center;gap:0.4rem;">
                    <span class="option-title">${l.label}</span>
                    ${badge}
                  </div>
                  <span class="option-sub">${l.sub}</span>
                </button>
              `;
            })
            .join('')}
        </div>
        ${!levelSupported ? `<div class="banner banner-warning" style="margin-top:0.85rem;"><span>${CodePathApp.escapeHtml(selectedTech.name)} <strong>${CodePathApp.escapeHtml(ui.setupDraft.level)}</strong> modules are coming soon.</span></div>` : ''}
      `;
    } else {
      const deadlines = [30, 60, 90];
      const hoursOptions = [1, 2, 3, 4];
      stepHtml = `
        <h2 style="margin:0 0 0.25rem;font-size:1.1rem;">3. Deadline &amp; Daily Pace</h2>
        <p style="margin:0 0 0.9rem;font-size:0.82rem;color:var(--text-muted);">Total budget: <strong>${ui.setupDraft.deadline * ui.setupDraft.hoursPerDay} hours</strong></p>

        <div style="margin-bottom:1rem;">
          <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Deadline</div>
          <div class="pill-select">
            ${deadlines
              .map((d) => {
                const label = d === 30 ? '30d (Core)' : d === 60 ? '60d (Full)' : '90d (+Projects)';
                return `<button type="button" class="pill-option ${ui.setupDraft.deadline === d ? 'selected' : ''}" data-deadline="${d}">${label}</button>`;
              })
              .join('')}
          </div>
        </div>

        <div>
          <div style="font-size:0.82rem;font-weight:700;margin-bottom:0.45rem;">Hours per day</div>
          <div class="pill-select">
            ${hoursOptions
              .map(
                (h) =>
                  `<button type="button" class="pill-option ${ui.setupDraft.hoursPerDay === h ? 'selected' : ''}" data-hours="${h}">${h}h / day</button>`
              )
              .join('')}
          </div>
        </div>
      `;
    }

    const supportedLevels = Array.isArray(selectedTech?.levels) && selectedTech.levels.length > 0
      ? selectedTech.levels.map((lv) => lv.toLowerCase())
      : ['beginner'];
    const canProceedStep1 = Boolean(selectedTech && selectedTech.available && (!needsPrereq || ui.setupDraft.knowsPrereq !== null));
    const canProceedStep2 = supportedLevels.includes(ui.setupDraft.level);
    const canGenerate = canProceedStep1 && canProceedStep2;

    container.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>Learn Setup</h1>
            <p>Step ${ui.wizardStep} of 3</p>
          </div>
        </div>

        <div class="wizard-dots">${dotsHtml}</div>

        <div class="card">
          <form id="learn-setup-form">
            ${stepHtml}
            <div class="btn-row" style="margin-top:1.2rem;justify-content:space-between;">
              ${
                ui.wizardStep > 1
                  ? '<button type="button" class="btn btn-secondary" id="learn-wiz-back">← Back</button>'
                  : '<span></span>'
              }
              ${
                ui.wizardStep < 3
                  ? `<button type="button" class="btn btn-primary" id="learn-wiz-next" ${(ui.wizardStep === 1 && !canProceedStep1) || (ui.wizardStep === 2 && !canProceedStep2) ? 'disabled' : ''}>Next →</button>`
                  : `<button type="submit" class="btn btn-primary" ${canGenerate ? '' : 'disabled'}>Generate Plan →</button>`
              }
            </div>
          </form>
        </div>
      </div>
    `;

    container.querySelectorAll('[data-tech-id]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.techId = btn.dataset.techId;
        ui.setupDraft.knowsPrereq = null;
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-prereq]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.knowsPrereq = btn.dataset.prereq === 'yes';
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-level]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.level = btn.dataset.level;
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-deadline]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.deadline = Number(btn.dataset.deadline);
        renderSetupWizard(container);
      });
    });

    container.querySelectorAll('[data-hours]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.setupDraft.hoursPerDay = Number(btn.dataset.hours);
        renderSetupWizard(container);
      });
    });

    document.getElementById('learn-wiz-back')?.addEventListener('click', () => {
      ui.wizardStep = Math.max(1, ui.wizardStep - 1);
      renderSetupWizard(container);
    });

    document.getElementById('learn-wiz-next')?.addEventListener('click', () => {
      ui.wizardStep = Math.min(3, ui.wizardStep + 1);
      renderSetupWizard(container);
    });

    document.getElementById('learn-setup-form')?.addEventListener('submit', async (e) => {
      e.preventDefault();
      await generatePlan(ui.setupDraft);
    });
  }

  /**
   * Render Detailed Module Page (Step 3 schema + graceful legacy fallback).
   */
  async function renderModulePage(container, plan, moduleId) {
    ensureScrollListener();
    const modules = await ensurePlanModulesLoaded(plan);
    if (CodePathApp.getActiveRoute() !== 'learn') return;
    const modIndex = modules.findIndex((m) => m.id === moduleId);
    const mod = modIndex >= 0 ? modules[modIndex] : null;

    if (!mod) {
      CodePathApp.setReadingProgressVisible(false);
      container.innerHTML = `
        <div class="card">
          <p>Module not found.</p>
          <button type="button" class="btn btn-secondary" id="mod-back">← Back to Plan</button>
        </div>
      `;
      document.getElementById('mod-back')?.addEventListener('click', () => {
        ui.view = 'dashboard';
        render(container);
      });
      return;
    }

    const isCompleted = (plan.completedModuleIds || []).includes(mod.id);
    const prevMod = modIndex > 0 ? modules[modIndex - 1] : null;
    const nextMod = modIndex < modules.length - 1 ? modules[modIndex + 1] : null;
    const savedQuiz = (plan.quizScores && plan.quizScores[mod.id]) || { answers: {}, score: 0 };
    const rawTech = (mod.techId || 'python').toLowerCase();
    const hljsMap = { react: 'javascript', nodejs: 'javascript', flutter: 'dart' };
    const langClass = hljsMap[rawTech] || rawTech;

    // 1. Learning Objectives
    const objectivesList = Array.isArray(mod.objectives) ? mod.objectives : [];
    const objectivesHtml = objectivesList.length > 0
      ? `
        <section class="card" id="sec-objectives">
          <h2 style="margin:0 0 0.6rem;font-size:1.02rem;">Learning Objectives</h2>
          <ul style="margin:0;padding-left:1.15rem;font-size:0.88rem;color:var(--text-secondary);">
            ${objectivesList.map((obj) => `<li style="margin-bottom:0.3rem;">${CodePathApp.escapeHtml(obj)}</li>`).join('')}
          </ul>
        </section>
      `
      : '';

    // 2. Detailed Lesson Sections (or fallback to legacy `mod.lesson`)
    let lessonSectionsHtml = '';
    if (Array.isArray(mod.sections) && mod.sections.length > 0) {
      const blocks = mod.sections
        .map((sec) => {
          const mistakesHtml = Array.isArray(sec.mistakes) && sec.mistakes.length > 0
            ? `<div class="callout-box mistakes"><strong>Common Mistakes</strong><ul>${sec.mistakes.map((m) => `<li>${formatProse(m).replace(/^<p>|<\/p>$/g, '')}</li>`).join('')}</ul></div>`
            : '';
          const tipsHtml = Array.isArray(sec.tips) && sec.tips.length > 0
            ? `<div class="callout-box tips"><strong>Best Practices</strong><ul>${sec.tips.map((t) => `<li>${formatProse(t).replace(/^<p>|<\/p>$/g, '')}</li>`).join('')}</ul></div>`
            : '';
          return `
            <div style="margin-bottom:1.1rem;padding-bottom:0.9rem;border-bottom:1px solid var(--border);">
              <h3 style="margin:0 0 0.45rem;font-size:0.98rem;">${CodePathApp.escapeHtml(sec.heading)}</h3>
              <div class="prose">${formatProse(sec.content)}</div>
              ${mistakesHtml}
              ${tipsHtml}
            </div>
          `;
        })
        .join('');

      const takeawayPoints = mod.sections.flatMap((s) => (Array.isArray(s.tips) ? s.tips.slice(0, 1) : []));
      const keyTakeawaysHtml = takeawayPoints.length > 0
        ? `<div class="callout-box"><strong>Key Takeaways</strong><ul>${takeawayPoints.map((k) => `<li>${formatProse(k).replace(/^<p>|<\/p>$/g, '')}</li>`).join('')}</ul></div>`
        : '';

      lessonSectionsHtml = `
        <section class="card" id="sec-lesson">
          <h2 style="margin:0 0 0.75rem;font-size:1.05rem;">Lesson Breakdown</h2>
          ${blocks}
          ${keyTakeawaysHtml}
        </section>
      `;
    } else {
      lessonSectionsHtml = `
        <section class="card" id="sec-lesson">
          <h2 style="margin:0 0 0.65rem;font-size:1.05rem;">Lesson</h2>
          <div class="prose">${formatProse(mod.lesson)}</div>
        </section>
      `;
    }

    // 3. Code Examples with Copy + Expected Output
    const examplesHtml = (mod.examples || [])
      .map(
        (ex, idx) => `
        <div class="code-card">
          <div class="code-card-head">
            <span>${CodePathApp.escapeHtml(ex.title || `Example ${idx + 1}`)}</span>
            <button type="button" class="btn btn-secondary btn-sm copy-code-btn" data-copy-idx="${idx}">Copy</button>
          </div>
          <pre><code class="language-${CodePathApp.escapeHtml(langClass)}">${CodePathApp.escapeHtml(ex.code)}</code></pre>
          ${ex.output ? `<div class="code-output"><strong>Output:</strong><br>${CodePathApp.escapeHtml(ex.output).replace(/\n/g, '<br>')}</div>` : ''}
          ${ex.explanation ? `<div class="code-explain">${formatProse(ex.explanation)}</div>` : ''}
        </div>
      `
      )
      .join('');

    // 4. Exercises (difficulty badge + hint + solution)
    const exercisesHtml = (mod.exercises || [])
      .map((ex, idx) => {
        const diff = (ex.difficulty || 'easy').toLowerCase();
        const diffBadge = diff === 'hard' ? 'badge-pink' : diff === 'medium' ? 'badge-orange' : 'badge-green';
        return `
          <div class="exercise-item">
            <div style="display:flex;justify-content:space-between;align-items:center;gap:0.4rem;margin-bottom:0.4rem;">
              <span style="font-weight:700;font-size:0.84rem;">Exercise ${idx + 1}</span>
              <span class="badge ${diffBadge}">${CodePathApp.escapeHtml(diff)}</span>
            </div>
            <div style="font-size:0.88rem;margin-bottom:0.6rem;">${CodePathApp.escapeHtml(ex.question)}</div>
            <div class="btn-row">
              <button type="button" class="btn btn-secondary btn-sm toggle-hint-btn" data-ex="${idx}">Show hint</button>
              <button type="button" class="btn btn-secondary btn-sm toggle-sol-btn" data-ex="${idx}">Show solution</button>
            </div>
            <div class="exercise-reveal" id="hint-box-${idx}" hidden>
              <strong>Hint:</strong> ${CodePathApp.escapeHtml(ex.hint)}
            </div>
            <div class="exercise-reveal" id="sol-box-${idx}" hidden>
              <strong>Solution:</strong>
              <pre><code class="language-${CodePathApp.escapeHtml(langClass)}">${CodePathApp.escapeHtml(ex.solution)}</code></pre>
            </div>
          </div>
        `;
      })
      .join('');

    // 5. Mini Challenge
    const challengeHtml = mod.challenge
      ? `
        <section class="card" id="sec-challenge" style="border-color:var(--accent-border);">
          <span class="badge badge-pink">Mini Challenge</span>
          <h2 style="margin:0.4rem 0 0.45rem;font-size:1.05rem;">${CodePathApp.escapeHtml(mod.challenge.title)}</h2>
          <div class="prose">${formatProse(mod.challenge.description)}</div>
          <div style="margin-top:0.75rem;">
            <button type="button" class="btn btn-secondary btn-sm" id="toggle-challenge-sol">Show solution</button>
          </div>
          <div class="exercise-reveal" id="challenge-sol-box" hidden>
            <pre><code class="language-${CodePathApp.escapeHtml(langClass)}">${CodePathApp.escapeHtml(mod.challenge.solution)}</code></pre>
          </div>
        </section>
      `
      : '';

    // 6. Quiz (with explanations & instant feedback)
    const quizList = mod.quiz || [];
    const answeredCount = Object.keys(savedQuiz.answers || {}).length;
    const quizHtml = quizList
      .map((item, qIdx) => {
        const chosen = savedQuiz.answers ? savedQuiz.answers[qIdx] : undefined;
        const isAnswered = chosen !== undefined;
        const isCorrect = isAnswered && chosen === item.answer;

        const optionsHtml = (item.options || [])
          .map((opt, oIdx) => {
            let cls = 'quiz-opt-btn';
            if (isAnswered) {
              if (oIdx === item.answer) cls += ' correct';
              else if (oIdx === chosen) cls += ' wrong';
            }
            return `<button type="button" class="${cls}" data-q="${qIdx}" data-opt="${oIdx}" ${isAnswered ? 'disabled' : ''}>${CodePathApp.escapeHtml(opt)}</button>`;
          })
          .join('');

        const explainText = item.explanation ? ` ${CodePathApp.escapeHtml(item.explanation)}` : '';
        const feedbackHtml = isAnswered
          ? `<div style="margin-top:0.5rem;font-size:0.8rem;font-weight:600;color:${isCorrect ? 'var(--cat-green)' : 'var(--danger)'}">${isCorrect ? '✓ Correct!' : `✗ Correct answer: "${CodePathApp.escapeHtml(item.options[item.answer])}".`}${explainText}</div>`
          : '';

        return `
          <div class="quiz-card">
            <div style="font-weight:700;font-size:0.88rem;">Q${qIdx + 1}. ${CodePathApp.escapeHtml(item.q)}</div>
            ${optionsHtml}
            ${feedbackHtml}
          </div>
        `;
      })
      .join('');

    // 7. Cheat-sheet Card
    const cheatsheetList = Array.isArray(mod.cheatsheet) ? mod.cheatsheet : [];
    const cheatsheetHtml = cheatsheetList.length > 0
      ? `
        <section class="card" id="sec-cheatsheet">
          <h2 style="margin:0 0 0.6rem;font-size:1.05rem;">Quick Cheat Sheet</h2>
          <ul style="margin:0;padding-left:1.15rem;font-size:0.85rem;color:var(--text-secondary);">
            ${cheatsheetList.map((c) => `<li style="margin-bottom:0.35rem;">${formatProse(c).replace(/^<p>|<\/p>$/g, '')}</li>`).join('')}
          </ul>
        </section>
      `
      : '';

    const jumpChips = [
      objectivesList.length ? { id: 'sec-objectives', label: 'Objectives' } : null,
      { id: 'sec-lesson', label: 'Lesson' },
      { id: 'sec-examples', label: 'Examples' },
      { id: 'sec-exercises', label: 'Exercises' },
      mod.challenge ? { id: 'sec-challenge', label: 'Challenge' } : null,
      { id: 'sec-quiz', label: 'Quiz' },
      cheatsheetList.length ? { id: 'sec-cheatsheet', label: 'Cheatsheet' } : null
    ].filter(Boolean);

    container.innerHTML = `
      <div class="page-enter">
        <div style="display:flex;justify-content:space-between;align-items:center;gap:0.5rem;margin-bottom:0.65rem;">
          <button type="button" class="btn btn-secondary btn-sm" id="mod-back-plan">← Back</button>
          <span class="badge ${isCompleted ? 'badge-green' : 'badge-accent'}">${isCompleted ? '✓ Completed' : `~${mod.hours}h`}</span>
        </div>

        <h1 style="margin:0 0 0.65rem;font-size:1.35rem;">${CodePathApp.escapeHtml(mod.title)}</h1>

        <!-- Section Jump Menu -->
        <div class="jump-menu">
          ${jumpChips.map((j) => `<button type="button" class="jump-chip" data-jump="${j.id}">${j.label}</button>`).join('')}
        </div>

        ${objectivesHtml}
        ${lessonSectionsHtml}

        <section class="card" id="sec-examples">
          <h2 style="margin:0 0 0.75rem;font-size:1.05rem;">Code Examples</h2>
          ${examplesHtml}
        </section>

        <section class="card" id="sec-exercises">
          <h2 style="margin:0 0 0.75rem;font-size:1.05rem;">Practice Exercises</h2>
          ${exercisesHtml}
        </section>

        ${challengeHtml}

        <section class="card" id="sec-quiz">
          <div style="display:flex;justify-content:space-between;align-items:center;gap:0.5rem;margin-bottom:0.75rem;">
            <h2 style="margin:0;font-size:1.05rem;">Quiz (${quizList.length} Qs)</h2>
            <div class="btn-row">
              <span class="badge badge-accent">${savedQuiz.score || 0}/${quizList.length}</span>
              ${answeredCount > 0 ? '<button type="button" class="btn btn-secondary btn-sm" id="quiz-retake-btn">Retake</button>' : ''}
            </div>
          </div>
          ${quizHtml}
        </section>

        ${cheatsheetHtml}

        <div class="card">
          <button type="button" class="btn ${isCompleted ? 'btn-success' : 'btn-primary'} btn-full" id="mod-mark-complete">
            ${isCompleted ? '✓ Module Completed' : 'Mark module complete 🎉'}
          </button>
          <div class="btn-row" style="margin-top:0.65rem;justify-content:space-between;">
            ${prevMod ? `<button type="button" class="btn btn-secondary btn-sm" id="mod-prev-btn">← Previous</button>` : '<span></span>'}
            ${nextMod ? `<button type="button" class="btn btn-secondary btn-sm" id="mod-next-btn">Next →</button>` : ''}
          </div>
        </div>
      </div>
    `;

    if (window.hljs) {
      container.querySelectorAll('pre code').forEach((block) => window.hljs.highlightElement(block));
    }
    handleReadingScroll();

    // Jump Menu Smooth Scroll
    container.querySelectorAll('[data-jump]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const el = document.getElementById(btn.dataset.jump);
        if (el) el.scrollIntoView({ behavior: 'smooth', block: 'start' });
      });
    });

    document.getElementById('mod-back-plan')?.addEventListener('click', () => {
      ui.view = 'dashboard';
      CodePathApp.setReadingProgressVisible(false);
      render(container);
    });

    document.getElementById('mod-prev-btn')?.addEventListener('click', () => {
      ui.activeModuleId = prevMod.id;
      window.scrollTo({ top: 0, behavior: 'smooth' });
      render(container);
    });

    document.getElementById('mod-next-btn')?.addEventListener('click', () => {
      ui.activeModuleId = nextMod.id;
      window.scrollTo({ top: 0, behavior: 'smooth' });
      render(container);
    });

    container.querySelectorAll('.copy-code-btn').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const idx = Number(btn.dataset.copyIdx);
        const codeText = mod.examples[idx]?.code || '';
        try {
          await navigator.clipboard.writeText(codeText);
          btn.textContent = 'Copied!';
          setTimeout(() => { btn.textContent = 'Copy'; }, 1400);
        } catch {
          CodePathApp.showToast('Copy failed.');
        }
      });
    });

    container.querySelectorAll('.toggle-hint-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const box = document.getElementById(`hint-box-${btn.dataset.ex}`);
        if (!box) return;
        box.hidden = !box.hidden;
        btn.textContent = box.hidden ? 'Show hint' : 'Hide hint';
      });
    });

    container.querySelectorAll('.toggle-sol-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const box = document.getElementById(`sol-box-${btn.dataset.ex}`);
        if (!box) return;
        box.hidden = !box.hidden;
        btn.textContent = box.hidden ? 'Show solution' : 'Hide solution';
      });
    });

    document.getElementById('toggle-challenge-sol')?.addEventListener('click', (e) => {
      const box = document.getElementById('challenge-sol-box');
      if (!box) return;
      box.hidden = !box.hidden;
      e.target.textContent = box.hidden ? 'Show solution' : 'Hide solution';
    });

    container.querySelectorAll('.quiz-opt-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const qIdx = Number(btn.dataset.q);
        const oIdx = Number(btn.dataset.opt);
        const latestPlan = CodePathStorage.getLearnState();
        if (!latestPlan) return;
        latestPlan.quizScores = latestPlan.quizScores || {};
        const entry = latestPlan.quizScores[mod.id] || { answers: {}, score: 0 };
        entry.answers[qIdx] = oIdx;

        let score = 0;
        quizList.forEach((qItem, idx) => {
          if (entry.answers[idx] === qItem.answer) score += 1;
        });
        entry.score = score;
        latestPlan.quizScores[mod.id] = entry;
        CodePathStorage.saveLearnState(latestPlan);
        render(container);
      });
    });

    document.getElementById('quiz-retake-btn')?.addEventListener('click', () => {
      const latestPlan = CodePathStorage.getLearnState();
      if (!latestPlan) return;
      if (latestPlan.quizScores) delete latestPlan.quizScores[mod.id];
      CodePathStorage.saveLearnState(latestPlan);
      render(container);
    });

    document.getElementById('mod-mark-complete')?.addEventListener('click', () => markModuleComplete(mod.id));
  }

  /**
   * Render Learn Dashboard (Horizontal Date Strip + Vertical Timeline + BREAK + Modules tab).
   */
  async function renderDashboard(container, plan) {
    CodePathApp.setReadingProgressVisible(false);
    const currentDay = CodePathApp.getElapsedDayNumber(plan.startDate);
    const displayDay = Math.min(currentDay, plan.config.deadline);

    const allTasks = plan.schedule.flatMap((d) => d.tasks);
    const doneTasks = allTasks.filter((t) => t.completed).length;
    const pct = allTasks.length > 0 ? Math.round((doneTasks / allTasks.length) * 100) : 0;
    const streak = CodePathApp.computeStreak(plan.activityDates);

    const overdueCount = plan.schedule
      .filter((d) => d.day < currentDay)
      .reduce((sum, d) => sum + d.tasks.filter((t) => !t.completed).length, 0);

    const behindBannerHtml =
      overdueCount > 0
        ? `
        <div class="banner banner-warning">
          <div><strong>You are behind</strong> (${overdueCount} overdue)</div>
          <button type="button" class="btn btn-warning btn-sm" id="learn-reschedule-btn">Reschedule</button>
        </div>
      `
        : '';

    if (ui.selectedDay === null || !plan.schedule.some((d) => d.day === ui.selectedDay)) {
      const nextActive = plan.schedule.find((d) => d.day >= displayDay) || plan.schedule[0];
      ui.selectedDay = nextActive ? nextActive.day : 1;
    }

    const renderTaskCard = (t, timeLabel, showBreakBefore) => {
      const type = t.taskType || 'lesson';
      const checkSvg = t.completed
        ? '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="20 6 9 17 4 12"></polyline></svg>'
        : '';
      return `
        ${showBreakBefore ? '<div class="break-divider">BREAK</div>' : ''}
        <div class="timeline-item">
          <div class="timeline-time">${timeLabel}</div>
          <div class="timeline-card type-${CodePathApp.escapeHtml(type)} ${t.completed ? 'done' : ''} pressable">
            <div class="timeline-top">
              <div style="min-width:0;">
                <div class="timeline-dot-row">
                  <span class="type-dot dot-${CodePathApp.escapeHtml(type)}"></span>
                  <span>${CodePathApp.escapeHtml(t.kind || type)} • ~${t.hours}h</span>
                </div>
                <div class="task-title" style="margin-top:0.25rem;">${CodePathApp.escapeHtml(t.title)}</div>
              </div>
              <button type="button" class="check-btn learn-task-cb ${t.completed ? 'checked' : ''}" data-task-id="${CodePathApp.escapeHtml(t.id)}" aria-label="Toggle task">${checkSvg}</button>
            </div>
            <div>
              <button type="button" class="btn btn-secondary btn-sm open-module-btn" data-module-id="${CodePathApp.escapeHtml(t.moduleId)}">Open Lesson →</button>
            </div>
          </div>
        </div>
      `;
    };

    let tabBodyHtml = '';
    if (ui.activeTab === 'modules') {
      const completedSet = new Set(plan.completedModuleIds || []);
      tabBodyHtml = (plan.modulesSnapshot || [])
        .map((m, idx) => {
          const done = completedSet.has(m.id);
          return `
            <div class="card" style="display:flex;justify-content:space-between;align-items:center;gap:0.65rem;padding:0.9rem 1rem;">
              <div style="min-width:0;">
                <div style="font-size:0.72rem;font-weight:700;color:var(--text-muted);">MODULE ${idx + 1} • ${m.hours}h</div>
                <div style="font-weight:700;font-size:0.92rem;">${CodePathApp.escapeHtml(m.title)}</div>
              </div>
              <button type="button" class="btn ${done ? 'btn-success' : 'btn-secondary'} btn-sm open-module-btn" data-module-id="${CodePathApp.escapeHtml(m.id)}">
                ${done ? '✓ Done' : 'Open →'}
              </button>
            </div>
          `;
        })
        .join('');
    } else if (ui.activeTab === 'all') {
      tabBodyHtml = plan.schedule
        .map((dayObj) => `
          <div style="margin-bottom:1.1rem;">
            <div style="font-weight:700;font-size:0.86rem;margin-bottom:0.45rem;color:var(--text-secondary);">Day ${dayObj.day}</div>
            <div class="timeline">
              ${dayObj.tasks.map((t, idx) => renderTaskCard(t, t.timeSlot || `${String(9 + idx * 2).padStart(2, '0')}:00`, idx === 1)).join('')}
            </div>
          </div>
        `)
        .join('');
    } else {
      const dateStripHtml = `
        <div class="date-strip">
          ${plan.schedule
            .map((d) => {
              const allDone = d.tasks.length > 0 && d.tasks.every((t) => t.completed);
              return `
                <button type="button" class="date-pill ${d.day === ui.selectedDay ? 'selected' : ''}" data-learn-day="${d.day}">
                  <span class="date-pill-sub">DAY</span>
                  <span class="date-pill-num">${d.day}</span>
                  ${allDone ? '<span class="date-pill-dot"></span>' : ''}
                </button>
              `;
            })
            .join('')}
        </div>
      `;

      const selectedDayObj = plan.schedule.find((d) => d.day === ui.selectedDay);
      tabBodyHtml = selectedDayObj
        ? `
          ${dateStripHtml}
          <div class="timeline">
            ${selectedDayObj.tasks.map((t, idx) => renderTaskCard(t, t.timeSlot || `${String(9 + idx * 2).padStart(2, '0')}:00`, idx === 1)).join('')}
          </div>
        `
        : `${dateStripHtml}<div class="card"><p>No tasks for this day.</p></div>`;
    }

    container.innerHTML = `
      <div class="page-enter">
        <div class="greeting-row">
          <div class="greeting-text">
            <h1>${CodePathApp.escapeHtml(plan.config.technologyName)}</h1>
            <p>${CodePathApp.escapeHtml(plan.config.level)} • 🔥 ${streak}d streak</p>
          </div>
          <button type="button" class="btn btn-danger-outline btn-sm" id="learn-reset-btn">Reset</button>
        </div>

        ${behindBannerHtml}

        <div class="card" style="margin-bottom:0.9rem;">
          <div class="progress-wrap">
            <div class="progress-header">
              <span>Day ${displayDay}/${plan.config.deadline} • ${doneTasks}/${allTasks.length} tasks</span>
              <span>${pct}%</span>
            </div>
            <div class="progress-bar">
              <div class="progress-fill" style="width:${pct}%"></div>
            </div>
          </div>
        </div>

        <div class="seg-tabs">
          <button type="button" class="seg-btn ${ui.activeTab === 'daily' ? 'active' : ''}" data-learn-tab="daily">Daily Tasks</button>
          <button type="button" class="seg-btn ${ui.activeTab === 'all' ? 'active' : ''}" data-learn-tab="all">Timeline</button>
          <button type="button" class="seg-btn ${ui.activeTab === 'modules' ? 'active' : ''}" data-learn-tab="modules">Modules (${(plan.modulesSnapshot || []).length})</button>
        </div>

        ${tabBodyHtml}
      </div>
    `;

    document.getElementById('learn-reset-btn')?.addEventListener('click', () => {
      if (window.confirm('Reset your Learn Track plan and progress? CP Track stays untouched.')) {
        CodePathStorage.clearLearnState();
        ui.view = 'dashboard';
        ui.wizardStep = 1;
        ui.activeModuleId = null;
        CodePathApp.showToast('Learn Track reset');
        CodePathApp.render();
      }
    });

    document.getElementById('learn-reschedule-btn')?.addEventListener('click', rescheduleRemaining);

    container.querySelectorAll('[data-learn-tab]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.activeTab = btn.dataset.learnTab;
        render(container);
      });
    });

    container.querySelectorAll('[data-learn-day]').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.selectedDay = Number(btn.dataset.learnDay);
        render(container);
      });
    });

    container.querySelectorAll('.learn-task-cb').forEach((btn) => {
      btn.addEventListener('click', () => toggleTask(btn.dataset.taskId));
    });

    container.querySelectorAll('.open-module-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        ui.view = 'module';
        ui.activeModuleId = btn.dataset.moduleId;
        window.scrollTo({ top: 0, behavior: 'smooth' });
        render(container);
      });
    });
  }

  async function render(container) {
    if (!container) return;
    const plan = CodePathStorage.getLearnState();

    if (!plan || !plan.config || !Array.isArray(plan.schedule)) {
      await renderSetupWizard(container);
      return;
    }

    if (ui.view === 'module' && ui.activeModuleId) {
      await renderModulePage(container, plan, ui.activeModuleId);
    } else {
      ui.view = 'dashboard';
      await renderDashboard(container, plan);
    }
  }

  return {
    render
  };
})();
