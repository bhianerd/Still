# Still • Desk posture prototype

Open Still.xcodeproj in Xcode. Select your team on both targets and run Still on a physical iPhone (iOS 18+). StillWatch is bundled for a paired Watch (watchOS 11+). Install from the iPhone Watch app if automatic installation is off. The generated project is ready to use. If regenerating with XcodeGen, edit project.yml first.

## First connection

1. Pair the glasses with Meta AI. Accept the Still release invitation with the account used by the glasses and select Beta in Meta AI. TestFlight alone does not grant access. The signed build uses a registered Meta integration and an HTTPS universal link. For local testing set CLIENT_TOKEN privately in Xcode. For release set META_CLIENT_TOKEN in the protected testflight environment. Never commit the value.
2. Tap Connect glasses. Allow Bluetooth, Meta AI registration and notifications. Return to Still. If motion is unavailable, check the glasses firmware and Motion access, then reconnect. Device support and access have to be confirmed with real samples.
3. Look at your screen and tap Save upright angle. Hold for two seconds. Nod about 25° straight down and save again. This teaches Still which direction is down. Repeat if the frames fit differently.
4. Leave Still open during initial testing. It remembers calibration and attempts to reconnect on launch unless you stop monitoring. Locking the phone or switching apps can suspend streaming. A stalled stream invalidates the reading.

## How to test

Stay still for 20 seconds. Glance down briefly, return to center, and check the gauge resets. During a sustained downward tilt of 15° or more, the ring fills over 30 seconds. Expect one notification. Return below 11° to reset. The cooldown is three minutes per uninterrupted session. The daily count measures triggers, not confirmed delivery. To test notification routing lock the phone, wear an unlocked Watch and compare with foreground behavior. iOS chooses the destination.

Open Still on Watch to test wrist motion. Four-second windows of small acceleration bursts suggest typing and shorten settling to four seconds. A hint expires after 12 seconds. The wrist signal is optional, can mistake other motion for typing, and stops when the Watch app becomes inactive. Movement of the glasses pauses reminders. Reading, standing still and seated work can look alike. There is no seat sensor or direct shoulder measurement.

Motion is processed locally. Still stores calibration, monitoring preference and daily nudge counts. It does not record keys, audio, photos or video. The Watch sends a boolean hint and timestamp to the paired phone. Meta DAT analytics opt-out is set.

## Checks

Run from this folder on macOS:

    swiftc Shared/Detector.swift Shared/Registration.swift Tests/main.swift -o /tmp/still-check && /tmp/still-check

The tests use synthetic inputs. Validate thresholds and battery cost on real devices before relying on them.

[Meta Motion guide](https://github.com/meta/meta-wearables-dat-ios/blob/main/plugins/mwdat-ios/skills/motion/SKILL.md) • [Meta setup](https://github.com/meta/meta-wearables-dat-ios/blob/main/plugins/mwdat-ios/skills/getting-started/SKILL.md) • [Watch runtime limits](https://developer.apple.com/documentation/watchkit/using-extended-runtime-sessions)

## Cloud builds

Pull requests and main run tests and unsigned builds. For a beta, update the changelog and marketing version in the project, then choose **Actions → TestFlight → Run workflow** on main. The first manual workflow uses build 2, reserving 1 for the initial local archive. Re-running an uploaded tag skips the upload. Apple processes builds separately. Set the internal group's automatic distribution in App Store Connect. No App Store review is requested.

Only the testflight environment on main should have ASC_KEY (the raw p8), ASC_KEY_ID, ASC_ISSUER_ID and APPLE_TEAM_ID. Never paste them into a workflow or commit them.

After Apple finishes processing, choose **Actions → Public beta review** on main and enter the build number. This adds the build to Friends and requests external TestFlight review. It does not submit to the App Store. Keep the latest changelog entry aligned with the build being submitted.
