# Performance of this fork

This fork makes cool-retro-term use much less GPU, CPU and power than upstream
(compared at upstream commit `1394ce8`), without changing how it looks.
Screenshots of the original and the optimized code are pixel-identical across
eleven terminal scenarios (scrolling, scroll regions, colours, wide characters,
alternate screen, tmux, ...), taken with the animated effects switched off so
that frames can be compared. One later change, to the font colour conversion,
moves a handful of pixels by 1/255.

The largest gain is on displays faster than 60 Hz: upstream redraws the whole
window on every display refresh, this fork redraws it 60 times per second (or
less on battery and when idle).

## Overall, against upstream

Fullscreen at 2560x1600 on a laptop with integrated graphics. "Busy" is the
share of time the GPU, or one CPU core, spends on the terminal.

| | Upstream | This fork |
|---|---|---|
| Idle on a 240 Hz display: GPU busy | 65% | 12% (−81%) |
| Idle on a 240 Hz display: CPU busy | 20% | 9% (−56%) |
| Idle on a 240 Hz display: laptop power | 7.2 W | 6.1 W |
| Idle on a 60 Hz display: GPU busy | 17% | 12% (−28%) |
| Blinking cursor on a 60 Hz display: GPU busy | 18% | 13% (−30%) |
| The same on battery (30 fps) | 18% | 7% (−62%) |
| The same after a minute without activity (10 fps) | 18% | 2.5% (−86%) |
| The same with the idle rate set to 0 | 18% | 0.3% (−98%) |
| Laptop power, idle on a 60 Hz display | 7.0 W | 6.8 W; 6.0 W after a minute; 5.5 W with the idle rate at 0 |
| 3 million lines of output | 3.6 s | 1.7 s |
| Memory | 312 MB | 313 MB |

The 240 Hz rows are from an earlier measurement (see below); everything else
was measured against a build of upstream itself.

## Summary

Fullscreen at 2560x1600, on mains power, default settings of the effects rate.

### 60 Hz display

Upstream already draws 60 frames per second here, so the gains are smaller
while working and come mostly from the lower rate on battery and when idle.
Upstream → this fork, mean of three runs each, taken in turns.

| Situation | Frames/s | GPU busy | CPU busy | GPU power |
|---|---|---|---|---|
| Idle, steady cursor | 60 → 59 | 16.5% → 11.8% (−28%) | 9.1% → 9.4% | 0.32 → 0.22 W |
| Idle, blinking cursor | 60 → 59 | 17.9% → 12.6% (−30%) | 9.1% → 10.4% | 0.33 → 0.23 W |
| Small updates at top and bottom | 60 → 59 | 33.5% → 32.6% (−3%) | 20.9% → 19.0% (−9%) | 0.46 → 0.42 W |
| Typing 10 keys per second | 60 → 60 | 24.9% → 25.0% | 11.7% → 12.4% | 0.39 → 0.36 W |
| Endless output | 60 → 59 | 35.5% → 40.0% (+13%) | 102% → 101% | 0.47 → 0.46 W |
| On battery | 60 → 32 | 17.9% → 6.8% (−62%) | 9.1% → 6.4% (−30%) | 0.33 → 0.14 W |
| Idle for longer than the timeout | 60 → 12 | 17.9% → 2.5% (−86%) | 9.1% → 2.8% (−70%) | 0.33 → 0.07 W |
| The same with the idle rate at 0 | 60 → 2 | 17.9% → 0.3% (−98%) | 9.1% → 0.5% (−95%) | 0.33 → 0.04 W |

The last three rows are compared with upstream's blinking cursor, which has no
such states. With endless output the fork gets through 2.2 times as much
output in the same time, which is why it is not cheaper there.

The desktop compositor (gnome-shell) also had less to do for the window: 10% →
6% of GPU time in the idle, small updates and typing rows. That figure depends
on what else is on the desktop; in other sessions it was anywhere from 0 to
7.5% for the fork.

Power of the whole laptop: about 7.0 W for upstream and 6.8 W for the fork
when idle at 60 frames per second, 6.6 W at the battery rate, 6.0 W at the idle
rate of 10 and 5.5 W with the idle rate at 0. This includes everything else
running, and moved by more than 1 W between runs when the rest of the machine
did.

### 240 Hz display

Measured earlier, before the last three changes of the table further down
(colour conversion, blinking cursor, idle rate 0), and not against a build of
upstream but against this fork's code with every optimization switched off,
which draws the same picture and, like upstream, redraws on every display
refresh. Original → optimized.

| Situation | Frames/s | GPU busy | CPU busy | Laptop power |
|---|---|---|---|---|
| Idle, steady cursor | 236 → 59 | 65% → 12% (−81%) | 20% → 9% (−56%) | 7.2 → 6.1 W |
| Idle, blinking cursor | 233 → 62 | 65% → 16% (−76%) | 20% → 11% (−44%) | 7.1 → 6.2 W |
| Small updates at top and bottom | 202 → 90 | 51% → 34% (−33%) | 30% → 20% (−32%) | 8.4 → 6.8 W |
| Typing 10 keys per second | 224 → 77 | 63% → 27% (−57%) | 22% → 14% (−38%) | 7.5 → 6.5 W |
| Endless output | 213 → 83 | 57% → 45% (−21%) | 105% → 102% | 15.6 → 21.1 W (see below) |

### Output speed

| Output | Time | CPU time |
|---|---|---|
| 3 million short lines (`seq 1 3000000`) | 3.6 s → 1.7 s | 4.8 s → 2.8 s |
| 500 000 lines of 100 characters | 2.4 s → 2.0 s | 3.1 s → 2.7 s |

Upstream → this fork, on the 60 Hz display.

### Memory

Unchanged, about 312 MB resident. A blinking cursor uses one more buffer of
the size of the window on the GPU (16 MB at 2560x1600). Launching with
`__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json`
saves about 41 MB on a laptop with an Intel and an NVIDIA GPU, because the
NVIDIA libraries are otherwise loaded although rendering happens on the Intel
GPU.

## What each change contributes

Each optimization was measured alone, the first ten against the original code
and the last four against the fork as it was before them.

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
| Font colour conversion without a division per pixel | A frame costs about 5% less GPU time (2.11 → 2.00 ms fullscreen). Colours differ by at most 1/255 in a few pixels. |
| Two pictures for the blinking cursor | Idle with a blinking cursor: GPU −12 to −14%, which removes about three quarters of what blinking costs over a steady cursor. Nothing otherwise. Costs the buffer mentioned under Memory. |
| Idle rate of 0 | With a blinking cursor 12 → 2 frames/s when idle, GPU 2.5% → 0.3%. A steady cursor draws nothing at all. |
| Plain text drawn in batches | Repainting a full screen of text: 8.0 → 1.9 ms of CPU. With log lines arriving 30 times a second: CPU −36% (376 → 240 ms/s), render thread −55%; at 60 lines a second about −30%. GPU time is unchanged. Heavy output finishes about 3% sooner (measured on a 3440x1440 display: 1.68 → 1.62 s with short lines, 1.95 → 1.90 s with long lines). Endless output still takes one full core, of which the render thread uses less (log lines: 101 → 45 ms/s), so about 5% more output gets through; frame rate and GPU time are as before. Not for fonts with ligatures (Fira Code and the like), which are drawn as before. |

At the same frame rate (optimized code forced to 240 fps on the 240 Hz
display) an idle frame costs 23% less GPU time, 17% with a blinking cursor.
Under activity the cost of a frame is about the same, so there nearly all of
the gain comes from drawing fewer frames.

## What a frame costs

Fullscreen at 2560x1600 a frame takes about 2.0 ms of GPU time (2.1 ms before
the colour conversion change). Measured by leaving parts out, so the parts do
not add up exactly:

| Part | GPU time per frame |
|---|---|
| Presenting a window of that size at all (an empty Qt Quick window) | 1.22 ms |
| Reading the finished screen picture | 0.12 ms |
| Font colour conversion | 0.21 ms (0.10 ms now) |
| Glowing line | 0.19 ms |
| Static noise | 0.17 ms |
| Frame overlay | 0.15 ms |
| Horizontal sync | 0.14 ms |
| Burn-in trail, only while one is visible | +0.63 ms |
| Scanline or subpixel rasterization, if selected | +0.20 or +0.26 ms |

Curvature, bloom, frame shininess and the texture quality settings cost nothing
per frame: they are part of the picture that is only rebuilt when the terminal
changes. That rebuild takes about 10 ms of GPU time.

More than half of a frame is the cost of presenting a window of that size,
which the application cannot reduce except by drawing fewer frames. Tried and
not kept: the Vulkan backend of Qt (20 to 30% more per frame than OpenGL on
this machine), a smaller blur for the reflections on the frame (no measurable gain,
visibly blotchier), computing per-row values in the vertex stage (slower).

## Frame pacing

The effects are drawn in step with the display. This is not about using less:
the cost of a frame is the same. It is about frames reaching the screen at
even intervals, which shows most in the glowing line.

The clock of the effects used to be advanced by a timer of 1000/fps ms,
rounded to a whole millisecond. At 60 fps that is 17 ms against the 16.67 ms
of a 60 Hz refresh, so the frames drifted through the refresh cycle, and about
1.6 times a second two of them fell into one refresh or none did. Now the
clock is advanced by the window's frame pacer (`app/framepacer.cpp`):

- At the rate of the display, the next step comes when the frame of the
  previous one has been handed over to the windowing system, which accepts one
  per refresh.
- At a lower rate, a step comes every N refreshes. About every two seconds a
  frame is drawn twice (the same picture) to see how long it waits for the
  compositor, which tells where in the refresh cycle the steps are; they are
  kept away from the compositor's deadline, where a small delay would make a
  frame a refresh late. This is done down to a sixth of the refresh rate;
  below that the steps only follow the exact period.

Intervals between the frames presented, counted in refreshes on a 60 Hz
display (from the frame callbacks of the compositor, `WAYLAND_DEBUG=1`):

| | Before | After |
|---|---|---|
| 60 fps, fullscreen | 18 uneven in 11.6 s | 7 in 13.5 s |
| 30 fps, fullscreen | 25 uneven in 11.6 s | 3 to 4 in 13.5 s |
| 30 fps, in a window | | 5 to 12 in 13.6 s |

What is left comes from the desktop: an empty Qt Quick window with one
animation had 5 to 7 late frames in 10 s on the same machine.

- The rate reached is the refresh rate divided by a whole number, the nearest
  to the rate set: on a 60 Hz display a setting of 45 gives 60 and a setting
  of 25 gives 30.
- Not measured at higher refresh rates. Above 125 Hz the refresh cycle is too
  short to place the steps in it, and they only follow the exact period.
- `CRT_PACER_DEBUG=1` prints what the pacer measures at the lower rates.

## Things to know

- **Endless output draws more power.** The terminal gets through output more
  than twice as fast, so a program that prints without end runs 2.3 times
  more in the same time. A fixed amount of output finishes in less than half
  the time.
- **Output at a moderate pace costs more than a flood.** Each time output
  arrives the text is repainted and the effect chain runs again, up to once
  per frame; output that comes faster than that is shown 25 times a second.
  Fullscreen, log lines arriving 60 times a second took about 600 ms/s of GPU
  time and (before text was drawn in batches) 520 to 640 ms/s of CPU time,
  against about 380 and 320 at 120 lines a second.
- **Typing is not cheaper per key.** Each key press still runs the whole effect
  chain (burn-in and bloom), about 10 ms of GPU time on the test machine.
- **CPU time when idle is not lower on a 60 Hz display.** Upstream measured
  9.1% of a core there, the fork 9.4% with a steady cursor and between 9.5%
  and 10.4% with a blinking one.
- **Whole-laptop power barely moves on a 60 Hz display**, where the application
  costs well under 0.5 W to begin with; idle differences there are within the
  noise of the machine.
- The battery and idle rates were measured by forcing the state
  (`CRT_BENCH_BATTERY=1`, and an idle timeout of 2 s instead of 60 s).
- **The blinking cursor is only switched between two pictures while its
  burn-in trail is shorter than a blink** (0.45 s). The trail of a cursor
  hidden this way is slightly brighter than before, and is cut short when
  output arrives while it fades.

## Settings

Settings → Advanced → Performance:

| Setting | Default |
|---|---|
| Effects FPS | 60 |
| Effects FPS (Battery) | 30 |
| Effects FPS (Idle) | 10 (0 stops the effects) |
| Idle After | 60 s (0 turns it off) |

Only the animated effects (noise, glowing line, sync, jitter, flickering,
burn-in decay) follow these rates. Text is always drawn immediately. The rates
are rounded to a whole fraction of the display's refresh rate (see
[Frame pacing](#frame-pacing)).

With an idle rate of 0 the picture stands still until a key is pressed, the
mouse is used or output arrives: the glowing line fades out and burn-in trails
are not shown meanwhile, and the window is only redrawn when the terminal
changes (twice per second for a blinking cursor).

## How it was measured

Machine: laptop with Intel Iris Xe graphics (which renders the application),
2560x1600 panel at 60 or 240 Hz, Fedora 45, GNOME on Wayland, Qt 6.11, on mains
power. Run-to-run noise is about ±1% on GPU time and ±6% on CPU time.

- GPU time: `drm-engine-*` counters in `/proc/<pid>/fdinfo`. This is busy time,
  which gets longer when the GPU clocks down under a light load.
- CPU time: `/proc/<pid>/stat`.
- Frames: counted in the application as they are presented.
- Power: RAPL energy counters of the whole processor package, which include
  everything else running on the machine, and of the integrated GPU.

The 60 Hz comparison with upstream
([results-60hz-upstream](performance-data/results-60hz-upstream.md)) used a
build of upstream commit `1394ce8` with its own qmltermwidget (`8913504`), to
which only what the measurement needs was added (the frame counter, the
`--fullscreen` option and running next to another instance). Three runs per
cell, upstream and fork taken in turns.

The other raw tables in [performance-data](performance-data), which the 240 Hz
figures and the table of individual changes come from, are one run per cell
unless noted. They were produced by an earlier state of this work in which
each optimization could be switched on and off in one binary (`CRT_PERF`):
`none` is the original code, `all` is everything. That state is not part of
this branch; it was kept on the branches `fix_performance_switches` of this
repository (`3f34fa8`) and of qmltermwidget (`1013dae`). `all` in the 60 Hz
tables also included a rewrite of the change detection pass, which was later
dropped because it made no measurable difference.

`scripts/bench.py` measures the current build with the same workloads:

    scripts/bench.py --fullscreen --configs "off app app@240"

Leave the computer alone while it runs; rows measured while the test window was
hidden or unfocused are marked invalid.
