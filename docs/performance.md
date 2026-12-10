# Performance of this fork

This fork makes cool-retro-term use much less GPU, CPU and power than upstream
(compared at upstream commit `1394ce8`), without changing how it looks.
Screenshots of the original and the optimized code are pixel-identical across
eleven terminal scenarios (scrolling, scroll regions, colours, wide characters,
alternate screen, tmux, ...), taken with the animated effects switched off so
that frames can be compared.

The largest gain is on displays faster than 60 Hz: upstream redraws the whole
window on every display refresh, this fork redraws it 60 times per second (or
less on battery and when idle).

## Summary

Fullscreen at 2560x1600, on mains power, default settings of the effects rate.
GPU and CPU time are how busy the GPU and one CPU core are.

### 240 Hz display

| Situation | Frames/s | GPU busy | CPU busy | Laptop power |
|---|---|---|---|---|
| Idle, steady cursor | 236 → 59 | 65% → 12% (−81%) | 20% → 9% (−56%) | 7.2 → 6.1 W |
| Idle, blinking cursor | 233 → 62 | 65% → 16% (−76%) | 20% → 11% (−44%) | 7.1 → 6.2 W |
| Small updates at top and bottom | 202 → 90 | 51% → 34% (−33%) | 30% → 20% (−32%) | 8.4 → 6.8 W |
| Typing 10 keys per second | 224 → 77 | 63% → 27% (−57%) | 22% → 14% (−38%) | 7.5 → 6.5 W |
| Endless output | 213 → 83 | 57% → 45% (−21%) | 105% → 102% | 15.6 → 21.1 W (see below) |

### 60 Hz display

Upstream already draws 60 frames per second here, so the gains are smaller
while working and come mostly from the lower rate on battery and when idle.

| Situation | Frames/s | GPU busy | CPU busy |
|---|---|---|---|
| Idle, steady cursor | 59 → 58 | 16% → 12% (−24%) | within noise |
| Idle, blinking cursor | 59 → 59 | 18% → 15% (−14%) | within noise |
| Small updates at top and bottom | 60 → 59 | 34% → 33% (−4%) | 25% → 21% (−13%) |
| Typing 10 keys per second | 59 → 59 | unchanged | within noise |
| On battery | 59 → 33 | 18% → 9% (−47%) | 10% → 8% (−22%) |
| Idle for longer than the timeout | 59 → 13 | 18% → 5% (−73%) | 10% → 4% (−64%) |

### Output speed

| Output | Time | CPU time |
|---|---|---|
| 3 million short lines (`seq 1 3000000`) | 4.4 s → 1.8 s | 5.7 s → 2.9 s |
| 500 000 lines of 100 characters | 2.7 s → 2.0 s | 3.4 s → 2.7 s |

### Memory

Unchanged, about 312 MB resident. Launching with
`__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json`
saves about 41 MB on a laptop with an Intel and an NVIDIA GPU, because the
NVIDIA libraries are otherwise loaded although rendering happens on the Intel
GPU.

## What each change contributes

Each optimization was measured alone against the original code.

| Change | Effect on its own |
|---|---|
| Redraw only when the effects clock advances | 240 Hz, idle: 236 → 59 frames/s, GPU −75%, CPU −53%. Nothing on a 60 Hz display. Also stops drawing when the window is not on screen. |
| Lower effects rate on battery and when idle | 60 Hz: GPU −40% on battery (30 fps), −70% when idle (10 fps). |
| Skip burn-in sampling once the trail has faded | Idle GPU −23%, −14% with a blinking cursor. Nothing while text is changing. Costs about 6 MB. |
| No alpha channel for opaque windows | Windowed: compositor GPU time −11%. Nothing fullscreen. |
| Settings and about windows created on first use | About 6 MB less memory. |
| Scroll the screen buffer by swapping lines | Heavy output 56% faster with short lines, 22% with long lines. |
| Remember character widths between repaints | CPU −11% on small updates. |
| Do not fill the background twice | GPU −3.5% on scrolling and on small updates. |
| No repaint when nothing changed on screen | GPU −3.5% on small updates (close to noise). |
| ASCII width shortcut | About 2% less CPU and 4% less time on long-line output (six repeats). |

At the same frame rate (optimized code forced to 240 fps on the 240 Hz
display) an idle frame costs 23% less GPU time, 17% with a blinking cursor.
Under activity the cost of a frame is about the same, so there nearly all of
the gain comes from drawing fewer frames.

## Things to know

- **Endless output draws more power.** The terminal gets through output more
  than twice as fast, so a program that prints without end runs 2.3 times
  more in the same time. A fixed amount of output finishes in less than half
  the time.
- **Typing is not cheaper per key.** Each key press still runs the whole effect
  chain (burn-in and bloom), about 9.5 ms of GPU time on the test machine.
- **Whole-laptop power barely moves on a 60 Hz display**, where the application
  costs well under 0.5 W to begin with; idle differences there are within the
  noise of the machine.
- The battery and idle rates were measured by forcing the state
  (`CRT_BENCH_BATTERY=1`, and an idle timeout of 2 s instead of 60 s).

## Settings

Settings → Advanced → Performance:

| Setting | Default |
|---|---|
| Effects FPS | 60 |
| Effects FPS (Battery) | 30 |
| Effects FPS (Idle) | 10 |
| Idle After | 60 s (0 turns it off) |

Only the animated effects (noise, glowing line, sync, jitter, flickering,
burn-in decay) follow these rates. Text is always drawn immediately.

## How it was measured

Machine: laptop with Intel Iris Xe graphics (which renders the application),
2560x1600 panel at 60 or 240 Hz, Fedora 45, GNOME on Wayland, Qt 6.11, on mains
power. One run per cell unless noted; run-to-run noise is about ±1% on GPU time
and ±6% on CPU time.

- GPU time: `drm-engine-*` counters in `/proc/<pid>/fdinfo`. This is busy time,
  which gets longer when the GPU clocks down under a light load.
- CPU time: `/proc/<pid>/stat`.
- Frames: counted in the application as they are presented.
- Power: RAPL energy counters of the whole processor package, which include
  everything else running on the machine.

The raw tables are in [performance-data](performance-data). They were produced
by an earlier state of this work in which each optimization could be switched
on and off in one binary (`CRT_PERF`): `none` is the original code, `all` is
everything. That state is not part of this branch; it was kept on the
branches `fix_performance_switches` of this repository (`3f34fa8`) and of
qmltermwidget (`1013dae`). `all` in the 60 Hz tables also included a rewrite of
the change detection pass, which was later dropped because it made no
measurable difference.

`scripts/bench.py` measures the current build with the same workloads:

    scripts/bench.py --fullscreen --configs "off app app@240"

Leave the computer alone while it runs; rows measured while the test window was
hidden or unfocused are marked invalid.
