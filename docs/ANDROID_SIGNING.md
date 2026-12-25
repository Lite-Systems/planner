# Android release signing

The keystore and its passwords are never committed. Gradle reads them from
`android/key.properties`, which is ignored by git. Without that file, release
builds use the debug key: fine for local testing, rejected by Google Play.

## Local release builds

Put the keystore in `android/app/` and create `android/key.properties`:

```properties
storeFile=upload-key.jks
storePassword=...
keyPassword=...
keyAlias=upload
```

`storeFile` is relative to `android/app/`. In a properties file a backslash is an
escape character, so write `\\` for each backslash in a password.

## GitHub Actions

`Build Android AAB` needs these repository secrets and stops if any is missing:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Output of `base64 -i upload-key.jks` |
| `ANDROID_STORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_PASSWORD` | Key password |
| `ANDROID_KEY_ALIAS` | Key alias |

## Replacing the exposed key

`release-key.jks` and its passwords were committed to a public repository, so
treat that key as compromised even though it is no longer tracked. Create a new
key, then request an upload key reset in Play Console under **App integrity**.
Update the local file and the secrets once Google confirms the reset.
