# flutter_application_1

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Installable web app (PWA)

Build with `python3 tool/build_pwa.py`, then publish the contents of
`build/huggingface/` to a Hugging Face Static Space.
See [PWA setup and updates](docs/PWA.md) for installation, release steps,
and browser feature limitations.

## Android APK download (current distribution)

The public Space now distributes the native Android APK. See
[Android download and release instructions](docs/ANDROID_DOWNLOAD.md).
Use `flutter build apk --release` then `python3 tool/package_android.py`.
