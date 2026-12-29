# Planned features (not built)

Items here are decided but not implemented. Each one lists what it does, the risks, and what
changes in the code. Move an item into `MILESTONES.md` when it is scheduled.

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
