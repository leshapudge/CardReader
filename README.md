# CardReader

iOS app for learning English vocabulary with flashcards — similar to Quizlet, built with SwiftUI.

## Features

- **Add Words** — build your deck with English words and Russian translations
- **Auto-translation** — Apple Translation suggests Russian translations while you type (EN → RU)
- **Start Learning** — swipe through cards in a Tinder-style session
- **Infinite Mode** — practice without stopping
- **Learn** — Quizlet-style rounds with multiple exercise types, progress tracking, and session resume
- **Mastery levels** — words move from *New* → *Practicing* → *Mastered* based on correct answers
- **Local storage** — your vocabulary is saved on device

## Requirements

- iOS 26.0+
- Xcode 26+ (Swift 5, SwiftUI)
- Real device recommended for Apple Translation (language packs)

## Getting Started

1. Clone the repository:

   ```bash
   git clone https://github.com/leshapudge/CardReader.git
   cd CardReader
   ```

2. Open `Cardreader.xcodeproj` in Xcode.

3. Select your **Team** under **Signing & Capabilities** (Personal Team is fine for development).

4. Choose a simulator or connect your iPhone, then press **Run** (⌘R).

### Running on iPhone

For a free Apple ID, install from Xcode and trust the developer profile:

1. Enable **Developer Mode**: Settings → Privacy & Security → Developer Mode
2. After installing from Xcode: Settings → General → VPN & Device Management → trust your Apple ID
3. Use Wi‑Fi or cellular when opening the app the first time

## Project Structure

```
Cardreader/
├── CardreaderApp.swift          # App entry point
├── ContentView.swift            # Home screen & navigation
├── AddWordView.swift            # Add words & word list
├── FlashcardsView.swift         # Swipe flashcards
├── WordCard.swift               # Card model & mastery levels
├── WordStore.swift              # Persistence & deck logic
├── WordTranslationService.swift # Translation availability checks
├── TranslationEngine.swift      # Apple Translation integration
├── TranslationLanguageGuideView.swift
└── Learning/
    ├── LearnModeView.swift      # Learn mode UI
    ├── LearnSessionCoordinator.swift
    ├── QuizRoundManager.swift
    ├── QuestionGenerator.swift
    ├── ProgressTracker.swift    # Session save/resume
    └── ...
```

## Tech Stack

- **SwiftUI** — UI and navigation
- **Observation** — `@Observable` state (`WordStore`)
- **Translation** — on-device EN→RU suggestions (iOS 18+ Translation framework)
- **UserDefaults** — vocabulary and learn-session persistence

## License

Private project. All rights reserved unless stated otherwise.
