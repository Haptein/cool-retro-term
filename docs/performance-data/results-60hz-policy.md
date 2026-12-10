# cool-retro-term benchmark

Window: 2560x1600 px. 1000 ms/s = one GPU engine (or one CPU core) fully busy. Power is for the whole computer, GPU W for the integrated GPU. Percentages are relative to `none`.

## on-battery

| config | frames/s | GPU ms/s | GPU ms/frame | CPU ms/s | compositor GPU ms/s | package W | GPU W | GPU MHz | RSS MB | GPU mem MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `none` | 59.3 | 177.5 | 2.99 | 102.9 | 0.0 | 5.29 | 0.25 | 94.0 | 312.2 | 258.9 |
| `pacing,policy` | 33.4 | 107.3 (-40%) | 3.21 (+7%) | 77.9 (-24%) | 0.0 | 5.12 (-3%) | 0.15 (-40%) | 64.0 | 312.2 (+0%) | 259.1 (+0%) |
| `all` | 33.3 | 93.9 (-47%) | 2.82 (-6%) | 79.9 (-22%) | 0.0 | 5.07 (-4%) | 0.13 (-48%) | 36.0 | 312.6 (+0%) | 259.5 (+0%) |

## idle-timeout

| config | frames/s | GPU ms/s | GPU ms/frame | CPU ms/s | compositor GPU ms/s | package W | GPU W | GPU MHz | RSS MB | GPU mem MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `none` | 59.1 | 176.8 | 2.99 | 102.9 | 0.0 | 5.26 | 0.24 | 97.0 | 312.4 | 258.9 |
| `pacing,policy` | 13.3 | 52.6 (-70%) | 3.95 (+32%) | 36.0 (-65%) | 0.0 | 4.90 (-7%) | 0.07 (-71%) | 48.0 | 312.4 (+0%) | 258.9 (+0%) |
| `all` | 13.3 | 47.2 (-73%) | 3.54 (+18%) | 37.0 (-64%) | 0.0 | 4.90 (-7%) | 0.06 (-75%) | 39.0 | 312.7 (+0%) | 243.0 (-6%) |
