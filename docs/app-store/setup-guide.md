# App Store Connect & TestFlight Setup Guide

Step-by-step guide to register Playbox in App Store Connect, ship builds to TestFlight, and prepare for a public **Kids (Ages 5 & Under)** App Store release.

> **Why manual first?** Apple's App Store Connect API does not support creating a brand-new app record programmatically. Once you create the app record in the web portal (about 2 minutes), builds and uploads are automated.

---

## Step 1: Confirm the Bundle ID in Apple Developer Portal

1. Open **Apple Developer → Certificates, Identifiers & Profiles → Identifiers**:
   `https://developer.apple.com/account/resources/identifiers/list`
2. Confirm you are signed into Team **`SVZHR7Q497`**.
3. Check whether `com.embercitystudio.playbox` already exists (Xcode may have auto-created it during local device runs).
4. If it does **not** exist:
   - Click **+** → **App IDs** → **App**.
   - **Description**: `Playbox`
   - **Bundle ID**: **Explicit** → `com.embercitystudio.playbox`
   - **Capabilities**: leave all unchecked (Playbox is offline-first and requires no special entitlements).
   - Click **Continue** → **Register**.

---

## Step 2: Create the App Record in App Store Connect

1. Open **App Store Connect → Apps**: `https://appstoreconnect.apple.com/apps`
2. Click **+** → **New App**.
3. Fill in the modal using the values from [metadata.md](metadata.md#1-app-record-new-app-modal):
   - **Platforms**: `iOS`
   - **Name**: `Playbox` *(if Apple says the name is already taken, use `Playbox: Toddler Play Worlds` or `Ember Playbox` — the iPad Home Screen name stays `Playbox`)*
   - **Primary Language**: `English (U.S.)`
   - **Bundle ID**: select `com.embercitystudio.playbox`
   - **SKU**: `com.embercitystudio.playbox`
   - **User Access**: `Full Access`
4. Click **Create**.

---

## Step 3: Complete Privacy & Kids Category Setup

Even for TestFlight, filling these in now avoids blockers later:

1. **App Privacy** (left sidebar → *App Privacy*):
   - Click **Get Started** → select **No, we do not collect data from this app** → **Save**.
   - Add your hosted **Privacy Policy URL** (`https://andyhorn.github.io/playbox/` — see [Host the Privacy Policy on GitHub Pages](#host-the-privacy-policy-on-github-pages) below).
   - Click **Publish**.
2. **App Information** (left sidebar → *App Information*):
   - Set **Category** (`Games` or `Education`) and check **Made for Kids → Ages 5 & Under**.
   - Complete the **Age Rating** questionnaire (all `None` / `No` → `4+`).
   - **Content Rights**: answer **No** — all art, audio, and code are original or permissively licensed and bundled. Submission is blocked until this is answered.
3. **Kids Category Compliance Check (Guideline 1.3)**:
   - ✅ No third-party ads, analytics, or tracking SDKs (only `flame`, `rive`, and `shared_preferences`).
   - ✅ No in-app purchases or external links inside the app.
   - ✅ Export compliance declared in `ios/Runner/Info.plist` (`ITSAppUsesNonExemptEncryption = false`).
   - ✅ Privacy manifest bundled at `ios/Runner/PrivacyInfo.xcprivacy`.
   - ⚠️ **Future reminder**: If you ever add a clickable external link (like a web Privacy Policy link) *inside* the app itself, Kids Category requires an adult-level parental gate (e.g., a randomized multiplication prompt) rather than a press-and-hold gesture. Keeping external links out of the app entirely avoids that requirement.

---

## Step 4: Upload Your First Build to TestFlight

### Option A — Quickest First Upload (Local Mac)

1. Build the signed `.ipa` locally:
   ```bash
   ./tool/build_testflight.sh
   ```
   *(Pass a build number if uploading subsequent builds, e.g. `./tool/build_testflight.sh --build-number 2`.)*
2. Upload the build using either:
   - **Automatic upload via App Store Connect API Key** (recommended):
     1. In App Store Connect → **Users and Access → Integrations → App Store Connect API → Team Keys**, click **+** to generate a key with **App Manager** role.
     2. Download `AuthKey_<KEY_ID>.p8` once and save it to `~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8`.
     3. Run:
        ```bash
        ASC_KEY_ID=<KEY_ID> ASC_ISSUER_ID=<ISSUER_ID> ./tool/build_testflight.sh --upload
        ```
   - **Or drag-and-drop** the generated `build/ios/ipa/*.ipa` into Apple's **Transporter** app (or archive & upload directly from Xcode → *Product → Archive* with `ios/Runner.xcworkspace`).
3. In App Store Connect → **TestFlight**:
   - Wait ~5–15 minutes for Apple to finish processing the build.
   - Add yourself under **Internal Testing** (App Store Connect Users) — internal builds require **no Beta App Review** and install immediately via the TestFlight app on your iPad!

### Option B — Automated Upload via Codemagic

The workflow at [codemagic.yaml](../../codemagic.yaml) builds, signs, and uploads an iPad IPA to TestFlight using Codemagic's built-in **App Store Connect integration** and automatic code signing (`bundle_identifier: com.embercitystudio.playbox`). No `.p12` certificate or `.mobileprovision` secrets are needed in GitHub.

#### One-Time 1Password & Codemagic Setup

1. Store your App Store Connect API key in the **`playbox`** 1Password vault inside the **`apple`** note item (concealed fields):

| Field | How to get it |
| --- | --- |
| `ASC_KEY_ID` | Key ID of your App Store Connect API key (`App Manager` role). |
| `ASC_ISSUER_ID` | Issuer ID shown at the top of *Users and Access → Integrations → App Store Connect API*. |
| `ASC_PRIVATE_KEY_P8_BASE64` | Base64-encoded contents of `AuthKey_<KEY_ID>.p8`: `base64 -i AuthKey_<KEY_ID>.p8 \| tr -d '\n'`. |

2. In **Codemagic → Team/Personal Settings → Integrations → Developer Portal**, add an integration named **`Codemagic`** using that same Issuer ID, Key ID, and `AuthKey_<KEY_ID>.p8` file.
3. Add the `andyhorn/playbox` repository in Codemagic and run the **`TestFlight iOS`** workflow.

#### Versioning Strategy

- **Marketing Version (`CFBundleShortVersionString`)**: Controlled by `version:` in `pubspec.yaml` (e.g., `1.0.0`). Bump when preparing a new App Store release (`1.0.0` → `1.1.0`).
- **Build Number (`CFBundleVersion`)**: Must strictly increase for every upload under the same marketing version.
  - Local script: defaults to `pubspec.yaml`'s `+<build>` suffix, or pass `--build-number N`.
  - Codemagic: uses Codemagic's monotonic `$BUILD_NUMBER` automatically.

---

### Host the Privacy Policy on GitHub Pages

The workflow at [.github/workflows/pages.yml](../../.github/workflows/pages.yml) publishes **only** [privacy-policy.html](privacy-policy.html) (not the rest of `docs/`) to GitHub Pages whenever it or the workflow file changes on `main`, or when triggered manually.

1. In GitHub: **Settings → Pages → Build and deployment → Source** → select **GitHub Actions**.
   *(Note: on GitHub Free, GitHub Pages requires a public repository; GitHub Pro/Team/Enterprise supports private repos.)*
2. Merge or push `.github/workflows/pages.yml` to `main` (or run **Actions → Deploy Privacy Policy (GitHub Pages) → Run workflow**).
3. Verify both URLs load over HTTPS:
   - Privacy Policy URL: `https://andyhorn.github.io/playbox/`
   - Support URL: `https://andyhorn.github.io/playbox/#support`

---

### TestFlight-only distribution

Distribution is TestFlight-only: the `ios-testflight` workflow in [codemagic.yaml](../../codemagic.yaml) and the local `./tool/build_testflight.sh` path are the only ways to produce a distributable IPA, and promotion to the public App Store is manual in App Store Connect (see [Step 5](#step-5-promote-from-testflight-to-public-app-store)). There is no second, Ad Hoc distribution channel, and no local Ad Hoc build script or export-options file.

#### Manual external cleanup

The following live outside this repository and must be removed by hand, after the repository removal has merged (so no live workflow still needs them):

1. **Codemagic** — delete the `one-password` environment variable group, including its `OP_SERVICE_ACCOUNT_TOKEN` variable. Do not remove the App Store Connect / Developer Portal integrations used by the TestFlight workflow.
2. **1Password (`playbox` vault)** — delete the item holding the `playbox-ajh` service-account key. Keep the GitHub `OP_SERVICE_ACCOUNT_TOKEN` secret and its underlying 1Password service-account token untouched: release-please fetches its credentials through it, and the Codemagic copy may be the same token — deleting the Codemagic variable never requires revoking the underlying token.
3. **Google Cloud console** — revoke the service account's App Distribution Admin role for `playbox-ajh`.
4. **Google Cloud console** — delete the `playbox-ajh` project, including its distribution tester group (`family`) and its service-account key.
5. **Apple Developer** — remove any device profiles / UDIDs registered only for Ad Hoc distribution; keep the App Store / TestFlight signing profiles used by `ios-testflight`.
6. **Family iPads** — remove the Firebase one-time configuration profile installed when Firebase builds were first set up (Settings → General → VPN & Device Management); no Firebase builds will be sent after the workflow is deleted.

---

## Step 5: Promote from TestFlight to Public App Store

When ready for public release:

1. Host [privacy-policy.html](privacy-policy.html) at a live HTTPS URL.
2. Upload the tracked 13-inch iPad landscape screenshots from [`docs/app-store/screenshots/`](screenshots/) (`2752 × 2064` or `2732 × 2048`), in order, per [metadata.md](metadata.md#7-screenshots-checklist-ipad-only).
3. In App Store Connect → **iOS App → 1.0 Prepare for Submission**:
   - Upload iPad screenshots.
   - Paste Promotional Text, Description, Keywords, Support URL, and App Review Notes from [metadata.md](metadata.md).
   - Under **Build**, select your verified TestFlight build.
   - Set **Pricing and Availability** (Free, desired territories).
4. Click **Add for Review** → **Submit to App Review**.
