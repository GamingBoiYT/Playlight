# Playlight

A clean, simple app for streaming games from your PC. Works with Sunshine, Apollo and Vibepollo.

## Download

Get the file for your device from the [latest release](https://github.com/GamingBoiYT/Playlight/releases/latest).

| Device | File | First install |
|---|---|---|
| Android phone or tablet | `Playlight-android-arm64-v8a.apk` | Open it and allow the install |
| Fire TV Stick (and older 32-bit devices) | `Playlight-android-armeabi-v7a.apk` | Sideload with adb or a file app |
| Windows | `Playlight-windows-x64.zip` | Unzip into its own folder and run `Playlight.exe`. If Windows warns you: "More info", then "Run anyway" |
| Mac | `Playlight-macos.zip` | Unzip and move `Playlight.app` to Applications. The first time macOS blocks it: System Settings, Privacy & Security, "Open Anyway" |
| Linux | `Playlight-linux-x86_64.AppImage` | Make it executable and run it. Needs Ubuntu 24.04 or an equally new distro |
| iPhone / iPad | `Playlight-ios-unsigned.ipa` | Sideload with AltStore or SideStore |

## Updates

Android, Windows, Mac and Linux check this page for a newer release and install it.
Android asks you to confirm (newer versions of Android can stop asking after the first time).
The iPhone app tells you about a new version, but you have to sideload it again yourself.

## Releasing

Raise the number in `VERSION` and push to `main`. GitHub builds all the apps and publishes them.

The Android build needs two repository secrets, `PLAYLIGHT_KEYSTORE_BASE64` and
`PLAYLIGHT_KEYSTORE_PASSWORD` (the signing key, which is never stored in this repository).

## Credits and licence

Built on [Artemis](https://github.com/ClassicOldSong/moonlight-android) (Android),
[Moonlight Qt](https://github.com/moonlight-stream/moonlight-qt) (computers) and
[Moonlight iOS](https://github.com/moonlight-stream/moonlight-ios). GPL-3.0, see `LICENSE`.
The Inter font is used under the SIL Open Font License.
