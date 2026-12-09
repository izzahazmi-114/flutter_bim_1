# Android APK download

The public distribution is now the native Android app, including the existing
camera recognition. The older PWA remains an optional development target.

## Public links

- Download page: https://izzah114-bim-sign.static.hf.space
- APK: https://huggingface.co/spaces/izzah114/bim-sign/resolve/main/downloads/bim-sign.apk?download=true

Requires Android 7.0 or newer. APKs do not install on iPhone.

## Private signing files — keep a secure backup

- `android/bim-sign-release.jks`
- `android/key.properties`

Public release certificate SHA-256 fingerprint:

```text
4b14199ef5f8e676cac56620f2357d6d430e24eeeb497133fee8798765e88819
```

Both are excluded from Git. Back up both to a secure private location outside
this computer. They are required to sign future updates for current users.
Never upload either file to Hugging Face or share it with app users.

The first public release uses a new release key, distinct from earlier debug
builds. Android cannot update a debug-signed installation with this APK. Sync
an existing account before removing a development build; unsynced local data
can be lost during uninstall. Future public versions use the same release key
and should be installed over the existing public app, without uninstalling.

## Build and package future updates

1. Increase the version and build number in `pubspec.yaml`. Public release
   1.1.3 uses build number 5; the next release must use a higher build number.
2. Build with the existing private signing files:

   ```sh
   flutter build apk --release
   python3 tool/package_android.py
   ```

3. Confirm the APK signature using Android SDK `apksigner verify --verbose
   --print-certs build/app/outputs/flutter-apk/app-release.apk` and ensure its
   certificate fingerprint matches the previous public release.
4. Upload only `build/android-download/` to the existing Static Space. The
   command below uses the authenticated project-local Hugging Face client:

   ```sh
   .dart_tool/hf-upload/bin/python - <<'PY'
   from huggingface_hub import HfApi
   HfApi().upload_folder(
       repo_id='izzah114/bim-sign',
       repo_type='space',
       folder_path='build/android-download',
       path_in_repo='',
       commit_message='Update BIM Sign Android download',
   )
   PY
   ```

The API uploads to the existing Static Space, avoiding a CLI repository
creation check. The folder contains the APK, checksum, release metadata and
download page; it contains no keystore or credentials. Updates are manual:
users revisit the same link, download the newer APK and install it over their
public app. No app-store or automatic APK update mechanism is implemented.

Do not publish `build/huggingface/` to this same Space unless you intentionally
want to replace the APK download page with the older web app again.
