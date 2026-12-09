# BIM Sign PWA on Hugging Face

> The public Space now distributes the native Android APK. See
> [Android download instructions](ANDROID_DOWNLOAD.md). This document describes
> the optional older web build; publishing it would replace the download page.

## Build

Use the project's Flutter SDK (Dart 3.13.4 or newer, per `pubspec.yaml`):

```sh
python3 tool/build_pwa.py
```

This compiles the Flutter web release, creates a content-based release ID, and
writes **build/huggingface/**. The folder includes the Hugging Face README,
manifest, Bimo icons, installation UI, and a generated service worker.
Do not upload the source `web/` folder or use `build/web/` for production;
those don't include the generated release worker.

## Publish a Static Space

1. Create a Space at https://huggingface.co/new-space, selecting **Static**.
2. Upload the **contents** of `build/huggingface/` to the Space root, retaining
   subfolders. Include the generated `README.md`. Publish all files together
   in one commit to avoid serving a mixture of releases.
3. Open the direct HTTPS app URL (`https://<space-subdomain>.hf.space`). Copy
   the actual URL from your Space's menu; don't guess the subdomain.
4. Share that direct URL. The `huggingface.co/spaces/...` page embeds the app;
   installation should happen in the direct app window.
5. In Supabase Authentication → URL Configuration, set the public Site URL
   and allow appropriate authentication redirect URLs for the direct app
   origin. Use this origin consistently so the home-screen app and browser
   share the same local progress. Never put a Supabase service-role key or
   Hugging Face access token in the public build.

For large uploads, the Hugging Face CLI can upload the directory in a commit:

```sh
hf auth login
hf upload YOUR_USERNAME/YOUR_SPACE build/huggingface . --repo-type space
```

These commands are run by the publisher. No credentials belong in source code.

## Install

- Android / supported desktop browsers: open the direct URL, then choose
  **Install** in the app banner or browser menu. Browsers control when the
  installation prompt becomes available.
- iPhone/iPad: open the direct URL in Safari, choose **Share → Add to Home
  Screen** (and Open as Web App if offered).
- Already installed: launch BIM Sign from its home-screen icon.

## Publish updates

Run `python3 tool/build_pwa.py` again and upload the new folder contents to
**the same Space**. Any changed build file changes the release ID.

The browser downloads the new app shell in the background. The app displays
**Update now / Later** once the new worker has finished installing. Update now
activates it and reloads the page; users should finish their current lesson
first. Later leaves the current session running. Closing all app windows/tabs
also lets a waiting update activate. Checks run on reopening/returning to the
app, coming online, and every five minutes while visible. Browser caching,
network availability and platform scheduling can delay detection.

An update does not clear local preferences, accounts, coins or progress. Only
this app's old static-file caches are removed. The first install can use extra
data to download the Flutter rendering engine and fonts.

## Publish on GitHub Pages

The same PWA is also deployed to https://izzahazmi-114.github.io/flutter_bim_1/
by `.github/workflows/pages.yml` on every push to `main` (or run it by hand
from the Actions tab).

One-time setup: on GitHub, open **Settings → Pages** and set **Source** to
**GitHub Actions**. Pages on a private repository needs a paid GitHub plan.

To build the Pages version locally (served from `/flutter_bim_1/`):

```bash
python3 tool/build_pwa.py --target github-pages
```

The output is in `build/github-pages`. If Supabase sign-in sends email links,
add the Pages URL under Supabase **Auth → URL Configuration → Redirect URLs**.

## Browser limitations

- Native TensorFlow Lite and MediaPipe camera recognition are not browser
  implementations. Camera recognition and camera-based games need the native
  Android/iOS app; the web camera panel explains this. A browser camera/ML
  implementation is a separate feature.
- The app shell and previously loaded bundled assets can be cached offline.
  This is not a promise of full offline lessons. Login, cloud sync, friends,
  leaderboards, and uncached online content still require internet.
- Native scheduled reminders are disabled on web. Web push isn't implemented.
- Browsers may require a user tap before music or sound can play.

## Manual release checklist

Use a real HTTPS Space or localhost to check:

1. Launch from the direct URL and complete onboarding/login.
2. Install on Android and iPhone; reopen from the home-screen icon.
3. Confirm lessons, dictionary, shop, and account sync work on those devices.
4. Keep the old app open, publish a changed release, then return to the app.
   Choose Later and confirm no forced reload; choose Update now when finished.
5. Try two open tabs: accepting an update in one should prompt the other,
   not forcibly reload it during a lesson.
6. Reopen after losing connectivity: the cached shell should load, while
   network-only features still require reconnection.
7. Confirm camera pages show the mobile-app message, not a native-view error.

Documentation:
- https://huggingface.co/docs/hub/en/spaces-sdks-static
- https://docs.flutter.dev/platform-integration/web/initialization
- https://web.dev/learn/pwa/update
