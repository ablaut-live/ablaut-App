# App Privacy answers (App Store Connect)

The record of how the App Store privacy label was answered, and why. Keep it
current: the label is a statement Apple can act on, and an inaccurate one is
grounds for rejection or removal.

Answers can be changed at any time without shipping an app update.

## What to enter

App Store Connect > the app > **App Privacy**.

| Field | Value |
| --- | --- |
| Privacy Policy URL | `https://github.com/ablaut-live/ablaut-App/blob/main/PRIVACY.md` |
| User Privacy Choices URL | leave empty — optional, and there is nothing to choose |
| Do you or your third-party partners collect data from this app? | **No** |

Then press **Publish**. Answering is not enough; until it is published, review
stays blocked. Publishing needs an Account Holder, Admin or App Manager.

The label then reads **Data Not Collected**.

## The test being applied

Apple defines collection as transmitting data off the device in a way that lets
you or your third-party partners access it *for longer than is necessary to
service the request in real time*. Transmitting is not collecting; retaining
is.

"Third-party partners" means analytics tools, ad networks, SDKs and vendors
whose code is in the app — not a server that somebody else operates.

## Category by category

| Apple category | Answer | Why |
| --- | --- | --- |
| Contact Info | Not collected | No accounts, no sign-up, no email or phone anywhere in the app |
| Health & Fitness | Not collected | No such feature |
| Financial Info | Not collected | No purchases, no payments |
| Location | Not collected | No location permission is declared in `Info.plist` and none is requested |
| Sensitive Info | Not collected | No such feature |
| Contacts | Not collected | The address book is never read |
| User Content — Audio | **Not collected** | See *Audio* below |
| User Content — Photos or Videos | Not collected | A chosen image is decoded on the device to read a QR code, then discarded. Nothing is uploaded |
| User Content — Other | Not collected | Saved channels and listener passwords stay on the device |
| Browsing History | Not collected | No browser, no history |
| Search History | Not collected | No search |
| Identifiers | Not collected | No user ID, no device ID, no advertising identifier |
| Purchases | Not collected | None |
| Usage Data | Not collected | There is no analytics SDK in the app |
| Diagnostics | Not collected | There is no crash or performance reporting in the app |
| Surroundings | Not collected | No such feature |
| Other Data | Not collected | — |

## Audio, the one that needs the argument

In speaker and translator mode the app captures the microphone and publishes it
to a LiveKit room on the ablaut server named in the link
(`livekit_speaker_service.dart`, `setMicrophoneEnabled(true)`). Listeners hear
it live.

It is **not** collected, because nothing retains it:

- the app does not record it, buffer it to disk, or keep a copy
- ablaut-Studio has no recording or archiving feature. There is no egress, no
  object storage for media, and the HLS egress that once wrote segments was
  removed entirely
- LiveKit relays the packets and keeps nothing

So the audio exists only for as long as it takes to deliver it in real time,
which is exactly the line Apple's definition draws.

When listening — what nearly every user does — the microphone is never opened
at all.

## No tracking SDKs

Firebase (Core, Analytics and Crashlytics) was linked but never configured. It
was removed on 22 December 2026. `testflight.yml` fails if any of it comes back.

On Android the QR scanner uses Google ML Kit. It scans on the phone, but the
library reports its own usage statistics to Google. `AndroidManifest.xml`
removes the service that sends them. The iPhone app scans with Apple's Vision
framework instead.

## Report a problem

The home screen button opens a `mailto:` draft in the user's own mail app. The
app transmits nothing, the user sees the whole message, and sending it is their
choice, so the answer stays **No**. A form that posts to a server would change
that: Contact Info and Diagnostics would then be collected.

## What would make these answers wrong

Check this list before shipping any of them:

1. **Adding recording or archiving to ablaut-Studio.** Stored audio is retained
   beyond the real-time request, so User Content > Audio Data becomes collected
2. **Adding any analytics, attribution or crash SDK** to the app
3. **Adding accounts, profiles or sign-in** of any kind

The label and `PRIVACY.md` must always agree with each other and with the code.
