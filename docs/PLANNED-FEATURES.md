# Planned and built features

Each item lists what it does, the risks, and what changes in the code.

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
