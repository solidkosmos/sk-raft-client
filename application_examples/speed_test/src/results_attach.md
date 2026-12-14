# Attach test

Time in ms. connect, get_devices and the 1st and 2nd attach are single measurements; the last row is the median of the repeats.

| | Basys 3 | PYNQ-Z2 | ZUBoard 1CG | TE0841 |
| --- | --- | --- | --- | --- |
| Measured | 2026-11-18 14:00 UTC | 2026-11-18 14:01 UTC | 2026-12-03 15:11 UTC | 2026-11-18 13:58 UTC |
| Run | no cache, no scan | no cache, no scan | no cache file, server 1.0.12 | no cache, no scan |
| Server | 1.0.3 | 1.0.3 | 1.0.12-1-gaac28e1 | 1.0.3 |
| Serial | `210183BA2524A` | `1234-tulA` | `1234-oj1A` | `251633000000A` |
| Cache file of the part before the 1st attach | no | no | yes (57,234 bytes) | no |
| Cache file after the 1st attach | yes (38,817 bytes) | yes (75,855 bytes) | yes (57,234 bytes) | yes (227,187 bytes) |
| connect | 57.744 | 68.513 | 8.085 | 7.627 |
| get_devices (JTAG scan) | - | - | 7,614 | - |
| attach, 1st | 4,334 | 8,787 | 137.6 | 26,749 |
| attach, 2nd | 112.1 | 153.5 | 122.5 | 457.6 |
| attach, median of the repeats | 112.1 | 153.5 | 124.9 | 457.6 |
| Repeats (failed) | 1 (0) | 1 (0) | 10 (0) | 1 (0) |
| Server, 1st attach (peak - before) | +20.8 MB | +0.3 MB | +44.7 MB | +342.6 MB |

ZUBoard 1CG, server 1.0.12-1-gaac28e1 (2026-12-03): the cache of the server is in %LOCALAPPDATA%\SolidKosmos\sk-raft\cache. The XCZU1CG file was moved away before the run. The first get_devices (7,614 ms) read the frame addresses and wrote the cache file (57,234 bytes), so the 1st attach found it. Server memory of a fresh start, before the first client: 59.1 MB.
