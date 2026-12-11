/**
 * CodePath Storage Layer
 * ----------------------
 * Keeps Learn Track ("codepath_learn") and CP Track ("codepath_cp")
 * completely independent in localStorage, plus UI theme ("codepath_theme")
 * and greeting profile ("codepath_profile").
 *
 * Includes automatic schema migration for previously saved v1 localStorage data.
 */

const CodePathStorage = (() => {
  const KEYS = {
    LEARN: 'codepath_learn',
    CP: 'codepath_cp',
    DSA: 'codepath_dsa',
    THEME: 'codepath_theme',
    APPEARANCE: 'codepath_appearance',
    PROFILE: 'codepath_profile'
  };

  function safeRead(key) {
    try {
      const raw = window.localStorage.getItem(key);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      return parsed && typeof parsed === 'object' ? parsed : null;
    } catch (err) {
      console.warn(`[CodePathStorage] Failed to read "${key}":`, err);
      return null;
    }
  }

  function safeWrite(key, data) {
    try {
      window.localStorage.setItem(key, JSON.stringify(data));
      return true;
    } catch (err) {
      console.warn(`[CodePathStorage] Failed to write "${key}":`, err);
      return false;
    }
  }

  function safeRemove(key) {
    try {
      window.localStorage.removeItem(key);
      return true;
    } catch (err) {
      console.warn(`[CodePathStorage] Failed to remove "${key}":`, err);
      return false;
    }
  }

  /**
   * Normalize legacy v1 Learn task kinds to v2 timeline categories:
   * lesson | practice | quiz | project
   */
  function normalizeTaskType(kind) {
    const k = String(kind || '').toLowerCase();
    if (k.includes('project')) return 'project';
    if (k.includes('quiz')) return 'quiz';
    if (k.includes('practice') || k.includes('exercise')) return 'practice';
    return 'lesson';
  }

  /**
   * Migrate v1 "codepath_learn" data cleanly so existing progress never breaks.
   */
  function migrateLearnState(raw) {
    if (!raw || !raw.config || !Array.isArray(raw.schedule)) return null;
    const migrated = { ...raw };
    let changed = false;

    if (!Array.isArray(migrated.completedModuleIds)) {
      migrated.completedModuleIds = [];
      changed = true;
    }
    if (!Array.isArray(migrated.activityDates)) {
      migrated.activityDates = [];
      changed = true;
    }
    if (!migrated.quizScores || typeof migrated.quizScores !== 'object') {
      migrated.quizScores = {};
      changed = true;
    }
    if (!Array.isArray(migrated.modulesSnapshot)) {
      migrated.modulesSnapshot = [];
      changed = true;
    }

    migrated.schedule = migrated.schedule.map((dayObj) => {
      const tasks = Array.isArray(dayObj.tasks)
        ? dayObj.tasks.map((t, idx) => {
            const taskType = t.taskType || normalizeTaskType(t.kind);
            if (!t.taskType) changed = true;
            return {
              ...t,
              taskType,
              timeSlot: t.timeSlot || `${String(9 + idx * 2).padStart(2, '0')}:00`,
              completed: Boolean(t.completed)
            };
          })
        : [];
      return { ...dayObj, tasks };
    });

    if ((migrated.version || 1) < 2) {
      migrated.version = 2;
      changed = true;
    }

    if (changed) {
      safeWrite(KEYS.LEARN, migrated);
    }
    return migrated;
  }

  /**
   * Migrate v1 "codepath_cp" data cleanly so existing progress never breaks.
   */
  function migrateCPState(raw) {
    if (!raw || !raw.config || !Array.isArray(raw.schedule)) return null;
    const migrated = { ...raw };
    let changed = false;

    if (!Array.isArray(migrated.solvedProblemIds)) {
      migrated.solvedProblemIds = [];
      changed = true;
    }
    if (!Array.isArray(migrated.activityDates)) {
      migrated.activityDates = [];
      changed = true;
    }
    if (!Array.isArray(migrated.topics)) {
      migrated.topics = [];
      changed = true;
    }
    if (!migrated.mockContest) {
      migrated.mockContest = {
        scheduledDay: Math.max(1, (migrated.config.deadline || 30) - 3),
        lastWeekStart: Math.max(2, (migrated.config.deadline || 30) - 6),
        problems: [],
        durationSeconds: 5400,
        remainingSeconds: 5400,
        running: false,
        lastTickAt: null,
        completed: false
      };
      changed = true;
    }

    if ((migrated.version || 1) < 2) {
      migrated.version = 2;
      changed = true;
    }

    if (changed) {
      safeWrite(KEYS.CP, migrated);
    }
    return migrated;
  }

  // ---- Learn Track ("codepath_learn") ----
  function getLearnState() {
    return migrateLearnState(safeRead(KEYS.LEARN));
  }

  function saveLearnState(state) {
    return safeWrite(KEYS.LEARN, state);
  }

  function clearLearnState() {
    return safeRemove(KEYS.LEARN);
  }

  // ---- CP Track ("codepath_cp") ----
  function getCPState() {
    return migrateCPState(safeRead(KEYS.CP));
  }

  function saveCPState(state) {
    return safeWrite(KEYS.CP, state);
  }

  function clearCPState() {
    return safeRemove(KEYS.CP);
  }

  const VALID_THEMES = new Set([
    'light', 'dark', 'amoled', 'midnight', 'forest', 'ocean',
    'sunset', 'rose', 'lavender', 'coffee', 'solarized', 'nord'
  ]);

  // ---- Theme & Appearance ("codepath_theme" + "codepath_appearance") ----
  function getSystemPreferredTheme() {
    try {
      if (window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches) {
        return 'dark';
      }
    } catch {
      // Ignore matchMedia absence in non-browser harnesses
    }
    return 'light';
  }

  function getTheme() {
    try {
      const saved = window.localStorage.getItem(KEYS.THEME);
      if (saved && VALID_THEMES.has(saved)) return saved;
      return getSystemPreferredTheme();
    } catch {
      return 'light';
    }
  }

  function saveTheme(theme) {
    try {
      if (VALID_THEMES.has(theme)) {
        window.localStorage.setItem(KEYS.THEME, theme);
      }
    } catch {
      // Ignore storage errors
    }
  }

  function getAppearance() {
    const raw = safeRead(KEYS.APPEARANCE) || {};
    const theme = raw.theme && VALID_THEMES.has(raw.theme) ? raw.theme : getTheme();
    return {
      theme,
      uiFont: raw.uiFont || 'Inter',
      codeFont: raw.codeFont || 'JetBrains Mono',
      fontSize: raw.fontSize || 'medium' // small | medium | large | xlarge
    };
  }

  function saveAppearance(prefs) {
    if (prefs && prefs.theme) saveTheme(prefs.theme);
    return safeWrite(KEYS.APPEARANCE, prefs);
  }

  // ---- CP DSA Library Progress ("codepath_dsa") ----
  function getDSAState() {
    const raw = safeRead(KEYS.DSA);
    if (!raw) {
      return { completedTopicIds: [], solvedProblemIds: [], quizScores: {} };
    }
    return {
      completedTopicIds: Array.isArray(raw.completedTopicIds) ? raw.completedTopicIds : [],
      solvedProblemIds: Array.isArray(raw.solvedProblemIds) ? raw.solvedProblemIds : [],
      quizScores: raw.quizScores && typeof raw.quizScores === 'object' ? raw.quizScores : {}
    };
  }

  function saveDSAState(state) {
    return safeWrite(KEYS.DSA, state);
  }

  function clearDSAState() {
    return safeRemove(KEYS.DSA);
  }

  // ---- User Profile ("codepath_profile") ----
  function getProfile() {
    return safeRead(KEYS.PROFILE);
  }

  function saveProfile(profile) {
    return safeWrite(KEYS.PROFILE, profile);
  }

  return {
    KEYS,
    getLearnState,
    saveLearnState,
    clearLearnState,
    getCPState,
    saveCPState,
    clearCPState,
    getDSAState,
    saveDSAState,
    clearDSAState,
    getTheme,
    saveTheme,
    getAppearance,
    saveAppearance,
    getProfile,
    saveProfile
  };
})();
