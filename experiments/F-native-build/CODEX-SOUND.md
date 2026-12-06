# Task: give the vresearch101 machine a sound device on Windows

You are working in a QEMU fork (`qemu-vphone`) that emulates Apple's virtual research iPhone
(`-M vresearch101`) and is built natively on Windows with MSYS2 CLANG64. iOS 27 boots and runs in
it. There is no sound: the machine has no audio device. Your job is the host/QEMU half of sound
output.

## What is known

- Read `CODEX-refs/virtio_sound.md` first (and `virtio_sound_microphone.md` for context). They are
  the upstream project's research notes on how the guest does audio on Apple's own hypervisor:
  a virtio sound device plus a guest-side audio plug-in. Extract from them exactly what the guest
  expects of the device: PCI vendor/device id, virtio device id, feature bits, config space,
  number of streams/jacks/channel maps, supported formats and rates, any Apple-specific quirks.
- This tree already has QEMU's standard `hw/audio/virtio-snd.c` and `virtio-snd-pci.c`, and audio
  backends `dsound` and `sdl` are compiled in (`build/config-host.h`).
- Existing Apple virtio devices in this fork show how the guest matches devices and how they are
  attached to the machine: `hw/vmapple/vusb-pci.c`, `hw/vmapple/power-source.c` (PCI 106b:1a07,
  written last week from the guest driver's disassembly), and `create_pcie()` in
  `hw/vmapple/vresearch101.c`. Apple's virtio PCI transport in the guest matches on the PCI
  vendor/device id; the machine sets `disable-legacy=on` globally.
- The launcher passes `-display none -monitor none` and no `-audiodev`.

## What to deliver

1. Whatever device the guest needs for audio output, attached by default to `vresearch101`
   (prefer reusing `virtio-snd` with the right ids/properties over a new device; write a new
   device only if the notes show the standard one cannot satisfy the guest, and say why).
2. A default audio backend on Windows so sound comes out without extra flags, and a machine
   property or documented `-audiodev` override to pick or disable it. No sound device and no
   backend must still boot.
3. It must build: `cd build && ninja qemu-system-aarch64.exe` under MSYS2 CLANG64
   (`D:\msys64\clang64\bin` and `D:\msys64\usr\bin` on PATH, `MSYSTEM=CLANG64`). No new warnings in
   files you touch.
4. A smoke check that needs no guest: start
   `build/qemu-system-aarch64.exe -M vresearch101,help` and a `-device <yours>,help`, and confirm
   the device is listed. Do NOT boot a VM image (you have none, and a boot needs firmware).
5. A short report as your final message: what the notes say the guest expects, what you changed
   (files), what is verified versus inferred, and what must be installed or configured inside
   iOS (the audio plug-in: name, where it comes from in the notes, how one would check it is
   present) for sound to actually play. Be explicit about anything you could not determine.

## Rules

- Keep changes minimal and in the style of the surrounding code. Comment the why, not the what.
- Do not touch `hw/virtio/virtio-vsock-user.c`, `hw/vmapple/power-source.c`, `accel/tcg`, or
  `target/arm`.
- Do not run `git commit` (git metadata is outside your sandbox). Do not delete build outputs.
- Linux builds of this fork must keep compiling: guard Windows-only code.
