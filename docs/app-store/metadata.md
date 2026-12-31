# Playbox — App Store Connect Metadata

Copy-pasteable fields for the Playbox App Store Connect entry (`com.embercitystudio.playbox`).

## 1. App Record (New App Modal)

| Field | Value | Notes |
| --- | --- | --- |
| **Platforms** | iOS | Project targets iPad only (`TARGETED_DEVICE_FAMILY = 2`). |
| **Name** | `Playbox` *(or fallback below)* | Max 30 chars. If `Playbox` is already taken on the App Store, try `Playbox: Toddler Play Worlds` (28 chars) or `Ember Playbox` (13 chars). The Home Screen icon label stays `Playbox` (`CFBundleDisplayName`). |
| **Primary Language** | English (U.S.) | |
| **Bundle ID** | `com.embercitystudio.playbox` | Registered under Team `SVZHR7Q497`. |
| **SKU** | `com.embercitystudio.playbox` | Internal-only identifier; not shown to users. |
| **User Access** | Full Access | Or Limited Access if managing team members separately. |

---

## 2. App Information

- **Subtitle** *(max 30 chars)*:
  `Calm, Ad-Free Toddler Play` *(26 chars)*
  *(Alternative: `Ad-Free Toddler Play Worlds` — 27 chars)*
- **Primary Category**: `Games` *(Secondary: `Education`)* — or Primary `Education` if you prefer the Education chart.
  - **Games Subcategories** *(optional)*: `Family` and `Casual`
- **Made for Kids**: **Checked — Ages 5 & Under**
- **Content Rights**: Does not contain third-party content (all art, audio, and code are original or permissively licensed and bundled).

---

## 3. Version Information (`1.0.0`)

### Promotional Text *(max 170 chars — editable anytime without a new build)*

> Calm, ad-free iPad play for toddlers: explore Fire Station, Dig Site, and Airplane Sky Worlds, sort shapes, color pages, and wind down gently—100% offline.

*(155 characters)*

### Description

> Playbox is a calm, ad-free, offline-first iPad playroom designed for 3-year-olds and toddlers. With an icon-only Home Hub and gentle storybook visuals, young children can explore independently—with no ads, no in-app purchases, no accounts, and no internet required.
>
> **Open-Ended Worlds**
> • **Fire Station**: Tap an alarm pin on the town map, drive the fire truck to the scene, and put out the fires at the cottage, bakery, or barn.
> • **Dig Site**: Break boulders, load the dump truck, and play with construction vehicles in a painted dig site.
> • **Airplane Sky**: Fly through drifting clouds, floating stars, and rainbow rings.
>
> **Guided Activities**
> • **Shape Sorter**: Match tactile shapes at your child's own pace with gentle feedback.
> • **Coloring**: Pick crayons and color inside-the-lines pages with soothing audio.
> • **Move & Go**: Follow friendly spoken and visual direction prompts.
>
> **Designed for Parents, Too**
> • **Parent Corner (behind a 3-second hold Parent Gate)**: Adjust Master Volume, toggle Ambient Soundscapes, and configure Activities without accidental toddler taps.
> • **Quiet Mode**: Softens sound effects and mutes loud alerts like sirens for calmer spaces.
> • **Wind-Down Timer**: Gently dims the Home Hub, Worlds, and Activities into a cozy evening palette with sleeping toys instead of abruptly locking the screen.
> • **100% Offline & Private**: Zero data collection, zero analytics, zero ads, and zero external links.

### Keywords *(max 100 chars, comma-separated, no spaces after commas)*

```text
toddler,preschool,kids,fire truck,dig site,airplane,coloring,shapes,offline,calm,no ads,3 year old
```

*(98 characters)*

### URLs

- **Privacy Policy URL**: `https://andyhorn.github.io/playbox/` *(also served at `https://andyhorn.github.io/playbox/privacy-policy.html`, deployed from [privacy-policy.html](privacy-policy.html) via [.github/workflows/pages.yml](../../.github/workflows/pages.yml))*
- **Support URL**: `https://andyhorn.github.io/playbox/#support`
- **Marketing URL** *(optional)*: leave blank or link to `https://andyhorn.github.io/playbox/`

### Copyright

`2026 Ember City Studio`

---

## 4. Age Rating Questionnaire

Answer **None** to every content frequency question and **No** to unrestricted web access, gambling, and user-generated content:

- **Resulting Rating**: `4+`
- **Made for Kids**: `Ages 5 & Under`

---

## 5. App Privacy (Nutrition Label)

- **Do you or your third-party partners collect data from this app?**
  → **No, we do not collect data from this app.**
- **Privacy Manifest**: Included in the app bundle at `ios/Runner/PrivacyInfo.xcprivacy` (`NSPrivacyTracking = false`, empty collected data types). Preferences (volume, Quiet Mode, Wind-Down settings) are stored strictly on-device via `UserDefaults` (`shared_preferences`).

---

## 6. App Review Information

- **Sign-in required**: **Unchecked** (no accounts or sign-in exist).
- **Contact Information**: Your name, email, and phone number.
- **Notes for App Review**:

> Playbox is a 100% offline-first, ad-free iPad play app for toddlers (Ages 5 & Under).
>
> • No account, sign-in, internet connection, in-app purchases, ads, analytics, or external links exist anywhere in the app.
> • The Parent Corner (local settings for Master Volume, Quiet Mode, Ambient Soundscapes, and Wind-Down Timer) is accessed via a 3-second continuous press-and-hold gesture on the Parent Gate button in the corner of the Home Hub.
> • All sounds and artwork are bundled locally.

---

## 7. Screenshots Checklist (iPad Only)

Because `TARGETED_DEVICE_FAMILY = 2`, **only iPad screenshots are required** (no iPhone screenshots needed). Apple scales 13-inch iPad screenshots down automatically for smaller iPads.

The current set is tracked in [`screenshots/`](screenshots/) — upload those in order. To re-capture, use the list below.

- **Required size (landscape)**: `2752 × 2064 px` (iPad Pro 13-inch M4) or `2732 × 2048 px` (iPad Pro 12.9-inch).
- **Suggested 5–6 screenshots** (capture from iPad Pro 13-inch Simulator with `Cmd+S`):
  1. Home Hub gallery (icon-only launch shelf)
  2. Fire Station (town map or active fire truck Alarm scene)
  3. Dig Site (dump truck & boulders)
  4. Airplane Sky (plane flying through clouds & rainbow rings)
  5. Shape Sorter or Coloring Activity
  6. Wind-Down evening mode or Parent Corner overlay (highlighting Quiet Mode & Wind-Down Timer)
