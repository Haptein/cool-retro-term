# cool-retro-term benchmark

Window: 2560x1600 px. 1000 ms/s = one GPU engine (or one CPU core) fully busy. Power is for the whole computer, GPU W for the integrated GPU. Percentages are relative to `none`.

## scroll

| config | frames/s | GPU ms/s | GPU ms/frame | CPU ms/s | compositor GPU ms/s | workload CPU ms/s | package W | GPU W | GPU MHz | RSS MB | GPU mem MB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `none` | 59.5 | 418.7 | 7.03 | 1023.0 | 0.0 | 340.7 | 12.93 | 0.44 | 152.0 | 312.5 | 259.0 |
| `scrollmove` | 59.6 | 418.5 (-0%) | 7.03 (-0%) | 1019.1 (-0%) | 0.0 | 803.3 (+136%) | 19.13 (+48%) | 0.44 (+0%) | 161.0 | 312.5 (+0%) | 259.1 (+0%) |
| `all` | 59.7 | 403.7 (-4%) | 6.76 (-4%) | 1017.0 (-1%) | 0.0 | 836.1 (+145%) | 19.47 (+51%) | 0.43 (-2%) | 100.0 | 306.6 (-2%) | 260.0 (+0%) |
