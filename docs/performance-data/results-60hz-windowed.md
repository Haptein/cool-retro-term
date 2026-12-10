# cool-retro-term benchmark

Window: 1024x768 px. 1000 ms/s = one GPU engine (or one CPU core) fully busy. Power is for the whole computer, GPU W for the integrated GPU. Percentages are relative to `none`.

## idle

| config | frames/s | GPU ms/s | GPU ms/frame | CPU ms/s | compositor GPU ms/s | workload CPU ms/s | package W | GPU W | GPU MHz | RSS MB | GPU mem MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `none` | 59.6 | 83.6 | 1.40 | 112.7 | 103.5 | 0.0 | 6.07 | 0.49 | 209.0 | 329.9 | 94.1 |
| `opaque` | 59.3 | 81.8 (-2%) | 1.38 (-2%) | 108.8 (-3%) | 92.5 (-11%) | 0.0 | 5.92 (-2%) | 0.48 (-2%) | 229.0 | 330.1 (+0%) | 91.4 (-3%) |
| `all` | 58.0 | 81.5 (-3%) | 1.41 (+0%) | 105.7 (-6%) | 92.5 (-11%) | 0.0 | 5.79 (-5%) | 0.46 (-6%) | 182.0 | 323.9 (-2%) | 87.4 (-7%) |

## typing

| config | frames/s | GPU ms/s | GPU ms/frame | CPU ms/s | compositor GPU ms/s | workload CPU ms/s | package W | GPU W | GPU MHz | RSS MB | GPU mem MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `none` | 59.4 | 101.6 | 1.71 | 137.6 | 103.9 | 0.0 | 5.93 | 0.50 | 203.0 | 329.9 | 0.0 |
| `opaque` | 59.6 | 101.1 (-0%) | 1.70 (-1%) | 135.6 (-1%) | 93.3 (-10%) | 0.0 | 5.91 (-0%) | 0.49 (-2%) | 199.0 | 329.6 (-0%) | 93.8 |
| `all` | 59.1 | 98.6 (-3%) | 1.67 (-2%) | 131.6 (-4%) | 89.8 (-14%) | 0.0 | 6.23 (+5%) | 0.49 (-2%) | 223.0 | 323.6 (-2%) | 93.9 |
