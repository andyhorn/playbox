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
   - Add your hosted **Privacy Policy URL** (`https://andyhorn.github.io/playbox/` — see [Host the Privacy Policy on GitHub Pages](#host-the-privacy-policy-on-github-pages) below; remember to replace the placeholder support email before public launch).
   - Click **Publish**.
2. **App Information** (left sidebar → *App Information*):
   - Set **Category** (`Games` or `Education`) and check **Made for Kids → Ages 5 & Under**.
   - Complete the **Age Rating** questionnaire (all `None` / `No` → `4+`).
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

### Option B — Automated Upload via GitHub Actions

The workflow at [.github/workflows/testflight.yml](../../.github/workflows/testflight.yml) builds and uploads a signed TestFlight IPA on manual trigger (`Actions → TestFlight iOS → Run workflow`).

#### One-Time GitHub Repository Secrets

Add these secrets under **GitHub Repo → Settings → Secrets and variables → Actions**:

| Secret | How to get it |
| --- | --- |
| `APPLE_DIST_CERT_BASE64` | Export your **Apple Distribution** certificate + private key from Keychain Access as `.p12`, then run `base64 -i dist_cert.p12 \| pbcopy`. |
| `APPLE_DIST_CERT_PASSWORD` | The password you set when exporting the `.p12` file. |
| `APPLE_PROVISIONING_PROFILE_BASE64` | Create an **App Store Connect** distribution provisioning profile for `com.embercitystudio.playbox` in Apple Developer Portal, download `.mobileprovision`, then run `base64 -i Playbox_AppStore.mobileprovision \| pbcopy`. |
| `ASC_KEY_ID` | Key ID of your App Store Connect API key (`App Manager` role). |
| `ASC_ISSUER_ID` | Issuer ID shown at the top of *Users and Access → Integrations → App Store Connect API*. |
| `ASC_PRIVATE_KEY_P8` | Full contents of `AuthKey_<KEY_ID>.p8` (including `-----BEGIN PRIVATE KEY-----` lines). |

#### Versioning Strategy

- **Marketing Version (`CFBundleShortVersionString`)**: Controlled by `version:` in `pubspec.yaml` (e.g., `1.0.0`). Bump when preparing a new App Store release (`1.0.0` → `1.1.0`).
- **Build Number (`CFBundleVersion`)**: Must strictly increase for every upload under the same marketing version.
  - Local script: defaults to `pubspec.yaml`'s `+<build>` suffix, or pass `--build-number N`.
  - GitHub Actions: defaults to `${{ github.run_number }}` (or an optional manual input), guaranteeing monotonic build numbers automatically.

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

## Step 5: Promote from TestFlight to Public App Store

When ready for public release:

1. Host [privacy-policy.html](privacy-policy.html) at a live HTTPS URL (remember to update the placeholder support email first).
2. Capture 13-inch iPad landscape screenshots (`2752 × 2064` or `2732 × 2048`) per [metadata.md](metadata.md#7-screenshots-checklist-ipad-only).
3. In App Store Connect → **iOS App → 1.0 Prepare for Submission**:
   - Upload iPad screenshots.
   - Paste Promotional Text, Description, Keywords, Support URL, and App Review Notes from [metadata.md](metadata.md).
   - Under **Build**, select your verified TestFlight build.
   - Set **Pricing and Availability** (Free, desired territories).
4. Click **Add for Review** → **Submit to App Review**.
