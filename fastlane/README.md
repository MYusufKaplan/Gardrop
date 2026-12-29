fastlane documentation
----

# Installation

Make sure you have the latest version of the Xcode command line tools installed:

```sh
xcode-select --install
```

For _fastlane_ installation instructions, see [Installing _fastlane_](https://docs.fastlane.tools/#installing-fastlane)

# Available Actions

## Android

### android internal

```sh
[bundle exec] fastlane android internal
```

Build release AAB and upload to Google Play track (default: internal; override with PLAY_TRACK=beta|production)

### android beta

```sh
[bundle exec] fastlane android beta
```

Build release AAB and upload to Google Play beta (closed/open testing)

### android release

```sh
[bundle exec] fastlane android release
```

Build release AAB and upload to Google Play production

### android store_listing

```sh
[bundle exec] fastlane android store_listing
```

Upload Google Play store listing metadata (fastlane/metadata/android). No binary upload.

----


## iOS

### ios beta

```sh
[bundle exec] fastlane ios beta
```

Build release .ipa and upload to TestFlight (set IOS_SUBMIT=1 to also submit for review)

### ios release

```sh
[bundle exec] fastlane ios release
```

Build release .ipa, upload to TestFlight, and submit App Store listing

### ios store_listing

```sh
[bundle exec] fastlane ios store_listing
```

Upload App Store listing metadata (fastlane/metadata/ios). No binary upload.

----

This README.md is auto-generated and will be re-generated every time [_fastlane_](https://fastlane.tools) is run.

More information about _fastlane_ can be found on [fastlane.tools](https://fastlane.tools).

The documentation of _fastlane_ can be found on [docs.fastlane.tools](https://docs.fastlane.tools).
