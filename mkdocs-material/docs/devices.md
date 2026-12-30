# Mobile apps

On iPhone or iPad, get Skippy from the
[App Store](https://apps.apple.com/us/app/skippy-notes/id6829535007).

The commands below install it directly from a development machine instead,
with this repository and Flutter. They do not publish it to an app store.

## Android

Enable USB debugging, connect the device, then run:

```sh
cd app
flutter devices
flutter run --release -d <android-device-id>
```

## iPhone or iPad

Use macOS with Xcode, enable Developer Mode on the device, and select your
Apple signing team in `app/ios/Runner.xcworkspace`. Then connect the device:

```sh
cd app
flutter devices
flutter run --release -d <ios-device-id>
```

An app installed with a free Apple developer account needs refreshing every
seven days.
