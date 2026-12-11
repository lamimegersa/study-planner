# Study Planner (Flutter)

A responsive, soft-UI (neumorphic + glassmorphic) Flutter Study Planner app with built-in multi-language coding curricula, quizzes, progress analytics, an independent Competitive Programming track, and an optional Python + LlamaIndex RAG Study Assistant.

---

## Features

- **Unlimited Independent Study Plans**: Create and track multiple plans concurrently (for example, *Python Beginner 30d* + *Java Intermediate 60d*). Pause, resume, rename, switch, or delete any plan cleanly.
- **Built-In Offline Lessons & Quizzes**: Ready languages (`Python`, `Java`, `JavaScript`, `Dart`, `PHP`, `React`, `Node.js`, `Flutter`) ship with full Beginner, Intermediate, and Advanced modules stored locally in `assets/data/learn/` (objectives, detailed sections, tips, common mistakes, syntax-highlighted examples with outputs & copy button, interactive practice exercises, mini challenges, cheatsheets, and quizzes).
- **Coming Soon Languages Safely Disabled**: `TypeScript`, `C`, `C++`, `C#`, `Go`, and `Kotlin` appear as `"Coming soon"` cards in Create Plan and cannot be selected.
- **Behind-Schedule Rescheduling**: Automatically detects missed days and redistributes uncompleted modules evenly over remaining days.
- **Independent Competitive Programming Track**: Dedicated Codeforces & LeetCode workspace (`assets/data/cp/topics.json`) across `Beginner`, `Intermediate`, and `Advanced` problems organized by topic (Arrays, Strings, Hashing, Sorting, Two Pointers, Recursion, Stacks & Queues, Binary Search, Trees, Graphs, Dynamic Programming) with clickable problem links.
- **Soft UI + Light/Dark Themes + Responsive Layouts**:
  - **Phone (`< 600px`)**: Bottom `NavigationBar` + single column
  - **Tablet (`600–1024px`)**: `NavigationRail` + 2-column grids
  - **Desktop (`> 1024px`)**: Persistent sidebar + master-detail plan inspector + `1280px` max content cap
- **Local Persistence & State**: `Hive` (`hive_flutter`) + `Riverpod` (`flutter_riverpod`).
- **Optional Study Assistant (AI RAG + Plan Agent)**: Built behind `AiAssistantService`. Queries the optional Python FastAPI + LlamaIndex backend (`backend/main.py`) when enabled and falls back seamlessly to local offline TF-IDF/keyword RAG + deterministic plan rescheduling (`"I missed 3 days, reschedule"`).

---

## Running the Flutter App

### Prerequisites
- Flutter SDK `3.44.x` (Dart `3.12+`)

### Commands
```bash
cd study_planner
flutter pub get
flutter analyze
flutter test
flutter run -d chrome      # Web (tested)
# or: flutter run -d android / windows
```

---

## Optional Python RAG Backend

The app works **100% offline** without running the backend. To enable LlamaIndex/Ollama RAG:

```bash
cd study_planner/backend
python -m venv .venv
.venv\Scripts\activate      # or source .venv/bin/activate
pip install -r requirements.txt

# Optional: enable local Ollama embeddings & generation
# set ENABLE_OLLAMA_RAG=true
uvicorn main:app --reload --port 8000
```

Then open **Settings -> Optional AI Study Assistant Backend** inside the app and toggle **Prefer Remote Python RAG Backend** on (`http://localhost:8000`).

---

## Architecture

```
lib/
├── core/
│   ├── constants/       # Breakpoints, Hive box names, timings
│   ├── state/           # Riverpod NotifierProviders (Plans, CP, Settings, Activity)
│   ├── theme/           # Light/Dark Material 3 + SoftColors ThemeExtension
│   └── utils/           # Streak/date helpers, syntax highlighter
├── data/
│   ├── engine/          # PlanEngine (30/60/90 scheduling, behind-day reschedule, CP engine)
│   ├── models/          # StudyPlan, LessonModule, CpPlan, AssistantMessage
│   └── repositories/    # StorageRepository (Hive) + ContentRepository (JSON + local RAG)
├── shared/widgets/      # SoftCard, SoftButton, ProgressRing, GlassPanel, AnimatedSoftCheckbox, ResponsiveScaffold
├── features/            # onboarding, home, plans, create_plan, lessons, quiz, competitive, stats, settings, assistant
├── app_shell.dart
└── main.dart
```

---

## Assumptions Made

1. **Workspace Subdirectory**: Created inside `study_planner/` so the pre-existing static web workspace at repository root remains intact.
2. **Scope of Languages**: Per instructions, all 8 Ready languages (`Python`, `Java`, `JavaScript`, `Dart`, `PHP`, `React`, `Node.js`, `Flutter`) reuse their verified local JSON curricula; `TypeScript`, `C`, `C++`, `C#`, `Go`, and `Kotlin` remain `"Coming soon"` and non-selectable.
3. **CP Multi-Level Problem Bank**: Extended `assets/data/cp/topics.json` with intermediate and advanced Codeforces/LeetCode problems alongside beginner sets so all three CP difficulty levels generate balanced schedules.
4. **Cross-Platform Persistence**: Used `hive_flutter` storing JSON documents in `sp_settings`, `sp_plans`, `sp_cp_plans`, and `sp_activity` boxes for clean compatibility across Web (`IndexedDB`), Android, and Desktop without platform-specific `dart:io` filesystem assumptions.
5. **AI Layer Fallback**: Because Ollama/LLM endpoints may not be running locally, `HybridAiAssistantService` defaults gracefully to local offline RAG + rule-based plan agent execution with zero setup required.
