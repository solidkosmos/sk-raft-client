# ZUBoard 1CG speed test: memory

Measured 2026-12-03 14:12 UTC. Server 1.0.12-1-gaac28e1, Python client skraft 1.0.1 (Python 3.14.0), Windows 11. Board XCZU1CG, serial `1234-oj1A`. Design brams_top (95 LUTs, 235 FFs, 1 BRAM tile).

Server: the working set (RSS) of the SK-RAFT server process, sampled every 5 ms during each experiment: the peak, and in brackets the peak minus the value before the experiment. Client: the same for the Python process. Python allocations: the peak of the Python allocations of one call (tracemalloc), in a separate call that is not timed.

## As in the manual (Section 2.1 and 2.5)

The values that the SK-RAFT Server User Manual gives for the ZUBoard 1CG (XCZU1CG), from the
SK-RAFT 1.0.3 run of 18/11/2026 (design targeted_top), and the values of this run.

| Item | Manual (1.0.3, targeted_top) | This run (1.0.12-1-gaac28e1, brams_top) |
| --- | --- | --- |
| Server while it waits for a client | about 60 MB (fresh start) | 59.1 MB (fresh start, 2026-12-03 16:51, no client connected) |
| Server, increase during the JTAG scan | about 130 MB | +78.1 MB (peak 137.9 MB), the first get_devices of the fresh server, with the cache file |
| Server (RSS) after programming | 213.9 MB | 183.6 MB |
| Python client, increase for a full readback (dev.readback) | 76 MB | 79.8 MB (peak 131.6 MB) |

The idle value comes from a fresh start of the server (2026-12-03 16:51). The cache of the
server is in %LOCALAPPDATA%\SolidKosmos\sk-raft\cache, and it still had the XCZU1CG file
(57,234 bytes, written 2026-12-02): the first get_devices of that fresh start (+78.1 MB) and its
first attach (134.2 ms) used the cache. Without the cache file (moved away at 17:11, same
server), the first get_devices took 7,614 ms (+47.3 MB) and wrote the cache file again
(57,234 bytes). The next attaches took 124.9 ms (median).

## Summary

| | |
| --- | --- |
| Server peak during the test | 277.5 MB (readback_full) |
| Server after program | 183.6 MB |
| Server largest increase | +61.7 MB (attach_first), +48.2 MB (get_devices) |
| Client peak | 131.6 MB (readback_full, +79.8 MB) |
| Client otherwise | 47.1 to 52.2 MB |

## Each experiment

| Experiment | Server MB | Client MB | Python allocations kB |
| --- | --- | --- | --- |
| connect | 147.6 (+0.4) | 47.1 (+4.3) | - |
| get_devices | 195.9 (+48.2) | 47.1 (+0.0) | - |
| attach_first | 257.5 (+61.7) | 47.1 (+0.0) | - |
| release | 257.5 (+0.0) | 47.1 (+0.0) | - |
| attach | 258.1 (+0.7) | 47.1 (+0.0) | - |
| release_repeat | 258.1 (+0.7) | 47.1 (+0.0) | - |
| upload | 232.5 (+28.6) | 52.2 (+5.1) | - |
| program | 267.5 (+35.0) | 48.1 (+1.0) | - |
| rpc_version | 240.2 (+0.0) | 48.5 (+0.0) | 4.2 |
| read_register_api | 241.0 (+0.9) | 48.6 (+0.0) | 4.3 |
| read_register_raw | 241.5 (+0.0) | 48.6 (+0.0) | 4.2 |
| read_1_api | 238.6 (+0.0) | 48.6 (+0.0) | 9.6 |
| read_1_raw | 239.9 (+1.4) | 48.6 (+0.0) | 4.3 |
| read_100_api | 246.3 (+12.2) | 49.5 (+0.0) | 907.6 |
| read_100_raw | 251.2 (+0.0) | 49.6 (+0.0) | 25.3 |
| write_1_api | 231.0 (+0.0) | 49.6 (+0.0) | 4.4 |
| write_1_raw | 226.6 (+0.0) | 49.6 (+0.0) | 4.3 |
| write_100_seq_api | 213.4 (+8.0) | 49.6 (+0.0) | 4.6 |
| write_100_seq_raw | 214.5 (+3.8) | 49.7 (+0.1) | 4.5 |
| inject_at_api | 214.5 (+0.0) | 49.7 (+0.0) | 4.3 |
| inject_at_raw | 213.7 (+0.0) | 49.7 (+0.0) | 4.2 |
| readback_full | 277.5 (+19.8) | 131.6 (+79.8) | 73,876.4 |
| inject_random_ess_api | 268.8 (+0.0) | 51.6 (+0.0) | 4.3 |
| inject_random_ess_raw | 261.0 (+0.0) | 51.6 (+0.0) | 4.2 |
| inject_random_ff_api | 246.7 (+11.9) | 51.7 (+0.0) | 4.4 |
| inject_random_ff_raw | 240.1 (+8.6) | 51.7 (+0.0) | 4.3 |
| inject_at_ff_api | 257.3 (+12.8) | 51.7 (+0.0) | 4.3 |
| inject_at_ff_raw | 251.2 (+10.4) | 51.7 (+0.0) | 4.2 |
| inject_random_bram_api | 263.5 (+5.6) | 51.7 (+0.0) | 4.3 |
| inject_random_bram_raw | 256.9 (+0.0) | 51.7 (+0.0) | 4.2 |
| inject_at_bram_api | 253.1 (+2.7) | 51.7 (+0.0) | 4.3 |
| inject_at_bram_raw | 248.8 (+3.2) | 51.7 (+0.0) | 4.2 |
| inject_random_pblock_api | 255.5 (+0.0) | 51.8 (+0.0) | 4.3 |
| inject_random_pblock_raw | 248.0 (+0.0) | 51.8 (+0.0) | 4.2 |
| inject_random_exclude_api | 240.5 (+9.2) | 51.8 (+0.0) | 4.7 |
| inject_random_exclude_raw | 237.8 (+0.0) | 51.8 (+0.0) | 4.3 |

Source: `results_boards.json` (the ZUBoard entry) of `multi_board.py --boards zuboard`.
