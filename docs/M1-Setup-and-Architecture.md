# Rasti — Phase 1, Milestone 1: Foundation

This milestone produces a running iOS 17+ app with a CloudKit-safe SwiftData
model layer, a persistence stack with graceful fallback, and a Swift Testing
suite that guards the CloudKit rules. No study UI yet; that comes in the next
vertical slices.

Contents

1. Xcode, iCloud/CloudKit and GitHub setup
2. Folder architecture
3. The CloudKit-safe data model (with per-property reasoning)
4. Persistence stack and app shell
5. Tests
6. Git checkpoints for this milestone
7. What is deliberately *not* in this milestone

---

## 1. Xcode, iCloud/CloudKit and GitHub setup

### 1.1 Create the project

1. Xcode → **File ▸ New ▸ Project… ▸ iOS ▸ App**.
2. Fill in:
   | Field | Value | Why |
   |---|---|---|
   | Product Name | `Rasti` | Becomes the module name used by `@testable import Rasti`. |
   | Team | your Apple Developer team | iCloud/CloudKit requires a paid team for real-device sync. A free "Personal Team" cannot add the iCloud capability. |
   | Organization Identifier | `com.rastawarlord` | Produces bundle ID `com.rastawarlord.rasti`. Use a reverse-DNS domain you control if you have one; then update `AppConstants.cloudKitContainerIdentifier`. **Choose carefully: a CloudKit container ID can never be deleted or renamed.** |
   | Interface | SwiftUI | |
   | Language | Swift | |
   | Testing System | **Swift Testing with XCTest UI Tests** | Swift Testing for unit tests (modern macros, parameterised tests); XCTest only for future UI tests. |
   | Storage | **None** | Choosing "SwiftData" generates a sample `Item` model and a container we would immediately delete. We supply our own versioned schema and container. |
   | Host in CloudKit | not shown when Storage is None | We add the capability by hand in 1.3, so we control the container name. |
3. Save to `~/Developer/rasti`. **Untick "Create Git repository on my Mac"** so the Terminal steps in 1.5 produce a clean, predictable first commit.

### 1.2 Target settings (target **Rasti** ▸ General / Build Settings)

| Setting | Value | Why |
|---|---|---|
| Supported Destinations | iPhone, iPad. Remove "Mac (Designed for iPad)" and "Apple Vision (Designed for iPad)" for now | Keeps the test matrix small. A native macOS target is added later; the Models/Engines layers are already UI-framework-free for that. |
| Minimum Deployments | **iOS 17.0** | First release with SwiftData, `@Observable`, `ContentUnavailableView`, `.sensoryFeedback`. |
| iPad orientations | all four | `NavigationSplitView` layouts later need landscape. |
| Swift Language Version | **Swift 6** | Full data-race checking at compile time. |
| Default Actor Isolation (Xcode 26+) | **nonisolated** — set it on **both** the `Rasti` and `RastiTests` targets. Search Build Settings for "Default Actor Isolation". Xcode 26.5 gives new projects **MainActor** by default, so this step is required, not optional. Tested against Xcode 26.5 (17F42). Do not turn on Approachable Concurrency for this milestone | Xcode 26 templates default to `MainActor`. With that setting every model, enum and engine becomes main-actor-bound, and pure engines and parallel tests stop compiling. The code here marks main-actor use explicitly instead (SwiftUI views are main-actor by default; tests that touch `mainContext` are `@MainActor`). If you are on Xcode 16 the setting doesn't exist and nothing needs changing. |

### 1.3 Capabilities (target **Rasti** ▸ Signing & Capabilities)

1. **+ Capability ▸ iCloud**
   - Tick **CloudKit**.
   - Under Containers press **+** and enter `iCloud.com.rastawarlord.rasti` (exactly the value of `AppConstants.cloudKitContainerIdentifier`). Make sure it is the *only* ticked container.
   - Xcode also adds **Push Notifications** automatically. Leave it: CloudKit uses silent pushes to tell the device that another device changed data.
2. **+ Capability ▸ Background Modes** → tick **Remote notifications**. Without this, changes from other devices only arrive when the app is next opened, instead of in the background.
3. Xcode writes these to `Rasti/Rasti.entitlements`. Commit that file; it contains identifiers, not secrets.

### 1.4 First run and the CloudKit Dashboard

1. On a simulator, sign in to iCloud (Settings app ▸ Sign in) or use a real device.
2. Run the app once. SwiftData creates the record types (`CD_Deck`, `CD_Flashcard`, …) in the container's **Development** environment automatically.
3. Open <https://icloud.developer.apple.com> ▸ your container ▸ Schema to see them.
4. **Before any TestFlight/App Store build:** CloudKit Dashboard ▸ **Deploy Schema Changes…** to Production. Production builds talk to the Production environment; if the schema isn't deployed, sync fails silently for real users.
5. Remember: after deploying, Production schema is additive-only forever (see §3.1).

### 1.5 Drop in the Milestone 1 files

1. In Finder, delete the template's `ContentView.swift` and `RastiApp.swift` from `~/Developer/rasti/Rasti/`, and `RastiTests.swift` from `~/Developer/rasti/RastiTests/`.
2. Copy the contents of this bundle's `Rasti/` folder into `~/Developer/rasti/Rasti/`, and `RastiTests/` into `~/Developer/rasti/RastiTests/`. Copy `.gitignore`, `README.md` and `docs/` to the repo root `~/Developer/rasti/`.
3. Xcode 16+ uses *synchronized folders* (blue folder icons), so the files appear in the project automatically. If your groups are yellow (older style), drag the folders into the Xcode navigator with "Create groups" and the correct target ticked.
4. **⌘B** to build, **⌘U** to run the tests.

### 1.6 Local Git + GitHub

The GitHub repository should be **Private**, and created **empty** (no README, .gitignore or licence) so the first push doesn't conflict.

Option A — GitHub CLI (fastest; `gh` is Apple-independent tooling on your Mac, not an app dependency):

```bash
cd ~/Developer/rasti
git init -b main
git add .gitignore
git commit -m "chore: add .gitignore for Xcode/Swift"
git add .
git commit -m "chore: create Rasti Xcode project (iOS 17+, iPhone & iPad)"
gh repo create rasti --private --source=. --remote=origin --push
```

Option B — website: create `rasti` at <https://github.com/new> (Private, nothing pre-filled), then:

```bash
cd ~/Developer/rasti
git init -b main
git add .gitignore
git commit -m "chore: add .gitignore for Xcode/Swift"
git add .
git commit -m "chore: create Rasti Xcode project (iOS 17+, iPhone & iPad)"
git remote add origin https://github.com/rastawarlord/rasti.git
git push -u origin main
```

If you do 1.5 before the first commit, the Milestone 1 code will land in that commit. For clean atomic history, make the first commits with the bare template (straight after 1.3), then follow §6.

---

## 2. Folder architecture

```
rasti/
├── .gitignore
├── README.md
├── docs/
│   └── M1-Setup-and-Architecture.md
├── Rasti/
│   ├── App/
│   │   ├── RastiApp.swift                 @main; builds persistence stack, injects container
│   │   └── AppConstants.swift             CloudKit container ID, store name
│   ├── Models/
│   │   ├── Deck.swift                     @Model
│   │   ├── Flashcard.swift                @Model + schedule-state reconciliation
│   │   ├── CardScheduleState.swift        @Model, one per template (fwd / rev / cN)
│   │   ├── ReviewLog.swift                @Model, append-only history
│   │   ├── UserPreferences.swift          @Model, synced "singleton"
│   │   ├── Schema/
│   │   │   └── RastiSchema.swift          VersionedSchema V1 + migration plan
│   │   └── Types/
│   │       ├── StudyTypes.swift           CardType, CardTemplate, Rating, SchedulePhase, StudyMode, …
│   │       ├── DeckTheme.swift            theme value type + presets
│   │       └── SchedulerSettings.swift    validated SM-2 settings + DailyLimits
│   ├── Engines/
│   │   ├── Cloze/ClozeParser.swift        M1: ordinal scan. Later: full segment parser
│   │   ├── Scheduler/                     (next) SM2Scheduler.swift — pure function
│   │   └── Quiz/                          (later) DistractorGenerator, MatchingBoardBuilder
│   ├── Services/
│   │   ├── Persistence/PersistenceController.swift
│   │   └── Backup/                        (later) BackupDocument (Codable DTOs), BackupService
│   ├── ViewModels/                        (later) @Observable: StudySessionModel, DeckListModel, …
│   └── Views/
│       ├── RootView.swift                 M1 placeholder tabs + appearance
│       ├── Shared/AppearanceMode+SwiftUI.swift
│       ├── Decks/                         (later) DeckListView, DeckDetailView
│       ├── CardEditor/                    (later) CardEditorView per type
│       ├── Study/                         (later) FlipCardView, SwipeOverlay, QuizView, MatchingBoardView
│       └── Summary/                       (later) SummaryView, SettingsSections
└── RastiTests/
    ├── Support/TestSupport.swift          in-memory container + fixed clock
    ├── Engines/ClozeParserTests.swift
    └── Models/
        ├── SchemaComplianceTests.swift
        ├── StudyTypesTests.swift
        ├── FlashcardScheduleStateTests.swift
        ├── DeletionRuleTests.swift
        └── DeckAndPreferencesTests.swift
```

Empty folders contain a `.gitkeep` so Git tracks them; delete each one when its first real file arrives.

### 2.1 Layer rules (who may import whom)

```
Views ──▶ ViewModels ──▶ Engines (pure)          Services ──▶ Models
  │            │              │                       ▲
  └────────────┴──────────────┴──▶ Models ◀───────────┘
```

| Layer | Allowed frameworks | Responsibility | Why the boundary |
|---|---|---|---|
| **Models** | Foundation, SwiftData | What is stored and its invariants (e.g. "a reversible card has exactly fwd+rev states"). | No SwiftUI/UIKit, so the same files compile for macOS. |
| **Engines** | Foundation only | Pure algorithms: SM-2 maths, cloze parsing, distractor selection. Input = value types (`SchedulerSettings`, strings), output = value types. | Pure functions are deterministic, trivially testable, `Sendable`, and can run off the main actor. They never import SwiftData, so a scheduler bug can't corrupt the store directly. |
| **Services** | Foundation, SwiftData, OSLog | Side effects: building the container, JSON backup/restore. | Keeps I/O and error handling in one place. |
| **ViewModels** | Observation, SwiftData | `@Observable` session state: queue of due cards, current card, applying an engine result to a model and writing a `ReviewLog`. | Views stay declarative; logic is testable without UI. |
| **Views** | SwiftUI | Layout, gestures, haptics, accessibility. | `NavigationSplitView` on iPad/regular width, `NavigationStack` on compact iPhone. |

---

## 3. The CloudKit-safe data model

### 3.1 The CloudKit rules, and how each is enforced

| Rule | Why CloudKit needs it | How Rasti enforces it |
|---|---|---|
| Every attribute optional **or** has a default | Records sync field by field and in any order; an older app version may receive a record missing a newer field. Core Data must be able to materialise any partial record. | Every stored property has an inline default (`= ""`, `= 0`, `= Date.now`, `= UUID()`), or is `Optional`. |
| Every relationship optional | A `Flashcard` can arrive before its `Deck`. A required relationship would make that object invalid and abort the import. | All relationships are `T?` or `[T]? = []`. Tested in `SchemaComplianceTests.relationshipsAreOptional`. |
| No `@Attribute(.unique)` / `#Unique` | CloudKit cannot enforce uniqueness across devices. SwiftData refuses to load a CloudKit store that declares it. | None used; tested in `noUniqueConstraints`. Uniqueness is handled *after* sync with deterministic de-duplication (§3.3, §3.6). |
| Relationships need inverses | Core Data's CloudKit mirroring requires them to rebuild links from record references. | Each relationship declares `inverse:` on exactly one side (declaring on both sides makes the macro fail with a circular reference). |
| No `.deny` delete rule | Not supported by mirroring. | Only `.cascade` and `.nullify`; tested in `noDenyRule`. |
| Schema changes are additive only once in Production | Old app versions keep syncing the same container. | `RastiSchemaV1` + `RastiMigrationPlan` from day one; future changes add new optional/defaulted fields only. |

Extra conventions that protect sync integrity:

* **Enums stored as raw primitives** (`cardTypeRaw: String`, `ratingRaw: Int`) with typed computed accessors. A raw value from a newer version that this build doesn't know decodes to a safe fallback rather than failing the whole record, and case renames never need a migration.
* **Own `id: UUID` on every model.** `persistentModelID` is local to one store and changes after an export/import cycle, so backups, analytics and de-duplication use our UUID instead.
* **Plain value types (`[String]`, flat hex strings) instead of Codable structs as attributes.** Composite Codable attributes had sync and predicate bugs on early iOS 17.x; flat columns are boring and reliable, and adding one later is a lightweight migration.
* **No `#Index`** — it's iOS 18+. Due-card queries filter on `dueDate` and are small enough per deck that this doesn't matter in Phase 1.

### 3.2 Entity diagram

```
Deck 1 ──cascade──▶ * Flashcard 1 ──cascade──▶ * CardScheduleState 1 ──nullify──▶ * ReviewLog
                                                (fwd, rev, c1, c2, …)                (append-only;
                                                                                      keeps cardID/deckID copies)
UserPreferences (one logical record; duplicates collapsed on launch)
```

Why **cascade** for content: a card without a deck, or a schedule state without a card, is meaningless and would show up as ghost due cards.
Why **nullify** for history: analytics (retention, streak, reviews per day) must not change when a user deletes a deck. Logs keep denormalised `cardID` and `deckID` so history still makes sense.

### 3.3 `Deck` (`Models/Deck.swift`)

| Property | Type / default | Reason |
|---|---|---|
| `id` | `UUID = UUID()` | Stable identity for backups and `ReviewLog.deckID`. |
| `name`, `deckDescription` | `String = ""` | `description` avoided because it shadows `CustomStringConvertible`. |
| `createdAt`, `modifiedAt` | `Date = .now` | Sorting, and tie-breaking on JSON import. `touch()` bumps `modifiedAt`. |
| `sortOrder` | `Int = 0` | User-defined order. Gaps allowed; we sort, never index. |
| `isArchived` | `Bool = false` | Hide from study without deleting history. |
| `themeAccentHex`, `themeBadgeHex`, `themeSurfaceStyleRaw` | `String` with literal defaults | Flat columns behind the typed `theme: DeckTheme` accessor. Hex strings keep Models free of SwiftUI and make backups readable. Invalid values fall back to defaults. |
| `cards` | `[Flashcard]? = []`, `.cascade`, inverse `\Flashcard.deck` | Optional for CloudKit; `allCards` gives views a non-optional array. |

`DeckTheme` (value type) normalises any `#RGB`/`RRGGBB` input to `#RRGGBB` and ships six presets based on Apple's dark-mode system colours. WCAG contrast checks belong in the Views layer, where the actual background colour is known.

### 3.4 `Flashcard` (`Models/Flashcard.swift`)

The **content** of a note. It deliberately contains **no scheduling fields**.

| Property | Type / default | Reason |
|---|---|---|
| `id` | `UUID` | Backup identity; copied into `ReviewLog.cardID`. |
| `cardTypeRaw` | `String = "basic"` | Raw `CardType` (`basic`, `reversible`, `cloze`, `multipleChoice`). Matching is a study mode built from several cards, not a card type. |
| `front`, `back` | `String = ""` | Meaning per type: see the table in the file header. For cloze, `front` holds the `{{cN::answer::hint}}` text. |
| `hint`, `notes` | `String = ""` | Empty string rather than optional: one less state to handle in editors and no "nil vs empty" ambiguity after sync. |
| `tags` | `[String] = []` | Stored as one encoded field. A separate `Tag` entity would need a many-to-many join, which syncs as many small records and complicates conflict handling. Tags are filtered in memory. |
| `customDistractors` | `[String] = []` | User-written wrong answers for multiple choice. |
| `usesAutoDistractors` | `Bool = true` | Lets the quiz engine top up from sibling cards in the same deck. |
| `isSuspended` | `Bool = false` | Exclude from study, keep history. |
| `createdAt`, `modifiedAt` | `Date` | |
| `deck` | `Deck?` | Inverse of `Deck.cards`. |
| `scheduleStates` | `[CardScheduleState]? = []`, `.cascade` | One per template. |

**`expectedTemplates`** derives which templates the card should own:
basic / multipleChoice → `{fwd}`; reversible → `{fwd, rev}`; cloze → `{c1…cN}` from `ClozeParser.ordinals(in: front)`.

**`syncScheduleStates(in:startingEase:now:)`** makes the stored states match:

1. Inserts a fresh `new` state for each missing template, e.g. adding `{{c4::…}}` creates c4 without touching c1–c3's progress.
2. Deletes states whose template disappeared (cloze group removed, reversible → basic). Their logs survive via nullify.
3. Collapses duplicates of the same template. Two offline devices can each create the `fwd` state of a newly synced card; after sync there are two. Every device ranks them with the same deterministic total order (`isPreferred(_:over:)`: most reviews → most recently reviewed → oldest → UUID), so both devices keep the *same* winner and never delete each other's survivor.

Call it after creating a card, after editing its type or text, and after a remote import (a later milestone hooks the import notification).

### 3.5 `CardScheduleState` (`Models/CardScheduleState.swift`)

One row per (card, template). This is what makes **forward/reverse independence** and **multi-cloze scheduling** structural instead of a convention, and it means two devices reviewing *different* templates of one card edit *different* CloudKit records, so neither review is lost.

| Property | Type / default | Reason |
|---|---|---|
| `id` | `UUID` | Identity and final duplicate tie-break. |
| `templateKey` | `String = "fwd"` | `CardTemplate.rawValue`: `fwd`, `rev`, `c1`, `c2`… One string column covers any number of cloze groups and any future template without a schema change. |
| `phaseRaw` | `String = "new"` | `new → learning → review ⇄ relearning`. |
| `easeFactor` | `Double = 2.5` | SM-2 EF. Set from `startingEase` at creation. |
| `intervalDays` | `Double = 0` | Double so interval modifiers and future fuzz don't accumulate rounding error. |
| `dueDate` | `Date = .now` | New states are due immediately but are still gated by the daily new-card limit. |
| `learningStepIndex` | `Int = 0` | Position in learning/relearning steps. |
| `repetitions` | `Int = 0` | Consecutive successes since last lapse (SM-2 "n"). |
| `lapses` | `Int = 0` | Times it fell out of review; useful for leech detection later. |
| `totalReviews` | `Int = 0` | Also the primary duplicate-ranking key. |
| `lastReviewedAt` | `Date?` | Optional because "never" is a real state. |
| `createdAt` | `Date` | Duplicate tie-break. |
| `card` | `Flashcard?` | Inverse of `Flashcard.scheduleStates`. |
| `reviewLogs` | `[ReviewLog]? = []`, `.nullify`, inverse `\ReviewLog.schedule` | History outlives the state. |

**Conflict behaviour:** CloudKit mirroring resolves concurrent edits to the same record field-by-field, last writer wins. If you review the *same* template on two offline devices, the later sync wins the schedule, but *both* `ReviewLog`s survive (they are separate records), so analytics stay correct and a future "rebuild schedule from logs" tool remains possible.

### 3.6 `ReviewLog` (`Models/ReviewLog.swift`)

Append-only, one per answer, in every study mode (flip, swipe, quiz, multiple choice, matching), so all modes feed one history.

| Property | Reason |
|---|---|
| `reviewedAt` | Streaks, reviews per day, heatmaps. |
| `ratingRaw` (1–4) | Anki-compatible numbering. |
| `studyModeRaw` | Compare retention by mode later. |
| `templateKey` | Which direction/cloze was answered. |
| `phaseBeforeRaw`, `intervalBeforeDays`, `intervalAfterDays`, `easeBefore`, `easeAfter` | Before/after snapshot: analytics never need to replay the scheduler, and FSRS-style optimisers can be fitted from history later. |
| `answerDurationSeconds` | Average answer time stats. |
| `cardID`, `deckID` (`UUID?`) | Denormalised so history survives deletions. |
| `schedule` | Inverse of `CardScheduleState.reviewLogs`. |

`countsTowardRetention` is true only when the card was already in `review`: retention means "remembered something already learned", which is the standard definition.

### 3.7 `UserPreferences` (`Models/UserPreferences.swift`)

All settings live in one **synced** SwiftData record, not `UserDefaults` (doesn't sync) or `NSUbiquitousKeyValueStore` (separate 1 MB store, harder to back up together).

| Group | Properties | Notes |
|---|---|---|
| Appearance | `appearanceRaw = "dark"` | Dark on first launch; Light/System switchable. `RootView` also falls back to dark before the record loads. |
| Daily limits | `newCardsPerDay = 20`, `newCardsUnlimited = false`, `reviewsPerDay = 200`, `reviewsUnlimited = false`, `dayStartHour = 4` | Explicit "unlimited" Bools: no artificial cap, no ambiguous `nil` in a synced record, and the last finite number is kept for when the user switches unlimited off. 4 AM day start matches Anki so late-night study counts for "today". |
| SM-2 tuning | `startingEase`, `minimumEase`, `graduatingIntervalDays`, `easyIntervalDays`, `easyBonus`, `hardIntervalMultiplier`, `lapseEasePenalty`, `lapseIntervalMultiplier`, `intervalModifier`, `maximumIntervalDays`, `learningStepsMinutes`, `relearningStepsMinutes`, `showsIntervalPreviews` | Read/written through `schedulerSettings`, which validates. |
| Session | `defaultStudyModeRaw`, `cardOrderRaw`, `autoShowsHints`, `swipeGesturesEnabled`, `swipeSensitivity` (0–1, mapped to points per screen size in Views), `swipe{Left,Down,Right,Up}RatingRaw`, `hapticsEnabled` | Swipe mapping defaults Left=Again, Down=Hard, Right=Good, Up=Easy and is fully remappable. |
| Housekeeping | `id`, `createdAt`, `modifiedAt`, `settingsVersion` | `settingsVersion` lets code reinterpret settings without a schema migration. |

**Singleton under CloudKit:** `fetchOrCreate(in:)` keeps the **oldest** record and deletes the rest. Scenario: you install Rasti on a new iPad, which creates default preferences before iCloud data arrives. When your iPhone's older record syncs in, the iPad keeps the older one, so your real settings win over fresh defaults.

**`SchedulerSettings.validated()`** only repairs values that would break the maths (NaN/∞, negative or zero multipliers, ease below 1.0, easy interval below graduating interval, intervals above 100 years which could overflow `Date`). Large-but-valid choices such as an interval modifier of 4 are kept: no artificial caps.

### 3.8 `RastiSchema.swift`

`RastiSchemaV1: VersionedSchema` lists the five models; `RastiMigrationPlan` has no stages yet. Versioning from the first commit costs nothing and avoids an awkward un-versioned → versioned migration later.

---

## 4. Persistence stack and app shell

`PersistenceController.makeStack()` tries, in order:

1. **CloudKit private database** (`.private("iCloud.com.rastawarlord.rasti")`). Signed out of iCloud? It still works as a normal local store and starts syncing when an account appears. That is the "no login gate" behaviour, and needs no code of ours.
2. **Local only, same file** (`cloudKitDatabase: .none`) if step 1 throws (e.g. missing entitlement in a dev build). Same store file, so nothing is stranded.
3. **In-memory**, so the app still launches; `RootView` tells the user changes won't be saved.

Unit-test runs (detected via `XCTestConfigurationFilePath`) and previews always use step 3, so tests never touch your iCloud account.

`RastiApp` builds the stack once and injects it with `.modelContainer`. `RootView` shows two placeholder tabs, applies the appearance from `UserPreferences` (defaulting to dark), and calls `fetchOrCreate` on launch.

---

## 5. Tests (Swift Testing)

Run with **⌘U**. Every suite builds its own in-memory, CloudKit-free container (`TestStore`), so suites are isolated and run in parallel.

| Suite | What it proves |
|---|---|
| `SchemaComplianceTests` | Exactly 5 entities; no unique constraints; every relationship optional; no `.deny`. A future model change that breaks CloudKit fails here. |
| `StudyTypesTests` | `CardTemplate` raw/JSON round-trip and ordering; rating order; hex normalisation; `SchedulerSettings` repair without capping. |
| `ClozeParserTests` | Ordinals for single, repeated, hinted, multi-digit, Unicode and malformed clozes. |
| `FlashcardScheduleStateTests` | Basic=1 state, reversible=2 independent states, cloze=one per group; editing cloze text adds/retires groups while preserving progress; type change; idempotency; duplicate collapse and deterministic ranking. |
| `DeletionRuleTests` | Deck delete cascades to cards and states; review logs survive with `schedule == nil` and keep `cardID`. |
| `DeckAndPreferencesTests` | Theme round-trip and fallback; first-launch defaults (dark, 20/200, Anki swipes); `fetchOrCreate` idempotent and keeps the oldest duplicate; unlimited limits; validated scheduler writes; swipe remapping. |

---

## 6. Git checkpoints for this milestone

Assuming the bare template was committed and pushed (§1.6):

```bash
cd ~/Developer/rasti

# 1. Capabilities (after §1.3)
git add Rasti.xcodeproj Rasti/Rasti.entitlements
git commit -m "build: enable iCloud/CloudKit, push and remote-notification background mode"

# 2. Remove template files
git add -A Rasti/ContentView.swift Rasti/RastiApp.swift RastiTests/RastiTests.swift
git commit -m "chore: remove Xcode template views and tests"

# 3. Models + schema + cloze ordinal scanner
git add Rasti/Models Rasti/Engines
git commit -m "feat(models): CloudKit-safe SwiftData models with per-template scheduling"

# 4. Persistence + app shell + layer folders
git add Rasti/App Rasti/Services Rasti/Views Rasti/ViewModels
git commit -m "feat(app): persistence stack with CloudKit and local fallback, placeholder root view"

# 5. Tests
git add RastiTests
git commit -m "test: Swift Testing suites for schema compliance, models and cloze ordinals"

# 6. Docs
git add README.md docs .gitignore
git commit -m "docs: Milestone 1 setup and architecture guide"

git push
git tag m1-foundation && git push origin m1-foundation
```

Commit 2 uses `git add -A <paths>` so Git records the deletions. If a path no longer exists in the index (for example you never committed the template), just skip that commit.

---

## 7. Deliberately not in this milestone

* **SM-2 scheduler engine** (next): a pure `SM2Scheduler.answer(state:rating:settings:now:) -> ScheduleOutcome` value type, plus interval previews for the buttons.
* **Full cloze rendering** (segments, hints, blank pills).
* **JSON backup** with Codable DTOs mirroring the models (DTOs, not the `@Model` classes, so the file format is decoupled from the store schema).
* **Remote-change hook** that runs `syncScheduleStates` and `fetchOrCreate` after CloudKit imports.
* Any Phase 2 features (audio, type-in answers, image occlusion).
