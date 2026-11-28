# App Store release v2.0

Status: in-flight
Started: 2026-10-24
Source commit: ce58445
Record PR: #342
Record merged: yes

## Listing

- [x] English source reviewed
- [x] Resolved metadata validated and reviewed
- [x] Editable App Store version 2.0 confirmed
- [x] Metadata uploaded or deliberately unchanged

Metadata note: Uploaded 2026-10-24, all locales, no errors. Re-uploaded 2026-11-27 to 2.0 from PR #449 (Checklist term aligned with the app in 35 storefronts): 50 locales, no errors.
Screenshots: Reviewed run `20261104T153913Z-34f31b45` (source 4ca0bc8) uploaded to 2.0 on 2026-11-04, replacing the 2026-10-26 run; all 50 locales now hold an APP_IPHONE_67 set of 2 and an APP_IPHONE_DUO set of 2, with processing, checksums and order verified. The 49-locale push stopped before sorting, with 4 assets still processing; sorting those locales and a subset retry of en-AU, es-ES, ur-PK completed it.

## Candidate

- [x] Spec drift sweep clean or fixed
- [x] Release candidate uploaded to TestFlight
- [x] Version/build PR opened
- [x] Version/build PR reviewed and merged
- [x] Exact candidate installed and tested

Spec sweep: 2026-11-23 at 223edff, no drift affecting the binary; doc fixes and the App Privacy label step in #422. Re-run 2026-11-28 at 0d8bb54 for build 3: clean, privacy manifest unchanged, App Privacy label needs no edit.
Version: 2.0
Build: 3 (reused ordinary TestFlight upload; replaces build 1)
Binary source commit: 0d8bb54
Fastlane recovery record: `tmp/releases/20261128T190540-56742/release.json` (status `committed` per #463; no longer on disk in this clone)
Upload result/date: uploaded 2026-11-28 by `fastlane ios beta`, build-number bump merged as 26de5cf (#463). The only diff from 0d8bb54 to 26de5cf is that `CURRENT_PROJECT_VERSION` bump.
Entitlements: build 3's exported `.ipa` was not retained, so its signed entitlements were not read. Accepted by the user on 2026-11-28 on substitute evidence: the entitlements file, `Info.plist`, Fastfile, and signing build settings are unchanged from build 1's source (223edff), whose exported `.ipa` was verified (application-identifier `EDMB3Z5KAY.com.jimmyho.checklists`, iCloud container `iCloud.com.jimmyho.checklists`, CloudKit, `aps-environment` production, icloud-container-environment Production); and iCloud sync worked across devices on the TestFlight install of build 3.
Superseded candidate: build 1 (223edff, #423), made stale by later app changes. Build 2 (#453, source 151e919) was an ordinary TestFlight upload, never recorded as a candidate.
Version/build PR: #423 (build 1); #463 (build 3)
Test result/date: 2026-11-28, user updated their App Store install to 2.0 (3) via TestFlight and smoke-tested it; existing data and iCloud sync to another signed-in device confirmed.

## Submission

- [x] App Privacy label in App Store Connect matches `core-docs/analytics-spec.md` §Published disclosures
- [x] Exact tested build attached in App Store Connect
- [x] Submitted manually
- [ ] Approved and released

Submitted: 2026-11-28, build 2.0 (3)
Released: —
Review/status note: App Privacy label checked and build 2.0 (3) attached to version 2.0 by the user, 2026-11-28; submitted for review the same day, awaiting Apple's decision.
