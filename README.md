# Rasti

A spaced-repetition flashcard app for iPhone and iPad (iOS 17+), built with
100 % first-party Apple frameworks: SwiftUI, SwiftData, CloudKit,
Observation and Swift Testing.

* **Sync:** SwiftData mirrored to the user's private iCloud database, with
  automatic local fallback. No sign-in wall.
* **Card types:** Basic, Reversible, Cloze, Multiple Choice (+ Matching mode).
* **Study styles:** Classic flip with 4 buttons, swipe gestures, quiz,
  multiple choice, matching. All feed one SM-2 scheduler.

See [`docs/M1-Setup-and-Architecture.md`](docs/M1-Setup-and-Architecture.md)
for setup, folder layout and the reasoning behind the data model.

## Layout

```
Rasti/
  App/          entry point, constants
  Models/       SwiftData @Model types + plain value types
  Engines/      pure logic: SM-2 scheduler, cloze parser, quiz/distractors
  Services/     persistence container, JSON backup
  ViewModels/   @Observable screen state
  Views/        SwiftUI screens
RastiTests/     Swift Testing suites
```

## License

MIT. See [LICENSE](LICENSE).
