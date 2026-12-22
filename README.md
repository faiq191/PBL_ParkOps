# PBL-ParkOps
## Semester 5 PBL Project "ParkOps"

### Member:
- Alif Ahnaf Hendrawan / 244107020224
- Eiyu Azizuly Efendi / 244107020181
- Faiq Razzan Afifie / 244107020214
- Nahda Auliya Raudhatunnisa / 244107020042
- Zid’Avwa Al Bari’i / 244107020083

### Android release builds

Build obfuscated release artifacts and retain the generated symbols privately for
the matching release so production stack traces can be symbolicated:

```shell
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
flutter build apk --release --obfuscate --split-debug-info=build/symbols
```

The Android release variant is not signed with the debug key. Configure a
production signing key before distributing an installable APK or app bundle.
Dependency versions are locked in `pubspec.lock`; CI enforces that lockfile and
runs OSV-Scanner against supported lockfiles, including Dart's `pubspec.lock`.
