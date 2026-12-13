---
name: appstore-prepare-for-release
description: "Start or resume the file-backed App Store release record, routing metadata, TestFlight, and candidate work to the other appstore skills."
---

# Prepare an App Store release

Drive one release across sessions using a small record under `releases/`. Conversation memory is never the release state. Keep the workflow focused on metadata, one candidate binary, manual testing, and manual App Store Connect submission.

## Sync with `origin/main`

Before anything else, run `git fetch origin`. On `main`, fast-forward when behind (`git pull --ff-only`); uncommitted edits may stay, and if git refuses, stop and ask. On another branch, don't switch or merge: say how far it is behind `origin/main` and confirm before continuing. The appstore skills this one routes to skip their own sync step in the same session.

## Start or resume

1. Read `AGENTS.md`, `fastlane/SETUP.md`, and every `releases/app-store-v*.md` whose status is not `complete` or `abandoned`. If more than one is active, ask which is authoritative.
2. If resuming, re-read the record and continue at the first incomplete item. Update the record immediately after every external result or user decision.
3. For a new release, use a version already chosen in the user's instruction; otherwise ask after showing the current `MARKETING_VERSION`. Copy [assets/release-record.md](assets/release-record.md) to `releases/app-store-vX.Y.Z.md`, replace the placeholders, and record the start date and source commit. Persist the new record through `create-pr` and stop with that PR open. Resume only after a later `merge-pr` request has merged it, so the binary lane starts from a clean `main`. Create no large release-plan document.

## Workflow

1. Review the English listing source with the user. Use `appstore-push-metadata` to validate and prepare the resolved staging tree. Upload it only when the user asks; App Store Connect must already have an editable version matching the explicit version number.
2. Before the candidate, sweep the specs for drift: spawn one read-only subagent to check each `core-docs/` spec's contract tables and status claims against the code — in particular that `analytics-spec.md` §Allow-list, §Event catalog, §Property catalog, and §Published disclosures match what the app actually sends and declares in `PrivacyInfo.xcprivacy`. Fix what it finds through `create-pr` before cutting the build; record "spec sweep clean" or the fix PR in the release record.
3. Confirm code and copy are ready for a candidate. Use `appstore-push-release-build`; it sets the user-chosen marketing version and uploads the same binary to TestFlight. If considering a prior beta, apply that skill's provenance checks. Copy the lane recovery evidence into the release record.
4. After Apple processes the upload, have the user update their existing App Store install to the exact recorded version/build through TestFlight, keeping its local data. Ask them to smoke-test core checklist behavior and confirm existing data and iCloud-backed changes still appear on another signed-in device when available. Record the device/sync result, and the `Release commit` once the version/build PR has merged (see that skill's "After the version/build PR merges"). A failure means fix the issue and cut a new build; never relabel an older or different binary as tested.
5. The user manually attaches that exact TestFlight build to the editable App Store version, completes App Store Connect questionnaires, checks the App Privacy label against `core-docs/analytics-spec.md` §Published disclosures (the label is edited by hand and does not follow the manifest), and submits it for review. Record the submission date and status only after their confirmation.
6. On approval, rejection, or release, resume from the record. Preserve rejection text or a concise link/reference, decide the fix with the user, and route any new binary through `appstore-push-release-build`. Availability, release timing, phased release, and final submission remain manual.
7. When released and the user has completed their desired smoke check, tag the release, record the release date and tag, and mark the record `complete`. Mark cancelled attempts `abandoned` with a reason.

## Tag the release

Tag only after the user confirms the build is live on the App Store. Rejected or abandoned candidates get no tag.

- **Name:** `vX.Y.Z` from the marketing version, padding missing components with `.0` (`1.1` → `v1.1.0`, `2.0` → `v2.0.0`). The build number stays out of the name.
- **Target:** the record's `Release commit` (see `appstore-push-release-build` "After the version/build PR merges"), not a release-record commit. If it is missing, resolve it as that section describes first. Before tagging, confirm it belongs to the build that went live: `git show <release commit>:checklists/checklists.xcodeproj/project.xcproj | grep -m1 '"CURRENT_PROJECT_VERSION"'` must equal the record's `Build` (a release commit from before the project-format change, v2.0 and earlier, has `project.pbxproj` instead: read `CURRENT_PROJECT_VERSION` from that). If it doesn't (a re-cut left a stale field), resolve it again for the live build's PR.
- **Existing tag:** check both places before creating anything:
  - local: `git rev-parse -q --verify 'vX.Y.Z^{commit}'`
  - origin: `git ls-remote --tags origin 'refs/tags/vX.Y.Z' 'refs/tags/vX.Y.Z^{}'`. For an annotated tag the `^{}` line is the commit; a lightweight tag (such as `v1.0.0`) prints only the plain line, which is the commit, so never query `^{}` alone.

  If the tag exists and points at the release commit, push it if `origin` lacks it and change nothing else. If it points anywhere else, stop and ask; never delete, move, or force-push a tag.
- **Create:** an annotated tag, `git tag -a vX.Y.Z <release commit> -m "App Store release <version> (<N>), released YYYY-MM-DD."`, then `git push origin vX.Y.Z`. `<version>` is `MARKETING_VERSION` as-is (`2.0`, `2.0.1`) and `<N>` the build. Push the tag on its own, not through a PR.

Record `Git tag: vX.Y.Z` and tick the tag checkbox in the same record update that marks it `complete`.

For screenshots, route per AGENTS.md; record the reviewed run and, after an authorized upload,
its target version and result.

Translation is a separate workflow with its own skills, not a step here. If a release needs new or
changed copy, route it before the release rather than inside it: `translate-new-strings` for in-app
strings, `appstore-translate-metadata` for the listing, and
`appstore-generate-screenshot-seeding` when the demo content changed. `check_translations.py` and
`check_metadata.py` already gate the release paths, so a missed translation fails the gate or the
upload lane rather than shipping.

Do not add CloudKit deployment, automated submission, or monitoring work to this workflow unless
the user separately requests and scopes it.
