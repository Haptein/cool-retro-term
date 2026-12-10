# Upstream against this fork, 60 Hz

Fullscreen at 2560x1600, on mains power. `upstream` is commit `1394ce8` with its own qmltermwidget (`8913504`) and only the measurement hooks added; `fork` is this branch. Means of the valid runs out of three interleaved rounds (all runs are in the CSV file). 1000 ms/s = one GPU engine (or one CPU core) fully busy. Power is for the whole computer and includes everything else running; in the third round the rest of the computer drew about 1.3 W less during the last three workloads.

| workload | build | runs | frames/s | GPU ms/s | CPU ms/s | compositor GPU ms/s | workload CPU ms/s | package W | GPU W | RSS MB | GPU mem MB | wall s | CPU s |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| idle | upstream | 3 | 59.6 | 164.9 | 90.5 | 100.2 | 0.0 | 6.99 | 0.32 | 312 | 240 |  |  |
| idle | fork | 3 | 58.7 | 118.4 | 93.6 | 59.1 | 0.0 | 6.84 | 0.22 | 313 | 224 |  |  |
| idle-blink | upstream | 3 | 59.7 | 178.9 | 91.4 | 100.3 | 0.0 | 6.86 | 0.33 | 311 | 244 |  |  |
| idle-blink | fork | 3 | 59.3 | 125.7 | 104.3 | 60.1 | 0.0 | 6.78 | 0.23 | 313 | 243 |  |  |
| edges | upstream | 3 | 59.6 | 335.0 | 208.8 | 97.1 | 147.8 | 7.49 | 0.46 | 311 | 243 |  |  |
| edges | fork | 3 | 58.9 | 326.3 | 190.3 | 59.1 | 144.7 | 7.41 | 0.42 | 308 | 245 |  |  |
| typing | upstream | 3 | 59.6 | 248.9 | 117.1 | 97.6 | 0.0 | 7.05 | 0.39 | 312 | 244 |  |  |
| typing | fork | 2 | 59.5 | 249.8 | 123.5 | 59.6 | 0.0 | 7.13 | 0.36 | 310 | 244 |  |  |
| scroll | upstream | 3 | 60.0 | 355.1 | 1021.1 | 87.2 | 414.4 | 15.12 | 0.47 | 312 | 244 |  |  |
| scroll | fork | 3 | 59.4 | 400.3 | 1014.4 | 37.4 | 911.8 | 21.48 | 0.46 | 309 | 240 |  |  |
| on-battery | fork | 3 | 31.9 | 67.5 | 63.7 | 40.0 | 0.0 | 6.10 | 0.14 | 313 | 249 |  |  |
| idle-timeout | fork | 3 | 11.6 | 24.5 | 27.5 | 29.3 | 0.0 | 5.68 | 0.07 | 313 | 163 |  |  |
| idle-stopped | fork | 3 | 1.6 | 3.4 | 4.7 | 8.2 | 0.0 | 5.13 | 0.04 | 313 | 244 |  |  |
| burst-short | upstream | 3 |  |  |  |  |  |  |  |  |  | 3.60 | 4.81 |
| burst-short | fork | 3 |  |  |  |  |  |  |  |  |  | 1.74 | 2.77 |
| burst-long | upstream | 3 |  |  |  |  |  |  |  |  |  | 2.41 | 3.14 |
| burst-long | fork | 3 |  |  |  |  |  |  |  |  |  | 1.97 | 2.67 |
