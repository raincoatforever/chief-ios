import Foundation

/// One-time setup for connecting Chief to Gmail.
///
/// 1. Go to Google Cloud Console → create a project (or reuse one).
/// 2. APIs & Services → Library → enable **Gmail API**.
/// 3. APIs & Services → OAuth consent screen:
///    - User type: **External**
///    - Add yourself (and any other testers) under **Test users**.
///    - Scopes: `https://www.googleapis.com/auth/gmail.readonly`,
///              `https://www.googleapis.com/auth/gmail.send`.
/// 4. APIs & Services → Credentials → Create credentials → **OAuth 2.0 Client ID** → iOS.
///    - Bundle ID: `app.chief.ios`
///    - Copy the iOS client ID (looks like `12345-abcd.apps.googleusercontent.com`).
/// 5. Paste it into `googleClientID` below.
/// 6. In `Chief/Resources/Info.plist`, find the `CFBundleURLSchemes` entry
///    and replace `REVERSED_CLIENT_ID` with the reversed form:
///    `com.googleusercontent.apps.12345-abcd`.
/// 7. Rebuild.
///
/// Until step 5 is done, "Connect Gmail" will surface a clear in-app error
/// and the app will keep showing the seeded preview data.
enum Config {
    /// e.g. "12345-abcdefghij.apps.googleusercontent.com"
    static let googleClientID: String = "1063459690464-b4f21pqkhdvv1mvvdk3a3ank436lhf5u.apps.googleusercontent.com"

    static var isGoogleConfigured: Bool {
        !googleClientID.isEmpty && googleClientID.hasSuffix(".apps.googleusercontent.com")
    }

    /// Gmail OAuth scopes we request.
    /// v1 is *drafts-only*: Chief writes replies into your Gmail Drafts folder
    /// for you to review and send manually. Nothing leaves your account from
    /// the app itself. `gmail.compose` is the minimum scope that allows
    /// drafts.create. (Spec §8 — Tier-1 default autonomy.)
    static let gmailScopes: [String] = [
        "https://www.googleapis.com/auth/gmail.readonly",
        "https://www.googleapis.com/auth/gmail.compose",
    ]
}
