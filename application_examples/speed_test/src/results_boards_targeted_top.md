# Multi-board speed test

Python client 3.14.0 on Windows 11. Median of each test. The design of each board is in the Design row (hw/build_targeted_top.tcl builds targeted_top).

## Boards and designs

| | ZUBoard 1CG |
| --- | --- |
| Measured | 2026-12-03 14:46 UTC |
| Server | 1.0.12-1-gaac28e1 |
| Part | XCZU1CG |
| Serial | `1234-oj1A` |
| Design | targeted_top |
| Design clock | STARTUPE3 CFGMCLK (~50 MHz) -> MMCM -> 100 MHz |
| LUTs / FFs / BRAM tiles of the design | 16 / 55 / 0 |
| Bitstream | 2.98 MB |
| CRAM frames x words | 7,997 x 93 |
| CRAM bits | 23,159,232 |
| Essential bits | 33,934 |
| FF bits | 55 |
| BRAM bits | 0 |
| Server RSS after program | 236.6 MB |
| Error | - |
| Failed attaches | 0 |
| Frame check (changed frames) | 0 |
| Pblock check (wrong injections) | 0 of 108 outside the pblock, 0 of 108 inside the excluded pblocks |
| Pblock; excluded pblocks | pblock_fast_heartbeat; excluded: pblock_fast_heartbeat, pblock_slow_heartbeat |

CRAM bits and essential bits are the counts of the server (all_bit_counts). Servers after 1.0.3 do not count the frames that the device database cannot map to a site (for example the IOB columns). These frames stay in the FAR list. Thus the counts of different server versions are not the same: on the ZUBoard 1CG, 1.0.3 counted 7,997 frames (23,799,072 CRAM bits, 67,609 essential), 1.0.12 counts 7,782 frames.

## Time (ms, median)

| | ZUBoard 1CG |
| --- | --- |
| connect (SkraftFpga.connect) | 9.781 |
| get_devices (JTAG scan) | 150.1 |
| attach, 1st | 150.7 |
| attach, 2nd | 138.6 |
| attach, median of the repeats | 133.4 |
| release (FpgaClose) | 2.917 |
| upload design (bit+ebd+ll+xdc) | 140.7 |
| program | 2,031 |
| rpc_version | 0.248 |
| read_register | 0.670 |
| read_1 | 1.219 |
| read_100 | 24.716 |
| write_1 | 0.957 |
| write_100_seq | 99.448 |
| inject_at | 1.883 |
| inject_random_ess | 1.941 |
| inject_random_ff | 8.158 |
| inject_at_ff | 8.049 |
| inject_random_pblock (essential, in the pblock) | 1.933 |
| inject_random_exclude (essential, outside the excluded pblocks) | 3.211 |
| readback_full (all frames) | 2,227 |
| readback_full, per frame | 0.279 |

A dash: the test did not run on that board (see Error).

## Python API overhead (ms, _api median - _raw median)

| | ZUBoard 1CG |
| --- | --- |
| read_register | -0.027 |
| read_1 | 0.167 |
| read_100 | 1.790 |
| write_1 | 0.033 |
| write_100_seq | 2.213 |
| inject_at | 0.006 |
| inject_random_ess | -0.020 |
| inject_random_ff | 0.094 |
| inject_at_ff | 0.147 |
| inject_random_pblock | -0.044 |
| inject_random_exclude | 0.033 |

## Memory of each experiment

Server: the peak working set of the SK-RAFT server during the experiment, and in brackets the peak minus the value before it. Client: the same for the Python process. Python allocations: the peak of one call (tracemalloc).

| | ZUBoard 1CG |
| --- | --- |
| attach_first: server MB | 266.7 (+61.7) |
| attach_first: client MB | 46.9 (+0.0) |
| attach: server MB | 267.9 (+1.3) |
| attach: client MB | 46.9 (+0.0) |
| upload: server MB | 221.1 (+7.7) |
| upload: client MB | 52.1 (+5.2) |
| program: server MB | 246.9 (+25.8) |
| program: client MB | 48.2 (+1.0) |
| read_100_api: server MB | 318.7 (+2.2) |
| read_100_api: client MB | 49.6 (+0.0) |
| read_100_api: Python allocations kB | 907.6 |
| read_100_raw: server MB | 320.4 (+0.4) |
| read_100_raw: client MB | 49.4 (+0.0) |
| read_100_raw: Python allocations kB | 25.3 |
| write_100_seq_api: server MB | 275.1 (+0.0) |
| write_100_seq_api: client MB | 49.4 (+0.0) |
| write_100_seq_api: Python allocations kB | 4.6 |
| inject_random_ess_raw: server MB | 296.4 (+0.0) |
| inject_random_ess_raw: client MB | 53.4 (+0.0) |
| inject_random_ess_raw: Python allocations kB | 4.2 |
| inject_random_ff_raw: server MB | 256.5 (+0.0) |
| inject_random_ff_raw: client MB | 53.5 (+0.0) |
| inject_random_ff_raw: Python allocations kB | 4.3 |
| inject_at_ff_raw: server MB | 227.2 (+0.0) |
| inject_at_ff_raw: client MB | 53.5 (+0.0) |
| inject_at_ff_raw: Python allocations kB | 4.2 |
| inject_random_pblock_raw: server MB | 253.2 (+8.1) |
| inject_random_pblock_raw: client MB | 53.6 (+0.0) |
| inject_random_pblock_raw: Python allocations kB | 4.2 |
| inject_random_exclude_raw: server MB | 229.9 (+0.1) |
| inject_random_exclude_raw: client MB | 53.6 (+0.0) |
| inject_random_exclude_raw: Python allocations kB | 4.3 |
| readback_full: server MB | 291.4 (+19.5) |
| readback_full: client MB | 130.7 (+77.6) |
| readback_full: Python allocations kB | 73,806.4 |
