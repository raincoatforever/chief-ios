# Chief — iOS

> Your first chief of staff. A voice-first email client that empties the inbox by default and only ever asks for your judgment on the things only you can decide.

This repo is the SwiftUI implementation of the [Chief product spec](.vibe-attachments/c456f553-004a-4ed4-b61c-880fca8e4b15_chiefproductspec.md), shaped to match the [voice-first prototype](.vibe-attachments/ae49fbfb-57c0-4521-89e6-b478141320a4_chiefprototype.html).

## Run it

```bash
brew install xcodegen          # one-time
xcodegen generate              # writes Chief.xcodeproj
open Chief.xcodeproj           # build & run on any iOS 17+ simulator
```

Or from the command line:

```bash
xcodebuild -project Chief.xcodeproj -scheme Chief \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' build
```

### Launch arguments (handy for screenshots / demos)

| Flag | Effect |
|---|---|
| `-initialTab brief\|queue\|ledger\|brain` | Open straight to a tab |
| `-openVoice 1` | Open the Queue and immediately present the voice reply sheet |

## What ships in this build

All four surfaces from the prototype are live and interactive against a seeded mock store:

- **Brief** — time-aware greeting, narrative with accent-highlighted counts, expandable Handled list, ledger nudge, fresh-brief refresh animation, triple-tap wordmark easter egg
- **Queue** — decision card (kick / title / context / recommendation / draft / Why-this sheet), mini drafted-and-waiting rows, breathing-sun Clear state with rotating copy after you resolve the last decision
- **Ledger** — Owed-to-you / You-owe columns, Chase + Send actions, animated strikethrough + slide-out on close, live closed-loops counter
- **Brain** — four-tier autonomy dial with live caption + trust note, provider/API-key form backed by **iOS Keychain**, model-tier table, on-device card

Plus the voice flow that's the spec's headline feature:

- **Voice reply sheet** — three stages (listening / polishing / result). Uses **SFSpeechRecognizer** on-device for real dictation; if a user declines mic/speech permission the sheet falls back to a simulated dictation track so the demo still flows. The polished output is produced by a swappable `LLMProvider` (Mock by default; Anthropic adapter wired up if you paste a key in Brain).

System pieces:

- Custom tab bar matching the prototype's typography/spacing
- Floating mic FAB for ad-hoc compose
- Toast + confetti success affordances
- Sheets: Voice reply, Review draft, Why-this (with staggered source reveal), Conditional snooze, Thread detail with AI summary

## Architecture

```
Chief/
├── App/                ChiefApp.swift, AppState.swift (the @Observable store)
├── DesignSystem/       ChiefColors, ChiefTypography, ChiefAnimations
├── Models/             Domain.swift, SeedData.swift
├── Services/
│   ├── LLMProvider.swift           protocol + MockLLMProvider
│   ├── AnthropicLLMProvider.swift  Claude adapter — used once a key is saved
│   ├── KeychainService.swift       generic password storage (Keychain)
│   └── SpeechRecognizer.swift      SFSpeechRecognizer wrapper
├── Views/
│   ├── Root/           RootView + ChiefTabBar
│   ├── Brief/          BriefView
│   ├── Queue/          QueueView, DecisionCard, MiniDraftRow, ClearStateView
│   ├── Ledger/         LedgerView
│   ├── Brain/          BrainView (dial + API-key form)
│   ├── Voice/          VoiceReplySheet
│   ├── Sheets/         ReviewDraftSheet, WhyThisSheet, SnoozeSheet, ThreadDetailSheet
│   └── Components/     Card, Chevron, Pill, Avatar, MicButton, FAB, ChiefButton,
│                       ScreenHeader, Toast, Confetti
└── Resources/          Info.plist, Assets.xcassets
```

### Provider-agnostic LLM layer

Spec §6 calls for a thin model-router so the cloud key today can become an on-device adapter tomorrow without touching product code. The whole app talks to `LLMProvider`, a one-method protocol (`polish(rough:context:recipient:fallback:)`). Today there are two adapters:

- `MockLLMProvider` — used by default; returns the canned polished draft after a short delay
- `AnthropicLLMProvider` — calls `claude-sonnet-4-5` via `/v1/messages` with the spec's drafting prompt, falls back silently on any error

When the on-device foundation models land, drop in a `LocalLLMProvider` adapter; nothing else changes.

### Keychain-backed API key

Per spec §10, the key never lives in the binary. `KeychainService` stores it as `kSecClassGenericPassword` with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. The Brain screen's masked `sk-···· abcd` indicator reflects what's currently in Keychain; "Remove stored key" is a real `SecItemDelete`.

## What is intentionally *not* in this build

These items from spec §11 are real, multi-week engineering tracks gated on external dependencies, not on UI work:

- **Gmail OAuth / CASA assessment** — Google review takes weeks of clock time. The data layer is structured around an `Obligation` model that the ingestion → classify → cluster pipeline (spec §6) will populate; today it's seeded from `SeedData`.
- **Calendar + Contacts ingestion** — the data shape is in place (`Person`, free/busy in `recommendation`), but the EventKit/Contacts integration is not.
- **Voice profile learning, retrieval index, profile (semantic) memory** — spec §7. Slot into the `LLMProvider` context bundle when implemented.
- **Push from Gmail watch + Pub/Sub** — backend work, not iOS.
- **On-device foundation models** — north star, dropped in as a `LocalLLMProvider` when iOS exposes it for general apps.
- **App icon** — placeholder only; designed icon to be supplied.

## Tested on

- Xcode 16.2, Swift 6.0
- iPhone 16 Pro simulator (iOS 18.2) — Brief, Queue, Ledger, Brain all verified visually; voice sheet renders and correctly requests `NSSpeechRecognitionUsageDescription`
