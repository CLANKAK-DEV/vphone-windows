---
title: "Other devices: iPhone Duo, iPad, Apple TV, Apple Watch"
---

Research, 2026-12-07. Nothing here was run on Windows. It is based on the sources of the pinned
`vphone-linux` (with vphone-cli 2.17.1), our QEMU fork and app, and vphone-cli's own documentation of
that day.

## Short answer

Every device uses the same virtual board. The kernel and boot chain come from Apple's cloudOS 26.4
beta; only the system on top comes from the device's own firmware. So the emulator does not need a new
machine for each device. The work is in making the phone folder, the screen, and the input.

| Device | Tested by others | What is missing here | Outlook |
|---|---|---|---|
| iPhone Duo (iPhone19,4), iOS 27.1 | Linux: home screen, touch, fold and unfold | Nothing: works on Windows since 0.5.3 | Done |
| iPad mini (iPad16,1), iPadOS 27.0.1 | Mac: home screen. Linux: not tested | Its screen size in the Linux maker, then a first run | Likely |
| Apple TV HD (AppleTV5,3), tvOS 26.6 | Mac: boots. Linux: not tested | The Linux maker does not pass the `tvos` patch preset; remote control input | Possible, more work |
| Apple Watch (Watch7,18), watchOS 26.4 | Mac: boots | Its kernel must be linked with Apple's `kmutil`, which needs a Mac | Not without a Mac |

## iPhone Duo

Done in 0.5.3. The maker makes it, it starts on Windows, takes touches and folds; the
[changelog](https://github.com/atomsprout/vphone-windows/blob/main/CHANGELOG.md) says what was tested. What was known before:

- vphone-linux lists it as tested end to end, with its own firmware address and screen size. The
  instructions its system needs (CSSC) are in our QEMU fork, which is based on the same code.
- It must stay at 3x: at 2x its home screen mishandles touch. That is 1398 by 2034 pixels, 1.8 times the
  pixels of our present phone, so expect more graphics work.
- Folding is a request to the control service (`display.posture`: open, book, closed). When it is open
  the picture has to be turned a quarter; the window can do that since 0.5.2.
- The pairing is tied to iOS 27.1. Newer versions exist but nobody here has tested them.

## iPad

- vphone-cli supports eight iPads. The Linux maker lists only the iPad mini, and without its screen size, so it
  would make it with an iPhone's screen. The right one is 1488 by 2266 pixels at 2x. The maker's scale
  step assumes 3x devices and has to be checked too.
- That is 2.1 times the pixels of our present phone. The larger iPads have up to 3.5 times.

## Apple TV

- The Apple TV HD is the simplest: an ordinary firmware file of 5.3 GB and the same cloudOS as the
  iPhone. Apple publishes no such file for the Apple TV 4K; vphone-cli uses an update package instead.
- `create-vm.sh` prints the preset but does not pass it on, and the installer refuses tvOS without an
  explicit patch plan. The build number in its list is also not the one of the published file.
- tvOS is used with a remote. Arrow keys, Return and Escape have worked for others in setup screens, not
  in every version.

## Apple Watch

Its kernel is put together from parts and linked with the `kmutil` of a certain macOS version. The result
is Apple software, so we cannot link it once and distribute it. A user with a Mac could do it. Pairing a
watch with a virtual iPhone works on a Mac, with both on one network; our network was not looked at for this.

## In the app

- The maker has the device, the version and the name `ios27` fixed. They have to become a choice, with one
  folder per device.
- The launcher already reads the screen size from the phone folder (`gfx-res`). The window starts with the
  shape of the present phone and then follows the picture.
- The user supplies or downloads the firmware from Apple, as now. Nothing changes about what we
  distribute.

## Suggested order

1. iPhone Duo: done in 0.5.3.
2. iPad mini: the screen size, then a first run.
3. Apple TV HD, as an experiment.
4. Apple Watch: wait until its kernel can be linked without a Mac.

## Sources

- [vphone-linux](https://github.com/YahiaAngelo/vphone-linux): `README.md`, `docs/ADVANCED.md`, `docs/TOOLS.md`,
  `setup/create-vm.sh`, `setup/data/compatibility.json`
- vphone-cli: [compatibility](https://github.com/Lakr233/vphone-cli/blob/main/Documents/en/firmware/compatibility.md),
  [iPadOS guests](https://github.com/Lakr233/vphone-cli/blob/main/Documents/en/firmware/ipados.md),
  [firmware preparation](https://github.com/Lakr233/vphone-cli/blob/main/Documents/en/firmware/firmware-preparation.md),
  [tvOS](https://github.com/Lakr233/vphone-cli/blob/main/Research/Firmware/tvos_support.md)
