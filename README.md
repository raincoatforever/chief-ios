# Chief — iOS

> Your first chief of staff. A voice-first email client that empties the inbox by default and only ever asks for your judgment on the things only you can decide.

SwiftUI implementation of the [Chief product spec](.vibe-attachments/c456f553-004a-4ed4-b61c-880fca8e4b15_chiefproductspec.md), wired to **real Gmail via Google OAuth**.

---

## Run it

```bash
brew install xcodegen        # one-time
xcodegen generate            # writes Chief.xcodeproj
open Chief.xcodeproj         # build & run on any iOS 17+ simulator or device
```

> **Without Google OAuth set up the app still runs** — onboarding shows a clear "OAuth not configured" banner, and **"Preview the design without connecting"** drops you into the seeded mock data so you can explore every screen.

## Connecting Gmail (real data)

Google's OAuth requirements mean this is a one-time setup nobody can skip — but it's only fifteen minutes.

### 1. Create the Google Cloud project

1. Open [console.cloud.google.com](https://console.cloud.google.com) → top bar → **New Project** (or reuse one).
2. **APIs & Services → Library** → search **Gmail API** → **Enable**.

### 2. Configure the OAuth consent screen

1. **APIs & Services → OAuth consent screen**.
2. **User type:** External → Create.
3. App info: app name `Chief (dev)`, your email as User support + Developer contact.
4. **Scopes:** add
   - `https://www.googleapis.com/auth/gmail.readonly`
   - `https://www.googleapis.com/auth/gmail.compose` *(allows drafts; v1 never sends)*
5. **Test users:** add the Gmail account(s) you want to sign in with. Up to **100 testers** is fine without further review.

> Both Gmail scopes are *restricted*. Going beyond test users (i.e. public launch) requires Google's **CASA assessment** — spec §10 calls this out as a multi-week gating item. Test mode covers all development.

### 3. Create the iOS OAuth client

1. **APIs & Services → Credentials → Create credentials → OAuth client ID**.
2. **Application type:** iOS.
3. **Bundle ID:** `com.lastbyte.chief` (must match `project.yml`).
4. Copy the client ID — looks like `123456-abcdefg.apps.googleusercontent.com`.

### 4. Wire it into the app

Open **`Chief/App/Config.swift`** and paste the client ID:

```swift
static let googleClientID: String = "123456-abcdefg.apps.googleusercontent.com"
```

Open **`Chief/Resources/Info.plist`** and replace the placeholder URL scheme with the **reversed** form (just swap the order of the two parts of the ID):

```xml
<string>com.googleusercontent.apps.123456-abcdefg</string>
```

Rebuild. The onboarding's "Sign in with Google" button turns green; tapping it launches the real Google sign-in sheet.

---

## What works on real data

After sign-in the app calls `gmail.googleapis.com/gmail/v1/users/me/threads` and rebuilds the four surfaces from your actual inbox:

| Surface | Driven by |
|---|---|
| **Brief** | Live counts in the narrative; greeting uses your Google given-name |
| **Queue** | Latest inbox threads where the last message is from someone else become decision cards; thread context + sender → AI polish prompt |
| **Ledger** | Heuristic derivation: *Owed to you* = sent thread + no reply for 48h+; *You owe* = inbound thread + you haven't replied |
| **Brain → Account** | Signed-in name/email, Refresh inbox, Sign out |
| **Voice reply "Save draft"** | `gmail.drafts.create` with RFC822 MIME, threaded via `In-Reply-To` + `References` + `threadId`. The draft lands in your Gmail Drafts folder for you to review and send manually — Chief never sends anything itself. (Spec §8 Tier-1.) |

Sign out drops cleanly back to the seeded preview data, so the UI is never broken.

## Adding your OpenAI key — what happens

**Brain → API key → paste → Save & verify** does three things:

1. Stores the key in the iOS Keychain (`AccessibleAfterFirstUnlockThisDeviceOnly`)
2. Hits `GET https://api.openai.com/v1/models` to confirm the key authenticates. If it does, you see "Verified — key is live" inline and a ✓ badge next to the key in Brain. If OpenAI rejects it (`401`, billing issue, etc.), you see the provider's actual error message verbatim — no guessing.
3. From that point on, every **Refresh inbox** runs your real Gmail threads through `gpt-4o-mini` to populate:
   - **`obligation.stakes`** (low / medium / high)
   - **"Chief recommends ..."** one-line action on the decision card
   - **A pre-drafted reply** in your voice — drops into "Reply by voice" as the fallback, or sits on the decision card ready for "Save Chief's draft"
   - Optionally a short action-oriented **title** that overrides the email subject

`response_format: json_object` forces strict JSON parsing so we never have to grep model output. Concurrency capped at 4 in-flight calls during ingest.

## What's explicitly *not* in this build (spec §11)

Each of these is real, multi-week engineering, not UI work, and the architecture leaves seams for all of them:

- **Nano-model classification + obligation clustering** (spec §6). Today the ingestion layer (`Services/Ingestion.swift`) groups threads with a heuristic; replace `Ingestion.run(...)` with a real `LLMProvider.classify(...)` pass when ready.
- **Voice profile learning** from your `Sent` folder.
- **Push from Gmail watch + Cloud Pub/Sub**. Today we ingest on launch + manual refresh; a backend Pub/Sub subscriber that pings the app would slot in via the same `Ingestion` entry point.
- **CASA security assessment** — required to publish past 100 testers (Google's clock, not yours).
- **Calendar / Contacts** — the spec calls these out as v1 sources for scheduling and identity. EventKit / Contacts can be added behind the existing `Person`/`Obligation` shape without rework.
- **App icon** — placeholder; designed icon TBD.

## Architecture

```
Chief/
├── App/
│   ├── ChiefApp.swift            @main, GIDSignIn config + URL callback
│   ├── AppState.swift            @Observable store; auth + ingest + send orchestration
│   └── Config.swift              googleClientID + scopes (the only thing you edit)
├── DesignSystem/                 ChiefColors, ChiefTypography, ChiefAnimations
├── Models/                       Domain types (Obligation, LedgerEntry, …), SeedData
├── Services/
│   ├── GoogleAuth.swift          GIDSignIn wrapper — sign-in / restore / token refresh
│   ├── GmailClient.swift         REST client (URLSession) + MIME walker + sender
│   ├── Ingestion.swift           Gmail threads → Obligations + Ledger derivation
│   ├── LLMProvider.swift         Protocol + MockLLMProvider
│   ├── AnthropicLLMProvider.swift  Claude Sonnet 4.5 adapter (used once an API key is saved)
│   ├── KeychainService.swift     Generic-password storage for the LLM API key
│   └── SpeechRecognizer.swift    SFSpeechRecognizer wrapper for voice reply
├── Views/
│   ├── Onboarding/               ConnectGmailView (first-run sign-in gate)
│   ├── Brain/                    BrainView + AccountCard (signed-in/out states)
│   ├── Brief/  Queue/  Ledger/   Surfaces from the prototype
│   ├── Voice/                    VoiceReplySheet — listen → polish → result → send
│   ├── Sheets/                   ReviewDraft, WhyThis, Snooze, ThreadDetail
│   └── Components/  Root/        Reusable components + tab bar
└── Resources/                    Info.plist (URL scheme + usage strings), Assets.xcassets
```

### Provider-agnostic LLM layer

Spec §6 calls for a thin model router so today's cloud key can become an on-device adapter tomorrow without touching product code. The whole app talks to `LLMProvider.polish(...)`. There are two adapters today (`MockLLMProvider`, `AnthropicLLMProvider`); drop in a `LocalLLMProvider` later for the on-device tier.

### Key storage

- The **Gmail OAuth token** lives in Keychain via the GoogleSignIn SDK (no extra work).
- The **LLM API key** (Anthropic) lives in Keychain via `KeychainService` — `kSecClassGenericPassword` with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. Nothing in the binary.

### Launch arguments (useful for screenshots)

| Flag | Effect |
|---|---|
| `-initialTab brief\|queue\|ledger\|brain` | Open straight to a tab |
| `-openVoice 1` | Open Queue + voice reply sheet |
| `-skipOnboarding 1` | Skip the Connect Gmail screen (preview data) |

## Tested on

- Xcode 16.2 · Swift 6.0
- iPhone 16 Pro simulator (iOS 18.2) — Brief, Queue, Ledger, Brain, voice sheet, onboarding all verified visually
