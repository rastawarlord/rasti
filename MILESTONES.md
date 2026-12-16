# Rasti — Phase 1 Development Milestones (`MILESTONES.md`)

**Target Platform:** Universal iOS & iPadOS (`iOS 17.0+`)  
**Tech Stack:** Swift 5.10 / Swift 6, SwiftUI, SwiftData, CloudKit, Swift Testing (Zero Third-Party Dependencies)  
**Repository:** `rasti` (Local Git + GitHub)

---

## Milestone 1: Xcode Foundation, GitHub Setup & CloudKit-Safe Data Layer
**Goal:** Establish a compiling universal Xcode project synced to GitHub with a schema-safe SwiftData model layer ready for private iCloud sync.

### Tasks
- [ ] Create a new universal iOS/iPadOS Xcode project (`Rasti`, deployment target `iOS 17.0`).
- [ ] Enable **iCloud** capability with **CloudKit** container (`iCloud.<your-bundle-id>.rasti`) and Background Modes (`Remote notifications`).
- [ ] Add Swift-focused `.gitignore`, `README.md`, and `MILESTONES.md`, then initialize local Git and push to GitHub (`rasti`).
- [ ] Implement CloudKit-compliant SwiftData `@Model` classes (all attributes optional or defaulted, all relationships optional, zero `@Attribute(.unique)` constraints):
  - `Deck` (name, summary, custom theme token/hex palette, icon symbol, timestamps, optional `[Flashcard]` relationship)
  - `Flashcard` (card type enum: `basic`, `reversible`, `cloze`, `multipleChoice`, `matching`; front/back/cloze text, custom distractors, hint, notes, tags)
  - `CardScheduleState` (tracks independent due dates, intervals, ease factors, repetitions, and lapses per direction/cloze index)
  - `ReviewLog` (immutable history of every review rating, response duration, review mode used, and timestamp)
  - `UserPreferences` (default Dark Mode toggle, unrestricted daily limits, SM-2 tuning parameters, default review style, swipe mapping, haptics)
- [ ] Configure `ModelContainer` with private CloudKit sync and graceful local-only fallback when signed out of iCloud.

### Testable Build Gate
- App compiles cleanly for both iPhone and iPad simulators with zero warnings.
- Unit tests (`Swift Testing`) verify model creation, cascade deletion safety, and CloudKit schema rules.
- **Git Checkpoint:** `git commit -m "Milestone 1: Xcode setup, CloudKit-safe SwiftData models, and ModelContainer"`

---

## Milestone 2: Core Engines (SM-2 Scheduler, Cloze Parser & Quiz Generator)
**Goal:** Build and verify all pure-Swift business logic in isolation before writing complex study UI.

### Tasks
- [ ] **Spaced-Repetition Engine (`SM2Scheduler`)**:
  - Calculate next interval, updated ease factor, repetition count, and lapse handling for *Again*, *Hard*, *Good*, and *Easy*.
  - Support dynamic user-configured parameters (starting ease, graduating interval, easy bonus, lapse multiplier, and unlimited daily caps).
  - Generate human-readable next-interval preview labels (`< 1m`, `10m`, `4d`, `1.2mo`) for the 4 rating buttons.
- [ ] **Reversible & Cloze Expansion Engine (`CardItemResolver`)**:
  - Expand `reversible` cards into independent Forward (`Front -> Back`) and Reverse (`Back -> Front`) `CardScheduleState` items.
  - Parse `{{c1::answer}}` and `{{c1::answer::hint}}` syntax into individual cloze study prompts with masked and revealedAttributedString outputs.
- [ ] **Quiz & Matching Engine (`QuizEngine`)**:
  - Assemble multiple-choice options using custom distractors when defined, or smart sibling distractors sampled from the same deck.
  - Build balanced matching-pair boards (e.g., 4–6 pairs per round) from due/active deck cards.

### Testable Build Gate
- 100% of core engine logic covered by fast, deterministic `Swift Testing` suites (`@Test` / `#expect`) covering edge cases (new cards, lapses, multiple cloze indices, small decks with <4 cards).
- **Git Checkpoint:** `git commit -m "Milestone 2: SM-2 scheduler, Cloze parser, and Quiz/Matching engines with unit tests"`

---

## Milestone 3: Adaptive Navigation Shell, Deck Management & Custom Themes
**Goal:** Deliver the universal iPhone/iPad UI shell, full Deck/Card CRUD workflows, and custom deck color theming with Dark Mode as the default.

### Tasks
- [ ] Launch app in **Dark Mode** by default (`preferredColorScheme`), driven by `UserPreferences`.
- [ ] Implement adaptive root navigation:
  - `NavigationSplitView` on iPad / regular width (Sidebar: Decks & Summary; Detail: Active Deck / Study Stage).
  - `TabView` + `NavigationStack` on compact iPhone (`Decks` tab + `Summary & Settings` tab).
- [ ] Build **Deck Library & Custom Theme Picker**:
  - Create, edit, search, and delete decks with due-card badges (`New`, `Learning`, `Due`).
  - Allow per-deck custom color themes (curated accessible palettes + custom accent/surface color picker) that dynamically style deck cards and study headers.
- [ ] Build **Card Browser & Multi-Type Card Editor**:
  - Create, edit, search, filter, and delete cards across all 5 Phase 1 card types (`Basic`, `Reversible`, `Cloze` with quick-insert `{{c1::...}}` toolbar button, `Multiple Choice`, and `Matching`).

### Testable Build Gate
- Users can create themed decks, add all 5 card types, search cards, and inspect adaptive layouts on both iPhone SE/Pro and iPad Pro simulators.
- **Git Checkpoint:** `git commit -m "Milestone 3: Universal navigation shell, custom deck themes, and multi-type card editor"`

---

## Milestone 4: Classic Flip Study Session & Anki-Style Swipe Gestures
**Goal:** Build the tactile, 60/120fps card study stage supporting both 4-button spaced repetition and directional Anki-style swipe gestures.

### Tasks
- [ ] **3D Card Flip Stage**:
  - Smooth `rotation3DEffect` card flip animation with optional hint reveal, tags, and deck theme styling.
  - Render tailored front/back layouts for Basic, Reversible, and Cloze Deletion cards.
- [ ] **4-Button Spaced Repetition Controls**:
  - Bottom action bar with *Again*, *Hard*, *Good*, and *Easy* buttons showing live calculated next-interval previews.
- [ ] **Anki-Style Swipe Gesture System**:
  - `DragGesture` mapped to the 4 ratings (default: Left = *Again*, Down = *Hard*, Right = *Good*, Up = *Easy*, customizable in settings).
  - Real-time directional tilt, color-coded rating stamp overlays, threshold detent haptics (`.sensoryFeedback`), and spring snap-back if released early.
- [ ] **Session Progress & End-of-Session Summary**:
  - Live progress bar, undo-last-rating button, and end-of-session recap card.

### Testable Build Gate
- Full study sessions run smoothly using either tap-to-flip + buttons or Anki swipe gestures, accurately updating `CardScheduleState` and writing `ReviewLog` entries.
- **Git Checkpoint:** `git commit -m "Milestone 4: 3D flip study stage, 4-button ratings, and Anki-style swipe gestures"`

---

## Milestone 5: Quiz Mode, Multiple-Choice Mode & Matching Mode
**Goal:** Implement active-recall quiz and matching drills that feed performance seamlessly back into the SM-2 spaced-repetition scheduler.

### Tasks
- [ ] **Mode Switcher**:
  - Allow users to start any deck in their preferred default mode (*Classic / Swipe*, *Multiple Choice Quiz*, or *Matching Board*) or switch modes mid-session.
- [ ] **Multiple-Choice Quiz View**:
  - Present prompt (Basic, Reverse, Cloze, or Multiple Choice) with 4 shuffled answer tiles, immediate visual/haptic correctness feedback, explanation/notes reveal, and automatic SM-2 rating mapping (*Correct* -> *Good/Easy*, *Incorrect* -> *Again*).
- [ ] **Interactive Matching Board View**:
  - Grid of shuffled prompt tiles and answer tiles with tap-to-pair selection, matched-pair animations, mismatch shake feedback, timer/accuracy tracking, and automatic SM-2 schedule updates upon completion.

### Testable Build Gate
- Users can complete full sessions in Multiple-Choice and Matching modes on iPhone and iPad, with every answer reflected in due dates and `ReviewLog` history.
- **Git Checkpoint:** `git commit -m "Milestone 5: Multiple-choice quiz mode and interactive matching board"`

---

## Milestone 6: Summary & Unrestricted Configuration Tab, JSON Backup & CloudKit QA
**Goal:** Complete the analytics dashboard, expose unrestricted user configuration controls, implement JSON data portability, and verify multi-device CloudKit sync.

### Tasks
- [ ] **Summary Analytics Dashboard**:
  - Display cards studied today, current study streak, retention percentage, rating distribution chart (Swift Charts), 7-day upcoming due forecast, and per-deck mastery progress.
- [ ] **Unrestricted Settings & Study Tuning**:
  - Appearance switcher (**Dark** default, **Light**, **System**).
  - Unrestricted daily limits (toggle unlimited mode or set custom numeric values for new cards/day and reviews/day).
  - Full SM-2 algorithm controls (starting ease, graduating interval, easy bonus, lapse penalty, show/hide button intervals).
  - Interaction preferences (default review mode, card shuffle/order, auto-show hints, swipe gesture mapping, haptics toggle).
- [ ] **JSON Export & Import (`Codable` Backup Service)**:
  - Export all decks, cards, schedules, and review logs to a portable `.json` file via `ShareLink` / `fileExporter`, and import with duplicate-safe merge logic.
- [ ] **CloudKit & Accessibility QA Pass**:
  - Test live iCloud sync across two simulators/devices signed into the same Apple ID (creating a deck on iPhone, reviewing on iPad, verifying conflict-free merge).
  - Audit VoiceOver labels, Dynamic Type scaling, and contrast ratios across Dark, Light, and custom deck themes.

### Testable Build Gate
- Two devices/simulators sync decks, custom themes, and review progress via private CloudKit without errors; JSON export/import round-trips cleanly; app passes full VoiceOver and Dynamic Type checks.
- **Git Checkpoint:** `git commit -m "Milestone 6: Summary dashboard, unrestricted settings, JSON backup, and CloudKit QA"`
