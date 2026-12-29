# Planned and built features

Each item lists what it does, the risks, and what changes in the code.

---

## Built (pending device restore test): study progress backup and restore

**Status:** built and unit-tested (200 tests pass). The backup part is working on the phone and
iPad. The delete-and-reinstall restore test was blocked: after the uninstall, iOS needs the
developer profile trusted again before the app launches.

**What is saved:** all decks (including archived), every card, each card's schedule state, and
every review log with its original IDs. Stored in the PRIVATE repo `rastawarlord/rasti-decks` as
`progress/rasti-progress.json`. It is never written to the public `rasti` repo.

**When:** on launch, after each deck backup, and from Settings > Back up decks now. It uploads only
when something changed.

**Restore:** on launch, only when the store has no decks and no reviews (a fresh install). Original
IDs are kept, so review logs still link to their cards. It runs before the CISSP seeds, so seeded
decks match restored ones by name and are not duplicated.

**Guards:**
- The repo must report `private: true` before every upload.
- An upload is skipped if the remote copy has newer activity or more reviews than this device.
- Files over 900 KB are not uploaded (GitHub's contents API limit), and the app says so.

**Not covered yet:** notes (`journal.json`) and voice notes. The existing deck backup saves
them, but the restore does not bring them back. Their local copy is in the Documents exports folder.

---

## Planned (not built): iCloud sync with CloudKit, after the Apple Developer account

**Blocked on:** the paid Apple Developer Program ($99 a year). This is the user's decision. Nothing
here is built until the account exists.

**Goal:** decks and study progress follow the user across iPhone and iPad, using the user's own
iCloud.

**Plan:**
1. Add the iCloud capability with CloudKit and a container (for example `iCloud.com.rastawarlord.rasti`).
   SwiftData's `cloudKitDatabase: .private(...)` option turns on sync for the existing models.
2. The schema already passes the CloudKit rules (`CloudKit schema compliance` test: no unique
   constraints, optional relationships, no Deny delete rule). Keep that test as the guard.
3. Conflicts: CloudKit uses last-writer-wins per record. A review written on both devices at once
   can lose one entry. Keep the GitHub backup as a second copy, and keep the "never overwrite newer"
   rule for it.
4. Seed duplicates: each device would seed its own deck IDs, so a second device can end up with two
   copies of CISSP. Fix by de-duplicating by deck name after sync, or by seeding on one device only.
5. Migration: turn sync on in a test copy of the store first. Check the counts before and after.
6. Test: two devices, edits made offline on each, then reconnect. Check no review is lost and no deck
   is duplicated.

**Risks to warn about before building:** the account costs $99 a year, and enabling sync moves the
user's data to iCloud. The local store must be backed up before the switch.

---

## Built: bundled decks persist through updates and reinstalls (top priority)

**Status:** built, in the 2026-12-29 build on iPhone and iPad.

**Goal:** the 8 CISSP decks are on the device and stay there, so they never need reloading.

**How it works:**
- The 8 deck files ship inside the app as `Rasti/Seeds/seed-cissp-*.json`.
- `DeckSeeder` runs on launch. Each seed is imported once and its file name is recorded in
  UserDefaults. A seed whose deck name already exists (for example, a deck imported by hand)
  is marked as handled and not duplicated.
- An update keeps the data store, so the decks stay. A reinstall over the app keeps the store
  too. A full uninstall deletes the store, and the seeds bring the 8 CISSP decks back on the
  next launch. Study progress on those decks is lost in that case, and your other decks are
  lost too unless they are in the GitHub backup.
- Deleting a seeded deck in Rasti is respected: the seed is not re-added.

**Not covered:** other decks (for example, the Claude Code deck) are only protected by the
existing GitHub backup, not by seeds.

---

## Built: deck import from the Files app (auto-import on launch)

**Status:** built. Replaces the plan below.

**How it works:**
- File sharing is on (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`), so the
  `Documents` folder shows under Files > On My iPhone > Rasti.
- `DeckAutoImport` runs on launch and when the app becomes active. It moves each deck JSON in
  `Documents` to `Documents/Imported` before reading it, so a file is never imported twice.
  Files that fail go to `Documents/Failed`.
- Copying files to the device over the cable uses
  `xcrun devicectl device copy to --domain-type appDataContainer --domain-identifier com.rastawarlord.rasti`.

**Wi-Fi:** not tested. The cable route was the one used.

---

## Planned (original write-up of the file-sharing feature, kept for reference)

---

## Deck import from the Files app via file sharing (planned for a future build)

**Status:** planned. Not built. Current import path is the in-app picker only
(Decks > More > Import Deck File).

**Goal:** load deck JSON files onto the iPhone or iPad over a USB cable, so they can be picked
in the Files app and imported without AirDrop or email.

**How it would work:**
1. Add to `project.yml` under the `Rasti` target's `info.properties`:
   - `UIFileSharingEnabled: true`, which exposes the app's `Documents` folder under
     Files > On My iPhone > Rasti.
   - `LSSupportsOpeningDocumentsInPlace: true`, so the picker can open files in place.
2. Regenerate the project with `xcodegen generate`, rebuild, and reinstall **over** the existing
   app. Do not uninstall: local decks live in `Library/Application Support/Rasti.store`, and
   uninstalling deletes them.
3. Copy deck files into the app's `Documents` folder with
   `xcrun devicectl device copy to --domain-type appDataContainer --domain-identifier com.rastawarlord.rasti`.
4. In Rasti, use Decks > More > Import Deck File and pick the file from On My iPhone > Rasti.

**Risks and trade-offs:**
- Anything in `Documents` becomes visible to anyone who can unlock the phone and open Files.
  Keep app data out of `Documents`. Rasti's real store is in `Library/Application Support`,
  which stays hidden.
- It changes the shipped app's configuration (Info.plist), so it needs a release note.
- Each import is still a few taps in the picker, so this does not remove the manual step.
- Imports only add decks (`DeckExchange.importDecks`). Existing decks are not overwritten.

**Acceptance check (future build):** existing decks and study history survive a reinstall; the
Files app shows the Rasti folder only with a deck file in it; a deck file imports and its card
count matches the source.

**Related:** `Rasti/Services/Backup/DeckExchange.swift` (format and import),
`Rasti/Views/Decks/DeckListView.swift` (importer wiring).
