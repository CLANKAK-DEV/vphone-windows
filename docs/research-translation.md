---
title: Can the ARM code run faster on x86?
---

Written 2026-12-08. A measurement of the translated code, a reading of upstream's unmerged work, and two
papers. The first steps were built the same day; [what they gave](#what-the-first-steps-gave) is at the end.

## It is already translated, not interpreted

QEMU turns ARM64 instructions into x86-64 machine code while the phone runs, keeps the result in a 2 GB
buffer and runs it directly. So the question is not whether to translate, but how good the translated code
can become, and what could be done in advance.

## What the translated code consists of

Test machine (i9-14900F, 0.5.5), iPhone 16 with iOS 27.0.1, soon after a start, Calendar, Notes and Settings
ended and opened in turn for 90 seconds. `info jit` in QEMU's monitor, before the run: 2.8 million blocks, on
average 18 bytes of ARM code (4.6 instructions) and 413 bytes of x86 code each, **22 times larger**.

About 60,000 samples that fell into translated code, sorted by the x86 instruction they landed on:

| What the instruction does | Share of translated code |
|---|---|
| Integer work, including flags, moves and some of the checks for the next block | 29% |
| Writing the phone's registers back to memory | 23% |
| Checking the software TLB before each memory access | 17% |
| Looking for interrupts, and the caches that find the next block | 16% |
| Reading the phone's registers from memory | 5% |
| Other memory, jumps | 6% |
| The phone's own memory access | 2% |
| Vector and floating-point work | 2% |

A sample can land a little after the instruction that cost the time, so these shares are approximate. Even so,
at most about a third of the translated code does what the app asked for. Together with the
[earlier profile](benchmarks.md#where-the-guest-cpus-time-goes-while-opening-an-app), where translated code was
58% of the busy time, that is roughly a fifth of all busy time.

The work is also spread very thin: half of the samples needed 15,600 different 64-byte cache lines, and
667 samples in a row (about a second) touched 554 different 4 KB pages. There is no small hot loop to
optimize. Code that is 22 times larger than the original has to be fetched through the processor's caches
all the time. How much time that costs was not measured.

## Ideas, and what each could give

The limits below are arithmetic on the two profiles: what would be saved if that part cost nothing. Real gains
are smaller.

| Idea | Removes | At most | Effort |
|---|---|---|---|
| Keep translations between starts | Translating code: 2.6% while opening apps, more during a start | A few percent, and a better first start | Medium |
| Larger blocks, following branches, so registers stay in x86 registers | Part of the register traffic (16% of all busy time) and of the checks between blocks (9%) | About a third faster if all of it went | Large, can be done step by step |
| Memory access through the processor's own page tables, inside a virtual machine | TLB checks (10%) and page walks (11%) | About a quarter faster | Very large: a new execution engine |
| Large memory pages for the translated code | Address lookups for code | Unknown. Intel reports 7% of cycles lost on this on average in seven language runtimes | Small, but Windows asks for a special right |
| A compiler such as LLVM for often-used code | Part of the same register traffic, and better integer code | Unknown; the flat profile makes it harder to pay for the compile time | Very large |

### Translating everything in advance

Apple's Rosetta 2 [translates programs ahead of time](https://support.apple.com/en-sg/guide/security/secebb113be1/web)
and runs them on their own. Three things are different here:

- Rosetta translates one program, and macOS itself is native. Here iOS's kernel runs too, with its own page
  tables, interrupts and address spaces, so every memory access needs the phone's address translation and
  any of them can end in a page fault that must see exact registers.
- Rosetta goes from 16 registers to 31. Here 31 have to fit into 16, so some of the memory traffic stays.
- Running the apps without iOS's kernel would mean writing all of iOS's system services for Windows. No
  project does that for a current iOS.

Translating in advance **without** making the code better saves only the translating itself. Where it could pay
is the shared cache of iOS's own frameworks: that code is the same on every start, so a slow, good compiler could
work on it once, on the user's PC. Its result would be derived from Apple's software and could never be
distributed. It needs the larger blocks first, since it would be built from the same parts.

One thing is in our favour: x86 already orders memory accesses more strictly than ARM, so no extra
fences are needed for most of them.

### What research reached

- [Captive](https://www.usenix.org/system/files/atc19-spink.pdf) (2019) runs an ARMv8 system on x86-64 inside a
  KVM virtual machine, uses the processor's page tables and generates better code. It was 2.2 times as fast as
  QEMU on average in SPEC CPU2006's integer programs and still 7.2 times slower than native. Translating took 2.6
  times as long, and it ran one guest CPU; several are listed as future work.
- [Qelt](https://sld.cs.columbia.edu/pubs/cota_vee19.pdf) (2019) reached 1.76 times on the integer programs with changes to QEMU.
- [Persistent caches](https://www.usenix.org/node/196264) (2016) helped short programs. A
  [QEMU developer](https://lists.gnu.org/archive/html/qemu-devel/2018-11/msg03306.html) saw little use in them while
  QEMU's translation stays this cheap.

Those are long-running computing programs on older QEMU versions. Starting an app is different, and the fork already
contains many improvements that they did not compare with. Their factors cannot be expected here.

## What upstream has and we do not

Two branches of [YahiaAngelo/qemu-vphone](https://github.com/YahiaAngelo/qemu-vphone) that are not in its main
branch, with upstream's own numbers for an iPhone Duo on Linux:

- **`vphone-tb-recycle`:** when the 2 GB buffer is full, QEMU throws everything away and translates it again;
  on the Duo that happened every one to two minutes, and 33–50% of translations were repeats. The branch drops only the
  oldest quarter. Translation work fell by about a quarter during the start and 40% while opening apps, measured in different runs.
- **`vphone-asid-ng`** (also in the first): keeps the kernel's address translations when iOS changes between
  processes. Refills were about halved; page walks and refills went from 11–17% to about 9% of the time.
- A switch that compares two variants in one running phone, which is needed to see differences of a few percent.
- A finding: the return-address prefetch that our launcher turns on cost 2.4% there.

On Linux, QEMU asks for large memory pages for its buffer and the phone's memory. On Windows that request does nothing.

## Order of work

1. Take the two branches and the comparison switch, and measure on Windows, on the iPhone Duo first. Small risk.
2. Try large pages for the code buffer. If they help, offer them as an option.
3. Build a prototype with larger blocks and measure it. This decides whether the larger plans are worth it.
4. Only if 3 shows a clear gain: translate iOS's shared cache once in advance with the same method.

A phone that feels like a real one is not within reach on x86. A reasonable hope for steps 1 and 2 is 5–15%, most of it
on the iPhone Duo, and for step 3 another 10–30%. These were guesses before anything was measured.

## What the first steps gave

2026-12-08. Conditions and numbers are in [benchmarks](benchmarks.md#longer-translated-blocks).

- **Larger blocks, first form:** a block goes on past up to three forward conditional branches, and follows a forward jump
  within its page. Apps appeared about 7% sooner on the iPhone 16 and about 9% on the iPhone Duo. It is on.
- **Upstream's prefetch finding** holds here too: about 2% sooner without it. It is off.
- **Dropping only the oldest translations** made no difference to opening apps on the Duo. It stays off.
- **Condition flags:** a compare computes and stores four values that are mostly never read. Leaving them out gave
  1–2%, which is within the noise. It stays off.
- **One TLB check for neighbouring memory accesses** was not built. It would replace the check with a
  shorter one, not remove it; the estimate was 3% at most.
- Keeping the kernel's address translations between processes is included and on, not measured separately.
- Large pages were not tried.

After the change, sampled on the iPhone 16, writing registers to memory was still 22% of the translated code and TLB checks
17%. Every memory access may fault, and the registers have to be in memory by then, so longer blocks alone do not remove
those writes. A clearly larger gain needs registers that stay in x86 registers across memory accesses and blocks.
