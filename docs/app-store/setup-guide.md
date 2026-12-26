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

### Firebase App Distribution (Direct iPad Install)

Use Firebase App Distribution alongside TestFlight for iPads that can't use TestFlight (e.g., child Apple IDs or Screen Time restrictions). No Firebase SDK is added to the app itself.

#### Firebase Project Details

- **Project ID**: `playbox-ajh` (`https://console.firebase.google.com/project/playbox-ajh/overview`)
- **iOS Bundle ID**: `com.embercitystudio.playbox`
- **Firebase iOS App ID**: `1:964955153297:ios:efc8438405fe461c4bb030`
- **Tester Group**: `Family` (alias: `family`)
- *(No `GoogleService-Info.plist` or `firebase_core` SDK needed in the app.)*

#### Remaining One-Time Setup

1. Open the invite link in **Safari** on your iPad (once you add your email to the `family` group in Firebase Console → **App Distribution**) to install Firebase's one-time configuration profile and capture its UDID.
2. Add that UDID under **Apple Developer → Certificates, Identifiers & Profiles → Devices** (Team `SVZHR7Q497`). This must happen **before** the first Codemagic build: the workflow creates the ad hoc provisioning profile for every *enabled* device registered there, and an iPad whose UDID is not registered yet will be rejected when installing the build. When a new device is added, just re-run the workflow to pick it up in a fresh profile.
3. On iPadOS 16+, enable **Settings → Privacy & Security → Developer Mode**.

#### Local Build & Upload

One-time CLI setup:

```bash
npm install -g firebase-tools
firebase login
```

Build and upload:

```bash
FIREBASE_APP_ID=1:964955153297:ios:efc8438405fe461c4bb030 ./tool/build_firebase.sh --groups family --upload
```

Uses [ios/ExportOptions-adhoc.plist](../../ios/ExportOptions-adhoc.plist) (`method: release-testing`, `teamID: SVZHR7Q497`) and [tool/build_firebase.sh](../../tool/build_firebase.sh).

#### Automated Upload via Codemagic

The `ios-firebase` workflow in [codemagic.yaml](../../codemagic.yaml) builds and signs an Ad Hoc IPA and publishes it to the `family` group. It runs automatically on every `vX.Y.Z` tag created by release-please (the GitHub webhook must be set up in Codemagic → Settings → Webhooks, with tag push events enabled); it can also be run manually.

Signing is **not** done via `ios_signing:` / Code signing identities: Codemagic only fetches certificates and profiles already uploaded there, and an ad hoc profile was never uploaded — so builds failed before any script ran. Instead, a build step runs `app-store-connect fetch-signing-files com.embercitystudio.playbox --type IOS_APP_ADHOC --create`, which fetches the Apple Distribution certificate and ad hoc profile, creating either if it does not exist yet (the profile covers all enabled devices registered in Apple Developer). That requires two one-time prerequisites below: a `CERTIFICATE_PRIVATE_KEY` and an **Admin**-role App Store Connect API key (an `App Manager` key cannot create certificates or provisioning profiles via the API).

The Firebase service account JSON lives in 1Password, not in Codemagic — the workflow fetches it at build time with the 1Password CLI and distributes with an explicit `firebase appdistribution:distribute` script step (authenticated via `GOOGLE_APPLICATION_CREDENTIALS`). The `publishing: firebase:` section cannot be used here: Codemagic validates it against pre-defined environment variables only, so a value set at run time via `$CM_ENV` is rejected as "not accessible" and no build starts.

1. In Google Cloud / Firebase Console, create a service account with the **Firebase App Distribution Admin** role and download its JSON key. Enable **Service Account Access** on the **`playbox`** vault first (Vault → Manage → Service Account Access), otherwise the service account in step 2 cannot read it. Store the key as a file attachment named **`playbox-ajh-firebase-adminsdk.json`** on a **`firebase`** item (a Secure Note works) in the **`playbox`** vault:
   - Reference: `op://playbox/firebase/playbox-ajh-firebase-adminsdk.json`
2. Create a 1Password service account with read-only (`read_items`) access to the `playbox` vault only. Save its token as the `service_account_token` field on the **`one_password`** item in the same vault — this is a storage/source-of-truth copy only; the workflow does **not** read this reference, it authenticates with the Codemagic variable copied by hand in step 3:
   - Reference: `op://playbox/one_password/service_account_token`
   - Service-account tokens can expire or be revoked. If builds start failing with an `op` authentication error, create a replacement token and update both the `one_password` item and the Codemagic `one-password` group below.
3. In **Codemagic → Environment variables**, create a group named **`one-password`** with:
   - `OP_SERVICE_ACCOUNT_TOKEN`: the service account token from step 2 (mark **Secure**).
4. Set up ad hoc code signing:
   1. Generate a certificate private key once, locally (keep the file safe — e.g. store it in the **`playbox`** 1Password vault — and never commit it):
      ```bash
      openssl genrsa -out ios_distribution_private_key 2048
      ```
   2. In **Codemagic → Environment variables**, create a group named **`code-signing`** (Secure) with `CERTIFICATE_PRIVATE_KEY` set to the full contents of `ios_distribution_private_key`, including the `-----BEGIN RSA PRIVATE KEY-----` / `-----END RSA PRIVATE KEY-----` lines. The build uses it to create and install the Apple Distribution certificate.
   3. Confirm the **`Codemagic`** Developer Portal integration (Team settings → Integrations → Developer Portal) uses an **Admin**-role App Store Connect API key. If it still uses the `App Manager` key from Step 4 above, generate a new Admin key in App Store Connect → Users and Access → Integrations → App Store Connect API, download its `.p8` once, and re-point the integration at it — otherwise the signing step fails with an API permission error on first run.
5. Run the **`Firebase App Distribution iOS`** workflow in Codemagic once manually to verify the 1Password fetch, signing, and Firebase upload. Then, as optional hygiene only (the workflow no longer uses it), delete any old `firebase` group / `FIREBASE_SERVICE_ACCOUNT` variable if one still exists.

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
