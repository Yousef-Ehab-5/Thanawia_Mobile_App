# Application identifiers: verification and configuration

Checked 3 Dec 2026. Proposed by you: Android `com.thanawia.app`, iOS `com.thanawia.app`, separate development identifiers.

## What was verified

| Check | Result | What it means |
|---|---|---|
| Google Play listing for `com.thanawia.app` | HTTP 404: **no app has this ID on Google Play today** | An ID is claimed by the first upload and is **permanent**; nothing reserves it until then |
| Apple App Store lookup for bundle ID `com.thanawia.app` (default and Egypt storefronts) | `resultCount: 0` | No published app uses it. Apple only assigns the ID when *you* register it in your developer account; I cannot see unpublished or other accounts' registrations |
| Domain `thanawia.com` (the reverse-domain basis of `com.thanawia.*`) | **Registered** (RDAP, Verisign): created 14 Aug 2025, expires 14 Aug 2030, registrar Global Domain Group LLC, name servers `ns1.neomcloud.net` and `ns2.neomcloud.net` | **I cannot tell whether it is yours.** Neither Google nor Apple checks it, so the identifiers work either way; but the reverse-domain convention means `com.thanawia.app` should belong to whoever owns `thanawia.com` |
| `thanawia.app`, `thanawia.net` | Could not be checked (the lookup service refused) | Check at your registrar |

### Namespace ownership requirements

* **Google Play** and **Apple** do not verify that you own the domain behind a package name or bundle ID. The first account to upload (Google) or register (Apple) holds it. Your Play and Apple developer accounts are therefore what "owns" the identifiers.
* **Verified links** (Android App Links, iOS Universal Links, needed to replace the development scheme `thanawia://auth-callback` before wide release) require a **domain you control**, because you must publish files on it (`assetlinks.json`, `apple-app-site-association`).
* **Decision for you:** if you own `thanawia.com`, use it for the dashboards, e-mail and links: nothing to change. If you do not, either (a) acquire it, or (b) pick a domain you own and keep `com.thanawia.app` anyway (legal and brand risk: another party owns the matching `.com`), or (c) choose identifiers under a domain you own. **Do not publish until this is settled**: the identifier cannot be changed after the first upload.

## What was configured (local, committed; nothing uploaded or registered)

| | Production | Development |
|---|---|---|
| Android application ID | `com.thanawia.app` (release default) | `com.thanawia.app.dev` for every **debug** build and for a development-environment **release** build (`THANAWIA_APP_ID_SUFFIX=.dev`, set by `tool/build/build_release.ps1`) |
| Android app name | Thanawia | Thanawia Dev |
| Android code package (`namespace`, `MainActivity`) | `com.thanawia.app` | same (the suffix changes only the installed ID) |
| iOS bundle ID | `com.thanawia.app` (Release and Profile) | `com.thanawia.app.dev` for Debug (`ios/Flutter/Debug.xcconfig`); tests `com.thanawia.app.RunnerTests` |
| iOS display name | Thanawia | Thanawia Dev |

Why it matters: a development build (which talks to the development project and may show demo content) now installs **beside** the real app and can never replace it or read its data.

**Verified:** the debug APK built with the new configuration reports package `com.thanawia.app.dev` and label "Thanawia Dev" (`aapt2 dump badging`); see the checklist (section S). **Not verified:** the iOS identifiers (no Mac; the first cloud build is the test), the release bundle (needs your upload key).

Known limits: the Flutter `profile` build type follows the release identity (it is for performance tests, not for distribution). The sign-in link scheme `thanawia://auth-callback` is the same for both identities, so a phone with both installed is asked which app to open for an e-mail link; install one at a time until verified links exist.
