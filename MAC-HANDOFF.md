# Mac hand-off: build, test and run Rasti on the simulator

**For:** Claude Code running on Y's Mac (Xcode 26.5, build 17F42).
**Goal:** create the Xcode project in `~/Documents/apps/rasti` from the Milestone 1 and 2 files, build it for iPhone and iPad simulators with zero warnings, run the Swift Testing suites, and boot the simulator so Y can see the app.

Read this whole file before starting. Anything marked **ASK Y** must be asked in the chat, and you must wait for an answer. Do not guess.

---

## 0. Rules for this hand-off

- Work only in `/Users/rasta/Documents/apps/rasti` (written below as `~/Documents/apps/rasti`). Do not touch other folders.
- Do not run `git commit`, `git push`, or create a GitHub repository. Y decides when to commit (see §8).
- Do not edit a test to make it pass. If a test fails, report the exact output and stop for Y's decision.
- Do not change the bundle identifier, CloudKit container ID or deployment target without asking.
- If a step's result doesn't match "Expected", stop and report the output.

---

## 1. Preconditions (check first)

Run these in Terminal from any folder:

```bash
xcodebuild -version
```
**Expected:** `Xcode 26.5` and `Build version 17F42`. If not, **ASK Y**.

```bash
ls ~/Documents/apps/rasti 2>/dev/null || echo "MISSING"
```
If `MISSING`, **ASK Y** to create the project (§2). If it exists, go to §3.

---

## 2. Create the Xcode project (Y does this in the Xcode window)

Claude Code can't drive Xcode's window. Y does this once, following these settings exactly:

1. **File ▸ New ▸ Project… ▸ iOS ▸ App ▸ Next.**
2. Product Name: `Rasti`. Team: Y's Apple Developer team (ASK Y if none is listed). Organization Identifier: `com.rastawarlord`. Bundle Identifier must read `com.rastawarlord.rasti`. Interface: SwiftUI. Language: Swift. Testing System: Swift Testing. Storage: **None**.
3. Save into `~/Documents/apps/`, so the project folder is `~/Documents/apps/rasti`. This folder already exists and Claude Code can reach it. **Untick "Create Git repository on my Mac".**
4. Target **Rasti ▸ General ▸ Supported Destinations:** keep iPhone and iPad. Remove "Mac (Designed for iPad)" and "Apple Vision (Designed for iPad)".
5. Target **Rasti ▸ General ▸ Minimum Deployments:** iOS 17.0.
6. **Build Settings** (search each name):
   - **Default Actor Isolation** = `nonisolated`, on **both** the `Rasti` and `RastiTests` targets. Xcode 26 defaults new projects to MainActor, so this must be set by hand.
   - **Swift Language Version** = Swift 6, if the field is shown.
7. **Signing & Capabilities** (target `Rasti`):
   - **+ Capability ▸ iCloud**: tick **CloudKit**, add container `iCloud.com.rastawarlord.rasti`, and tick only that container.
   - **+ Capability ▸ Background Modes**: tick **Remote notifications**.
8. **Product ▸ Scheme ▸ Manage Schemes…**: tick **Shared** for the `Rasti` scheme. The command line needs a shared scheme.
9. Close Xcode, or leave it open. Y tells Claude Code when it's done.

**ASK Y** to confirm when step 9 is done, and to say whether the Team is set. Then continue.

---

## 3. Copy the source files into the project

The hand-off bundle is `rasti-m1.zip`, which contains the `rasti/` tree (folders `Rasti/`, `RastiTests/`, `docs/`, plus `.gitignore` and `README.md`). It is already in the project folder as `~/Documents/apps/rasti/rasti-m1.zip`, with this guide as `~/Documents/apps/rasti/MAC-HANDOFF.md`.

```bash
mkdir -p /tmp/rasti-handoff && cd /tmp/rasti-handoff
unzip -q ~/Documents/apps/rasti/rasti-m1.zip
ls rasti
```
**Expected:** folders `Rasti`, `RastiTests`, `docs`, and files `.gitignore`, `README.md`.

Remove the Xcode template files that conflict, then copy ours in:

```bash
cd ~/Documents/apps/rasti
rm -f Rasti/ContentView.swift RastiTests/RastiTests.swift
rm -f RastiTests/RastiTestsLaunchTests.swift RastiUITests/*.swift 2>/dev/null
cp -R /tmp/rasti-handoff/rasti/Rasti/. Rasti/
cp -R /tmp/rasti-handoff/rasti/RastiTests/. RastiTests/
cp -R /tmp/rasti-handoff/rasti/docs/. docs/ 2>/dev/null || { mkdir -p docs && cp -R /tmp/rasti-handoff/rasti/docs/. docs/; }
cp /tmp/rasti-handoff/rasti/.gitignore /tmp/rasti-handoff/rasti/README.md .
find Rasti RastiTests -name '.gitkeep' -delete
```

Notes:
- `Rasti/App/RastiApp.swift` from the bundle replaces the template's `RastiApp.swift`. This is intended.
- `ContentView.swift` is not in our bundle. Its removal is intended.
- If `RastiUITests/` doesn't exist, the `rm` line is harmless.

**Expected:** `find Rasti RastiTests -name '*.swift' | wc -l` prints **38** (Rasti 24 and RastiTests 14). If the number differs, report the count and **ASK Y**.

Verify the important files are present:

```bash
ls Rasti/Models/Schema/RastiSchema.swift Rasti/Engines/Scheduler/SM2Scheduler.swift Rasti/Engines/Resolver/CardItemResolver.swift Rasti/Engines/Quiz/QuizEngine.swift
```
**Expected:** all four paths print with no error.

With Xcode 26's synchronized folders, the new files appear in the project automatically. Confirm with:

```bash
grep -c "SM2Scheduler.swift" Rasti.xcodeproj/project.pbxproj || true
```
A count of 0 is fine with synchronized folders. If the project uses classic groups instead, **ASK Y** to drag the folders in Xcode with "Create groups" and the `Rasti` and `RastiTests` targets ticked.

---

## 4. Confirm the project settings from the command line

```bash
cd ~/Documents/apps/rasti
xcodebuild -list
```
**Expected:** a project named `Rasti`, a target `Rasti` and a target `RastiTests`, and a scheme named `Rasti`.

```bash
xcodebuild -project Rasti.xcodeproj -scheme Rasti -showBuildSettings 2>/dev/null | grep -E "IPHONEOS_DEPLOYMENT_TARGET|SWIFT_VERSION|DEFAULT_ACTOR_ISOLATION|PRODUCT_BUNDLE_IDENTIFIER"
```
**Expected:**
- `IPHONEOS_DEPLOYMENT_TARGET = 17.0`
- `SWIFT_VERSION = 6.0` (or `6.x`)
- `SWIFT_DEFAULT_ACTOR_ISOLATION = nonisolated`
- `PRODUCT_BUNDLE_IDENTIFIER = com.rastawarlord.rasti`

If any of these differ, **ASK Y** before changing anything.

Check the test target the same way:

```bash
xcodebuild -project Rasti.xcodeproj -scheme Rasti -showBuildSettings -target RastiTests 2>/dev/null | grep -E "SWIFT_DEFAULT_ACTOR_ISOLATION|SWIFT_VERSION"
```
**Expected:** `SWIFT_DEFAULT_ACTOR_ISOLATION = nonisolated`. If it's `MainActor`, tell Y which target to fix.

---

## 5. Pick simulator devices

```bash
xcrun simctl list devices available | grep -E "iPhone|iPad" | head -40
```

Pick one iPhone and one iPad from the list. Prefer the newest iPhone Pro and iPad Pro models. **ASK Y** to confirm the two names if the choice isn't obvious. Do not guess.

From here on, `IPHONE` means the chosen iPhone name and `IPAD` the chosen iPad name. Use quotes around each in commands.

---

## 6. Build for both simulators

```bash
cd ~/Documents/apps/rasti
xcodebuild -project Rasti.xcodeproj -scheme Rasti \
  -destination 'platform=iOS Simulator,name=IPHONE' \
  build 2>&1 | tee /tmp/rasti-build-iphone.log | tail -5
```

Then the same for iPad:

```bash
xcodebuild -project Rasti.xcodeproj -scheme Rasti \
  -destination 'platform=iOS Simulator,name=IPAD' \
  build 2>&1 | tee /tmp/rasti-build-ipad.log | tail -5
```

**Expected:** `** BUILD SUCCEEDED **` for each.

Check for warnings. The Milestone 1 build gate requires zero:

```bash
grep -E "warning:" /tmp/rasti-build-iphone.log /tmp/rasti-build-ipad.log | sort -u
```
**Expected:** no output. If there are warnings, paste the list to Y. Do not silence them.

On a build error, paste the first error with its file and line, and stop. Don't fix the code yourself without Y's approval. Several errors are expected on the first build, because the code has never been compiled.

---

## 7. Run the tests

```bash
xcodebuild -project Rasti.xcodeproj -scheme Rasti \
  -destination 'platform=iOS Simulator,name=IPHONE' \
  test 2>&1 | tee /tmp/rasti-test.log | tail -20
```

**Expected:** `** TEST SUCCEEDED **`. The log lists each Swift Testing suite:
- `SchemaComplianceTests`
- `StudyTypesTests`
- `ClozeParserTests`, `ClozeSegmentTests`
- `FlashcardScheduleStateTests`
- `DeletionRuleTests`
- `DeckAndPreferencesTests`
- `SM2SchedulerTests`
- `IntervalFormatterTests`
- `DailyQuotaTests`
- `CardItemResolverTests`
- `QuizEngineTests`

Get a count of failures:

```bash
grep -E "✘|failed|error:" /tmp/rasti-test.log | head -50
```

**If any test fails:** do not edit it. Paste the failing test name and the `Expectation failed` line to Y. The expected values were calculated by hand, so a failure may be a wrong expected value or a wrong engine. Y decides which.

Re-run only the failing suites after any approved fix, with `-only-testing:RastiTests/<SuiteName>`.

---

## 8. Boot the simulator and show the app

Boot the chosen iPhone and launch the app:

```bash
open -a Simulator
xcrun simctl boot "IPHONE" 2>/dev/null || true
xcodebuild -project Rasti.xcodeproj -scheme Rasti \
  -destination 'platform=iOS Simulator,name=IPHONE' \
  -derivedDataPath /tmp/rasti-dd build >/dev/null 2>&1
APP=$(find /tmp/rasti-dd -name 'Rasti.app' -path '*iphonesimulator*' | head -1)
xcrun simctl install booted "$APP"
xcrun simctl launch booted com.rastawarlord.rasti
```

**Expected:** the app launches in the simulator in dark mode, with two tabs labelled **Decks** and **Summary**.

Take a screenshot to confirm, and save it under `~/Documents/apps/rasti/docs/` so Y can see it:

```bash
xcrun simctl io booted screenshot ~/Documents/apps/rasti/docs/screenshot-iphone.png
```

Repeat for iPad with `xcrun simctl boot "IPAD"` and the same install and launch steps. Use `-destination ... name=IPAD` and `booted` as before.

**Known behaviour:** in the simulator, iCloud may show as not signed in. That is expected. Rasti must still launch and save locally, so the Summary tab should read "Your data is saved on this device only." If it shows "Storage is unavailable", report it, because it means the CloudKit and local fallback both failed.

---

## 9. Report back

Send Y a short summary in the chat, with these items:
1. Build result for iPhone and iPad, and the warning count.
2. Test result: total passed, and failed suites by name.
3. Whether the app launched, and the screenshot path.
4. Anything you had to guess or change, with the exact line.

**Do not commit or push.** Y will review and then run the checkpoint commands. Those are listed in `docs/M1-Setup-and-Architecture.md` §6 and in the Milestone 2 commit suggestion.

---

## 10. Questions Claude Code must ask Y (don't guess)

- Apple Developer **Team** for signing, if none is set.
- Location of `rasti-m1.zip` on the Mac.
- Which iPhone and iPad simulator names to use.
- Whether the project uses synchronized folders or classic groups.
- Any build or test failure. Paste the exact error and wait.
- Any change to a bundle ID, the CloudKit container, the deployment target, or a test expectation.
