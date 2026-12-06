# vresearch101 audio output

`vresearch101` attaches QEMU's existing `virtio-sound-pci` by default, with
one output stream, zero jacks and zero channel maps. No new device or Apple
PCI ID is needed on the evidence available. The device is added after the
existing PCI devices to preserve their slot allocation.

## Host setup

No launcher flags are required, including with `-display none -monitor none`.
Realizing the device initializes QEMU's implicit audio backend. This Windows
build's `CONFIG_AUDIO_DRIVERS` is `dsound`, then `sdl`; QEMU tries those in
order and finally its silent `none` backend (an active SPICE audio backend
has priority). This uses existing portable QEMU audio code; no Windows API
calls or backend changes were added. Linux retains its configured backend
priority.

Append these options to the normal launcher arguments as needed:

```text
# Explicit DirectSound backend
-audiodev dsound,id=snd -M vresearch101,audiodev=snd

# SDL instead
-audiodev sdl,id=snd -M vresearch101,audiodev=snd

# Keep the guest device, discard its output
-audiodev none,id=snd -M vresearch101,audiodev=snd

# Omit the sound device; no implicit backend is opened by the machine
-M vresearch101,sound=off
```

Use these machine properties on the launcher's existing `-M` option. When
using `-audiodev`, set the matching machine `audiodev` property: `-audiodev`
suppresses QEMU's implicit backend list. If no implicit backend is available,
the machine warns and omits the sound device rather than failing startup.
`-nodefaults` also omits it unless a machine `audiodev` is supplied;
`sound=off` always omits it. An invalid explicit backend ID remains an error.
Other explicitly requested audio devices/backends retain normal QEMU behavior.

## Guest contract and limits of the evidence

Sources: [speaker notes](CODEX-refs/virtio_sound.md) and
[microphone notes](CODEX-refs/virtio_sound_microphone.md).

* The cloudOS research kernel has `AppleVirtIOSound` on
  `AppleVirtIOTransport`, `IOVirtIOPrimaryMatch=0x00191af4`, with
  `AppleVirtIOSoundUserClient`. This identifies virtio vendor `0x1af4`,
  device `0x19`. The notes do **not** explicitly give the PCI vendor/device
  pair or disassemble its PCI match. QEMU's modern transport supplies
  `1af4:1059` (`0x1040 + 0x19`); its suitability for this guest is inferred
  from the standard virtio match, not verified in a guest. The notes give
  no evidence for an Apple `106b:1aXX` sound device.
* The kernel user-client forwards standard `PCM_INFO`, `PCM_SET_PARAMS`,
  `PCM_PREPARE/START/STOP/RELEASE`, TX and RX requests. The transport has the
  standard control, event, TX and RX queues. No Apple wire extension is
  described. The notes give no required negotiated feature bitmap. QEMU
  offers `VIRTIO_F_VERSION_1` plus its normal transport/ring features,
  no sound-specific features, and PCM features zero. Legacy PCI is already
  disabled by this machine.
* The guest enumerates counts from `AVIOSoundJackCountKey`,
  `AVIOSoundStreamCountKey`, and `AVIOSoundChannelMapCountKey`, then queries
  each stream's 32-byte `virtio_snd_pcm_info`. No mandatory jack/map count
  or exact VZ config bytes are recorded. QEMU's config contains little-endian
  uint32 counts at offsets 0/4/8 (jacks/streams/chmaps), followed by zero
  controls at offset 12, without advertising `VIRTIO_SND_F_CTLS`. Here the
  counts are 0/1/0 and stream 0 is output. VZ's duplex example instead has
  input stream 0 and output stream 1; enumeration uses direction, not a
  hardcoded output stream ID. Microphone support is outside this change.
* The reference plugin requires rate bit 7 (48000 Hz); it chooses float32
  first (format bit 19), uses `channels_max`, and registers by direction.
  VZ input was observed with formats `0xa0020`, rates `0x480`, channels 1–2;
  those are observations, not required exact masks. QEMU supports float32
  at 48 kHz, channels 1–2, as well as S8/U8/S16/U16/S32/U32 and rates
  5512/8000/11025/16000/22050/32000/44100/48000/64000/88200/96000/176400/
  192000/384000 Hz. The plugin prefers float32; its HAL-side 44.1 kHz
  conversion does not require changing the virtio wire rate.

## Required iOS components

Stock iPhone 27 and cloudOS images do not supply the virtio HAL plugin.
Install the upstream project's `VPhoneVirtIOSound.driver`, built from
`VPhoneGuestComponents/VirtIOSound` using iOS AudioServerDriver. The notes
say `cfw install` / `cfw update-environment` install it as
`system-virtiosound-cfw-hal_plugin` at:

```text
/System/Library/Audio/Plug-Ins/HAL/VPhoneVirtIOSound.driver
```

The macOS `AppleVirtIOSound.driver` was the protocol reference, not the iOS
plugin to copy. The upstream plugin/source is not implemented by this patch.

Use the matching upstream guest environment update, including the
VirtualAudio speaker-route patches referenced in
`virtualaudio_speaker_route_throws.md`. The plugin selects UID `PuffinOutput`
and supplies `ProductIDOverride=8010` on iPhone/iPad; vphoned persists that
override. The older suggested value 198 is superseded (ringtone routing).
The notes also describe haptics/device-tree repairs for ringtone playback,
board audio tunings for iPad guests, and the later speaker-raw graph patches.
Installing the HAL bundle alone does not establish all those routes.

Inside the guest, check the bundle and its executable exist, then check
`ioreg -r -c AppleVirtIOSound -l` for the service and stream count. Check
audiomxd syslog for `com.vphone.audio/virtiosound`, `48000 Hz, 2 channels`,
and `published 1 virtio sound device(s)`. Inspect `/var/mobile/vpquery.log`
for plugin load, `PuffinOutput`/ProductID setup, and transfer counters after
playback. VirtualAudio should report `VA Init Status: 0`, without
`PRECONDITION FAILURE` or `VirtualAudio PlugIn is not initialized yet`.
Service discovery and these log checks are instructions for future guest
validation, not checks performed here.

## Validation

Built under MSYS2 CLANG64 with `ninja qemu-system-aarch64.exe`, with no new
compiler warnings. Help-only checks:

```text
build/qemu-system-aarch64.exe -M vresearch101,help
build/qemu-system-aarch64.exe -device virtio-sound-pci,help
build/qemu-system-aarch64.exe -device help
build/qemu-system-aarch64.exe -audiodev help
```

The machine properties, device registration, and dsound/sdl/none backends
are listed. No guest image was booted. Guest PCI matching, driver negotiation,
actual Windows sound output, and Linux compilation remain unverified.
