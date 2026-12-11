# KeyGen — password generator

<img src="docs/flyer.png" alt="keygen flyer" width="420">

**[Download the Android APK](https://github.com/kwyankson10-crypto/keygen/releases/latest)**

Dark "cyber" password generator.

## Features
- Length 4–64 (slider + presets)
- Uppercase, lowercase, numbers, symbols; optional "avoid look-alikes"
- Uses `Random.secure()` and guarantees at least one character of each chosen type
- Live strength meter based on entropy bits
- Copy to clipboard; the clipboard is cleared after 60 s if it still holds the password
- Hide/show password; session-only recent list

## Security notes
- Only generator **settings** are saved. Passwords are never written to disk.

## Run
```
flutter pub get
flutter run
flutter test
flutter build apk --release
```
