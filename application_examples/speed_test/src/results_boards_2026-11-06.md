# Multi-board speed test

Python client 3.14.0 on Windows 11. Median of each test. The design is targeted_top on each board (hw/build_targeted_top.tcl).

## Boards and designs

| | Basys 3 | PYNQ-Z2 | ZUBoard 1CG |
| --- | --- | --- | --- |
| Measured | 2026-11-09 11:56 UTC | 2026-11-09 11:56 UTC | 2026-11-09 11:56 UTC |
| Server | 1.0.0.alpha.34-23-g6b7f39d | 1.0.0.alpha.34-23-g6b7f39d | 1.0.0.alpha.34-23-g6b7f39d |
| Part | XC7A35T | XC7Z020 | XCZU1CG |
| Serial | `210183BFD452A` | `1234-tulA` | `1234-oj1A` |
| Design clock | 100 MHz oscillator (W5) | 125 MHz PL clock (H16) | STARTUPE3 CFGMCLK (~50 MHz) -> MMCM -> 100 MHz |
| LUTs / FFs of the design | 16 / 55 | 16 / 55 | 16 / 55 |
| Bitstream | 2.19 MB | 4.05 MB | 2.98 MB |
| CRAM frames x words | 5,568 x 101 | 10,262 x 101 | 7,997 x 93 |
| CRAM bits | 17,995,776 | 33,166,784 | 23,799,072 |
| Essential bits | 18,563 | 18,893 | 67,609 |
| FF bits | 55 | 55 | 55 |
| Server RSS after program | 471.3 MB | 331.2 MB | 389.0 MB |
| Error | - | - | - |
| Failed attaches | 0 | 0 | 0 |
| Frame check (changed frames) | 0 | 0 | 0 |

## Time (ms, median)

| | Basys 3 | PYNQ-Z2 | ZUBoard 1CG |
| --- | --- | --- | --- |
| connect (SkraftFpga.connect) | 9.543 | 9.543 | 9.543 |
| get_devices (JTAG scan) | 147,319 | 147,319 | 147,319 |
| attach, first | 114,594 | 117,343 | 111,343 |
| attach, median of the repeats | 115,817 | 113,839 | 112,185 |
| release (FpgaClose) | 1.206 | 1.229 | 1.192 |
| upload design (bit+ebd+ll) | 107.3 | 201.8 | 157.2 |
| program | 6,351 | 4,048 | 3,406 |
| rpc_version | 0.232 | 0.227 | 0.213 |
| read_register | 0.573 | 0.652 | 0.729 |
| read_1 | 1.159 | 1.291 | 1.298 |
| read_100 | 26.348 | 26.426 | 24.439 |
| write_1 | 0.864 | 0.942 | 1.071 |
| write_100_seq | 1,589 | 1,553 | 1,311 |
| inject_at | 1.687 | 1.907 | 2.092 |
| inject_random_ess | 1.699 | 1.875 | 2.155 |
| inject_random_ff | 3.578 | 3.826 | 9.212 |
| inject_at_ff | 3.600 | 3.829 | 9.218 |
| readback_full (all frames) | 1,667 | 3,152 | 2,244 |
| readback_full, per frame | 0.299 | 0.307 | 0.281 |

A dash: the test did not run on that board (see Error).

## Python API overhead (ms, _api median - _raw median)

| | Basys 3 | PYNQ-Z2 | ZUBoard 1CG |
| --- | --- | --- | --- |
| read_register | -0.018 | -0.031 | -0.025 |
| read_1 | 0.005 | 0.104 | 0.017 |
| read_100 | 2.550 | 2.038 | 1.988 |
| write_1 | -0.009 | 0.001 | 0.023 |
| write_100_seq | -12.825 | -191.737 | 8.948 |
| inject_at | 0.010 | -0.017 | 0.041 |
| inject_random_ess | 0.008 | 0.013 | 0.016 |
| inject_random_ff | 0.028 | -0.017 | 0.028 |
| inject_at_ff | -0.018 | -0.006 | -0.034 |

## Memory of each experiment

Server: the peak working set of the SK-RAFT server during the experiment, and in brackets the peak minus the value before it. Client: the same for the Python process. Python allocations: the peak of one call (tracemalloc).

| | Basys 3 | PYNQ-Z2 | ZUBoard 1CG |
| --- | --- | --- | --- |
| attach_first: server MB | 658.2 (+282.0) | 492.6 (+241.6) | 592.3 (+228.2) |
| attach_first: client MB | 44.5 (+0.0) | 51.0 (+0.0) | 52.2 (+0.0) |
| attach: server MB | 655.4 (+1.1) | 552.5 (+60.0) | 592.6 (+0.4) |
| attach: client MB | 44.6 (+0.2) | 51.0 (+0.0) | 52.2 (+0.0) |
| upload: server MB | 442.4 (+1.0) | 519.1 (+0.0) | 459.3 (+1.1) |
| upload: client MB | 50.1 (+5.9) | 56.1 (+5.1) | 57.4 (+5.2) |
| program: server MB | 473.6 (+31.2) | 512.9 (+0.0) | 465.3 (+6.0) |
| program: client MB | 46.2 (+2.0) | 53.0 (+2.0) | 54.0 (+2.0) |
| read_100_api: server MB | 392.6 (+0.0) | 292.9 (+0.0) | 291.3 (+1.3) |
| read_100_api: client MB | 46.9 (+0.0) | 51.2 (+0.0) | 52.5 (+0.0) |
| read_100_api: Python allocations kB | 965.1 | 965.1 | 907.6 |
| read_100_raw: server MB | 362.4 (+0.0) | 293.6 (+0.7) | 278.6 (+0.0) |
| read_100_raw: client MB | 47.3 (+0.0) | 51.0 (+0.0) | 52.1 (+0.0) |
| read_100_raw: Python allocations kB | 24.9 | 24.9 | 26.6 |
| write_100_seq_api: server MB | 261.9 (+10.9) | 321.5 (+10.6) | 295.5 (+6.6) |
| write_100_seq_api: client MB | 47.0 (+0.0) | 51.0 (+0.0) | 52.1 (+0.0) |
| write_100_seq_api: Python allocations kB | 4.3 | 4.3 | 4.6 |
| inject_random_ess_raw: server MB | 274.4 (+3.1) | 395.2 (+0.0) | 338.1 (+11.4) |
| inject_random_ess_raw: client MB | 51.2 (+0.0) | 54.4 (+0.0) | 55.1 (+0.0) |
| inject_random_ess_raw: Python allocations kB | 4.2 | 4.2 | 4.2 |
| inject_random_ff_raw: server MB | 279.0 (+18.6) | 357.4 (+0.0) | 305.5 (+0.0) |
| inject_random_ff_raw: client MB | 51.2 (+0.0) | 54.4 (+0.0) | 55.2 (+0.0) |
| inject_random_ff_raw: Python allocations kB | 4.2 | 4.2 | 4.3 |
| inject_at_ff_raw: server MB | 266.1 (+11.6) | 372.9 (+0.1) | 297.7 (+6.1) |
| inject_at_ff_raw: client MB | 51.2 (+0.0) | 54.4 (+0.0) | 55.2 (+0.0) |
| inject_at_ff_raw: Python allocations kB | 4.2 | 4.2 | 4.2 |
| readback_full: server MB | 278.6 (+2.2) | 416.9 (+24.3) | 352.3 (+13.2) |
| readback_full: client MB | 96.0 (+46.0) | 153.6 (+99.2) | 124.8 (+70.1) |
| readback_full: Python allocations kB | 54,450.1 | 100,334.4 | 73,804.7 |
