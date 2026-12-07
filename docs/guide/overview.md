---
title: Overview
---

vphone-windows runs a full iOS 27 virtual iPhone in a normal window on x86-64 Windows, with graphics rendered by your GPU. It is an early proof of feasibility for people willing to make their own phone folder and work within the [tested limits](../compatibility.md). It has been tested on one machine.

You get an installer for the emulator, a window with phone controls, and tools for installing unencrypted apps. iOS is not included. WSL2 is needed to make the phone folder; the phone then runs natively on Windows.

Release 0.3.3 (2026-12-07) fixes phone creation on clean Ubuntu and leaves the first start
to Windows. The maker made a phone from nothing on one machine through several stopped and
resumed runs. One uninterrupted run and opening the copied folder on a second PC remain
unverified. See [Make a phone folder](phone-folder.md) for conditions and timings.

## Your setup path

1. Check [Requirements](requirements.md).
2. [Install](install.md) the Windows app.
3. Read [Why there is no ready-made phone](why-no-phone-image.md).
4. [Make a phone folder](phone-folder.md).
5. Follow [First start](first-start.md).
6. Learn [Daily use](daily-use.md).
7. [Install apps](install-apps.md).

```mermaid
flowchart TD
    A[Requirements] --> B[Install]
    B --> C[Why no phone image]
    C --> D[Make phone folder]
    D --> E[First start]
    E --> F[Daily use]
    F --> G[Install apps]
```

Use [Troubleshooting](troubleshooting.md) when a step fails and the [FAQ](faq.md) for common questions.
