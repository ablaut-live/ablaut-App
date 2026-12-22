# Releasing the iOS app

iOS builds go to **TestFlight**, from the `TestFlight` workflow
(`.github/workflows/testflight.yml`), on every `v*` tag and on demand from
Actions.

Sideloading through AltStore was investigated and dropped. It cannot be made
to work for listeners: AltStore borrows the free development signature Apple
grants any Apple ID, so every single user needs AltServer running on their own
computer, paired with their own phone, and a re-signature every 7 days. That is
a signing constraint, not a hosting one, so no amount of hosting the `.ipa`
somewhere better would have fixed it.

## What has to exist in App Store Connect

Before the first upload can land:

- the bundle ID, registered under Certificates, Identifiers & Profiles
- the app record for that bundle ID
- an App Store Connect **Team** API key with the **Admin** role. An
  *Individual* key cannot use the provisioning endpoints, and a role below
  Admin cannot use cloud signing

No Mac, distribution certificate or provisioning profile is needed. The
workflow builds an unsigned archive and signs it at export with Apple's
cloud-managed certificate; Xcode creates the profile.

## Secrets

Set under Settings > Secrets and variables > Actions.

| Secret | Format |
| --- | --- |
| `APPLE_TEAM_ID` | the 10-character team ID, plain |
| `APPSTORE_API_ISSUER_ID` | plain |
| `APPSTORE_API_KEY_ID` | plain |
| `APPSTORE_API_PRIVATE_KEY` | **raw `.p8` contents**, `-----BEGIN PRIVATE KEY-----` lines and all. Not base64 |

All four must come from the same Apple account.

If any is missing, a `v*` tag **skips** the upload with a warning so that the
Android release is not affected. A manual run fails instead.

## Build numbers

The workflow sets the iOS build number to `<run number>.<attempt>`, so it goes
up on every run and re-run. The `+N` in `app/pubspec.yaml` is not used for
TestFlight builds. The version itself (`x.y.z`) still comes from there.

## Dependency floor: no private Apple APIs

App Store 0.3.5 (8) was **rejected under Guideline 2.5.1** for referencing a
non-public API:

```
RPSystemBroadcastPickerView.buttonPressed:
```

Nothing in this app calls that. It came from **flutter_webrtc**, which used that
private UIKit selector to open the ReplayKit screen-broadcast picker — a feature
ablaut does not use at all. Apple scans the binary's symbols, so an unused code
path in a dependency is still a rejection.

The fix is upstream, in **flutter_webrtc 1.6.0**:

> `[iOS] fix: replace the private RPSystemBroadcastPickerView buttonPressed:
> selector with public UIKit APIs, App Store review rejected binaries
> containing it (#2121)`

The catch is that **`livekit_client` pins `flutter_webrtc` to one exact
version**, deliberately, so that only one WebRTC-SDK pod ends up in the build.
flutter_webrtc therefore cannot be bumped on its own — the LiveKit version is
what decides it:

| livekit_client | pinned flutter_webrtc | private selector |
| --- | --- | --- |
| 2.8.1 (what 0.3.5 (8) shipped) | 1.4.0 | **present — rejected** |
| 2.10.0 | 1.6.0 | gone |
| 2.13.0 | 1.6.2+hotfix.3 | gone |
| **2.13.2 (current floor)** | **1.6.3** | gone |
| 2.14.0+ | 1.6.3 / 1.7.0 | gone |

`app/pubspec.yaml` holds `livekit_client` at `>=2.13.2 <2.14.0`. Two deliberate
choices in that line:

- **The floor is 2.13.2, not 2.10.0.** 2.13.2 also carries three Darwin
  crash/leak fixes from the 1.6.2 hotfix series and drops the compromised
  eMudhra CA root from the bundled TURN/TLS roots (CVE-2026-111943).
- **The ceiling excludes 2.14.0**, which delivers LiveKit's Rust core
  (`livekit_ffi`) as a bundled cdylib through Flutter Native Assets. That is a
  build-system change, not a dependency bump, and it has not been tried against
  this project's iOS signing setup. Raise the ceiling only together with an
  actual TestFlight build.

From 2.12.0 onward LiveKit requires **Dart 3.10 / Flutter 3.38**, so
`environment.sdk` is `>=3.10.0`. CI pins Flutter 3.44.6, which satisfies it.

### The CI guard

`app/scripts/check-ios-private-apis.sh` fails the build if an installed pod
references a private selector. It runs in two places:

- **`ios.yml`**, after every PR's iOS build — so a transitive bump that
  reintroduces one is caught by the pull request that causes it
- **`testflight.yml`**, after the signed IPA and before `altool` — so a release
  cannot leave for Apple with one in it

It flags a file only when that file mentions both the class and the private
selector, so an unrelated pod with its own public `buttonPressed` handler does
not trip it. Run it by hand after a local build with:

```sh
cd app && bash scripts/check-ios-private-apis.sh
```

Add to its `CHECKS` list whenever App Review names another symbol. One line per
`ClassName:selector`.

`ios.yml` also uploads the resolved `pubspec.lock` as an artifact
(`resolved-pubspec-lock`), because working out *which* dependency version
produced a rejection is most of the work.

### One regression to watch

flutter_webrtc 1.5.0 moved iOS/macOS onto the AVAudioEngine audio device
module, and upstream issue
[#2142](https://github.com/flutter-webrtc/flutter-webrtc/issues/2142) reports
that a **receive-only** iOS app can ask for microphone permission when the
audio session is torn down. There is no changelog entry fixing it as of 1.7.0.

It cannot crash ablaut — `NSMicrophoneUsageDescription` is declared, and
honestly so, because speaker mode publishes a microphone. The visible symptom
would be a *listener* seeing a microphone prompt on leaving a channel. Worth
watching on the first TestFlight build; it is not a reason to stay on a
rejected binary.

## After the upload

TestFlight is not automatic distribution:

- builds must clear **Beta App Review** before external testers see them — a
  full review on the first build of a version, usually not on later builds of
  that same version
- an internal group must exist before an external one can be created
- external testing allows up to **10,000** testers, invited by a public link
  that can be open to anyone or filtered by device and OS
- **builds expire after 90 days**, so a quarterly release is the minimum just to
  keep the app alive on testers' phones

That expiry is why TestFlight suits interpreters and staff, and why the App
Store proper is the answer for listeners: one review, then a permanent link and
no expiry.
