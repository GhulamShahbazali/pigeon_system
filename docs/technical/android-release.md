# Android: a release for Google Play

> Package `com.pegions_fly.app.pegions_fly`. The app is already in the store, so an update must be signed with the same **upload key**.

## What the store asks for

| Rule | Where it is set |
|---|---|
| Target Android 16 (API 36), for every update since 2026-08-31 | `targetSdk` in `mobile/android/app/build.gradle` |
| 16 KB page size, from 2027-02-01 | Android Gradle plugin 8.5.1 or newer (`mobile/android/settings.gradle`) |
| A higher build number than the last upload | `version: x.y.z+N` in `mobile/pubspec.yaml`; `x.y.z` must equal `AppEnv.appVersion` |

## The key

`mobile/android/key.properties` (ignored by git, each developer makes their own):

```
storeFile=/full/path/to/the.jks
storePassword=
keyAlias=
keyPassword=
```

- With this file the release build is signed with the store key, without it with the debug key (testing only, the store refuses it).
- The alias is `key_alias_awais_developer`: its SHA-1 equals Play Console → App integrity → **Upload key certificate** (checked by the lead, 2026-12-30). Start from `key.properties.example`.
- Never put the keystore or its passwords in git or in a chat.

## Google sign-in

Every key that signs an app people use needs its SHA-1 in Firebase → Project settings → the Android app: the debug key, the upload key and Google's own **App signing key** (Play Console → App integrity). Without the last one, sign-in fails for everyone who installs from the store. Download `google-services.json` again afterwards.

## Build

```
cd mobile && flutter build appbundle --release
```

The file is `mobile/build/app/outputs/bundle/release/app-release.aab`. Upload it to **Internal testing** first and check sign-in, notifications and ads there.
