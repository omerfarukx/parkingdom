# Parkingdom — Google Play Publishing Checklist

A step-by-step list to take Parkingdom from build to live on Google Play.
✅ = done for you in this repo · ⬜ = you need to do it (needs your Google account).

---

## 1. Assets (all ✅ — in `store/play/`)
- ✅ **App icon** 512×512 — `store/play/icon_512.png` (also baked into the app via adaptive mipmaps)
- ✅ **Feature graphic** 1024×500 — `store/play/feature_1024x500.png`
- ✅ **Screenshots** ×12 (1920×1080, 16:9) — `store/play/screenshots/01–12.png`
  - Play needs **2–8** phone screenshots minimum; upload 8 of the 12 you like best.
- ✅ **Store text** — `store/LISTING_EN.md` (English) + `store/LISTING_TR.md` (Turkish)

## 2. Signing (✅ configured)
- ✅ Release keystore created: `android/parkingdom-release.jks`
- ✅ `android/key.properties` + `android/app/build.gradle.kts` release signing wired up
- ✅ Keystore + key.properties are git-ignored (never commit them)
- ⬜ **BACK UP `parkingdom-release.jks` AND its passwords somewhere safe.**
  If you lose this file you can NEVER update the app again. (Password is in
  `android/key.properties`. Consider enabling Google Play App Signing on upload,
  which lets Google re-sign and protects you against key loss.)

## 3. Build the release bundle
```bash
flutter build appbundle --release
```
Output: `build/app/outputs/bundle/release/app-release.aab` — this is what you
upload to Play Console.

## 4. Google Play Console (⬜ — one-time)
- ⬜ Create a Google Play Developer account ($25 one-time) at
  https://play.google.com/console
- ⬜ **Create app** → name **Parkingdom**, Game, Free, default language English (US)
- ⬜ **Store listing** → paste title/short/full description from `LISTING_EN.md`;
  upload icon, feature graphic, screenshots
- ⬜ **Add Turkish (tr-TR) translation** → paste from `LISTING_TR.md`
  *(this is what makes you rank for “park etme oyunu”, “otopark”, etc.)*
- ⬜ **Category:** Simulation · **Tags:** Parking, Simulation, Casual
- ⬜ **Contact email:** farcapogame@gmail.com
- ⬜ **Privacy Policy URL:** https://omerfarukx.github.io/parkingdom/

## 5. Required Play compliance forms (⬜)
- ⬜ **Content rating** questionnaire → will come back **Everyone / PEGI 3**
  (no violence, no user content, no gambling)
- ⬜ **Data safety** form → *No data collected, no data shared* (matches the
  privacy policy). If/when you add ads later, update this to declare the ad SDK.
- ⬜ **Target audience & content** → General audiences (all ages ok)
- ⬜ **Ads** → currently **“No, my app does not contain ads.”**
  Change this to **Yes** once you integrate ads.
- ⬜ **App access** → All functionality available without special access
- ⬜ **Government apps / financial / health** → No

## 6. Release
- ⬜ **Production** (or start with **Closed testing** to get the required testers)
  → upload the `.aab` → review the release → **Send for review**
- ⬜ First review typically takes a few hours to a few days.

## 7. Technical notes (already correct in this repo)
- ✅ Application ID: `com.omerfaruk.car_parking`
- ✅ App label: **Parkingdom**
- ✅ Version: `1.0.0+1` (bump `version:` in `pubspec.yaml` for each update —
  the `+N` build number must increase every upload)
- ✅ `minSdk`/`targetSdk` follow Flutter defaults (target ≥ API 34, meets Play’s
  current requirement). Verify with `flutter build appbundle` output.
- ✅ Level progression locking is ON (screenshot-only unlock-all was reverted).

## 8. After you add ADS (later)
- ⬜ Add the AdMob SDK + your ad unit IDs
- ⬜ Set **Ads = Yes** and update the **Data safety** form (device IDs collected)
- ⬜ The privacy policy already contains an advertising clause — update the
  “Last updated” date when ads go live.

---

### What is NOT included / still up to you
- A Google Play Developer account + the $25 fee.
- Uploading and filling the Console forms (needs your login).
- Optional: a short **promo video** (YouTube link) — boosts conversion but not required.
- Optional: localized screenshots with Turkish captions (current captions are English).
