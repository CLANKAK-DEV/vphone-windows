---
title: Why there is no ready-made phone
---

The project provides a Windows installer for the emulator and its own tools. It does not provide a ready-made **phone folder** or disk image containing iOS.

## The installer and the phone are separate

A phone folder contains Apple's iOS and firmware. Those are Apple's copyrighted software, and this project has no right to redistribute them. That is why there is no phone-folder download, and why no Apple software is included in the repository or installer.

This is the project's reasoning, not legal advice. The [Licensing](../LICENSING.md) page explains the licences of the emulator and tools. The repository's [legal and DRM research](https://github.com/atomsprout/vphone-windows/blob/main/docs/research-legal-and-drm.md) records further discussion and its uncertainties; it does not establish permission to run iOS in every situation.

## Your machine makes the phone

Instead, your own machine downloads the firmware directly from Apple's servers. The phone-creation script fetches the two files used by the tested configuration:

| File | Size | Use |
|---|---|---|
| iPhone17,3 iOS 27.0.1 (24A446) restore firmware | 12.3 GB | The iPhone system firmware |
| cloudOS 26.4 firmware | 1.2 GB | Source of the graphics driver |

The [phone-folder guide](phone-folder.md) gives the Apple download links and commands. The script downloads the files itself, restores and patches a disk image, and boots it once. You then use the resulting folder on Windows.

## What this means for you

You need WSL2 with Ubuntu 25.04 or later, a few hours, at least 100 GiB free in WSL and 70 GiB at the Windows destination. Firmware alone is about 13.5 GB, with tools and sources downloaded in addition. See [Requirements](requirements.md) for the measured setup time and what remains unverified.

The resulting phone folder stays on your machine. Please do not share built phone folders or ask other people for them in issues or Discord. Point people to [Make a phone folder](phone-folder.md) so they can build their own from Apple's downloads.

This separation also applies to apps: App Store packages are protected by FairPlay, and this project does not remove that protection. See [Install apps](install-apps.md) for the supported unencrypted packages.
