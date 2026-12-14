# Speed test: the time of the SK-RAFT calls

This application measures how long the main SK-RAFT calls take, as the client sees them: readback and write of 1 frame and of 100 frames, and bit-flip injection. `src/main.py` makes each call through the `skraft` API and directly through the gRPC stub.

The difference between the two, and between the calls with and without hardware access, shows where the time of a call goes.

## Where the time of a call goes

A call from the client to the hardware has three parts:

| Part | Measured by |
| --- | --- |
| The Python API layer (checks, conversion of the results into `FpgaFrame`/`FpgaWord` objects) | `_api` minus `_raw` of the same test |
| The gRPC round trip: the client library, the connection, the dispatch on the server | `rpc_version` (an RPC without hardware access) |
| The server code and the JTAG access | `_raw` minus `rpc_version` |

If a bit flip takes 9 ms in Python and `rpc_version` takes about 0.3 ms, then about 8.7 ms is in the server and the hardware, and a faster client cannot remove it. The results below show that this is the case.

## Tests

| Test | Calls |
| --- | --- |
| `rpc_version` | `Version`. No hardware access. |
| `read_register` | `FpgaReadRegister` of the IDCODE register: the shortest call with a JTAG access. |
| `read_1`, `read_100` | `FpgaReadBackRange` of 1 frame and of 100 frames, in one call. |
| `write_1` | `FpgaWriteFrame` of 1 frame. |
| `write_100_seq` | 100 `FpgaWriteFrame` calls, one after the other. The server has no call that writes several frames. |
| `write_100_pipelined` | The same 100 calls, sent together without waiting for each reply. Off by default, see below. |
| `inject_at` | `FpgaBitFlip` of one CRAM bit. The next call flips it back. |
| `inject_random_ess` | `FpgaRandomBitFlip` into the essential bits: the call that `perf_test` measures. |
| `inject_random_ff` | `FpgaRandomBitFlip` into the flip-flops. |
| `inject_at_ff` | `FpgaBitFlip` of one flip-flop bit (the location of a random flip-flop upset). The next call flips it back. |

`inject_random_*` minus `inject_at*` is the time the server takes to choose the random bit: the bit flip itself is the same.

Each single call is measured 50 times and each 100-frame batch 10 times, after 3 calls that are not measured. The results give the minimum, median, mean, 95th percentile and maximum, and the median time per frame.

The tests use `targeted_top` of the getting-started examples (bitstream, EBD file and LL file). The writes write back the frames that the client read, so the configuration does not change. After the read, write and `inject_at` tests, the script reads the test frames again and prints how many changed (expected: 0). The random upsets are not corrected: the script programs the FPGA again after each random test and at the end.

## Requirements

- SK-RAFT server and the board connected through JTAG. The defaults are for the Basys 3.
- The `targeted_top` design files in `get_started/hw/design_examples/<board>/targeted_top/` (extract `design_examples.zip`).
- Python 3.9 or a later version, with the `skraft` package (`api/python`).

## Run the test

1. At the top of `src/main.py`, set `SK_RAFT_SERVER_IP` and `BOARD`. The script attaches to the first board that the server lists. Connect only the target board to the server.
2. Run the script:

```bash
cd src
python main.py
```

The results go to `src/results_python.json`.

## Results on the Basys 3

2026-11-05, Basys 3 (XC7A35T, serial number 210183BFD452A), SK-RAFT server 1.0.0.alpha.34 on the same Windows computer as the client, TCK 15 MHz. Median of each test, in ms:

| Test | Python API | Python stub |
| --- | --- | --- |
| `rpc_version` | - | 0.263 |
| `read_register` | 0.545 | 0.559 |
| `read_1` | 1.193 | 1.142 |
| `read_100` | 86.3 | 80.9 |
| `write_1` | 0.810 | 0.810 |
| `write_100_seq` | 83.9 | 83.3 |
| `inject_at` | 1.616 | 1.620 |
| `inject_random_ess` | 7.176 | 7.160 |
| `inject_random_ff` | 8.043 | 7.863 |
| `inject_at_ff` | 3.505 | 3.510 |

The frame checks found 0 changed frames.

### Where the time of a random injection goes

The client is not the cause. The gRPC round trip (`rpc_version`) is 0.2 to 0.3 ms, and the Python API layer adds nothing measurable to an injection.

| Part of `inject_random_ess` (7.2 ms) | Time | From |
| --- | --- | --- |
| gRPC round trip and client | 0.3 ms | `rpc_version` |
| The bit flip: read the frame, flip the bit, write the frame (JTAG) | 1.3 ms | `inject_at` - `rpc_version` |
| The choice of the random bit, on the server | 5.6 ms | `inject_random_ess` - `inject_at` |

For the flip-flops, the choice takes 4.4 ms (`inject_random_ff` - `inject_at_ff`). The flip-flop bit flip itself takes 1.9 ms more than a CRAM bit flip, because it captures the flip-flops (a dummy frame read with GCAPTURE) and restores them after the write.

The 1.5 ms that the server measures for a bit flip is `inject_at`: the bit flip without the choice of the bit. The choice is the difference. In the server source, `FpgaRandomBitFlip` builds the list of all candidate bits again at each call (`injectionSites` in `cmd/sk_raft/grpcServer/fpga/server_injection.go`): it goes through every word of every CRAM frame of the device (5568 frames of 101 words for the XC7A35T) and makes a list of the candidate words, then picks one bit. The time depends on the size of the device, not on the design. The server could keep the list between the calls (it changes only with the programming, the pblock exclusions and the options), and then a random injection would take about as long as `inject_at`.

### Frame reads and writes

- `read_100` takes 0.81 ms per frame, but a full readback (`dev.readback`, 5568 frames in 1.66 s, refer to `unit_test_gateware/python_performance_tests`) takes 0.30 ms per frame. `FpgaReadBackRange` reads each frame of the range with a separate frame read (`readbackRange` in `server_readback.go`), while the full readback reads all the frames in one sequence. A read of one frame at 15 MHz needs about 0.22 ms of TCK (3232 bits), so most of the 0.8 ms is the setup of each frame read and its USB round trip.
- `write_100_seq` takes 0.83 ms per frame, the same as `write_1`. Each write is a separate call with its own round trip; the server has no call that writes several frames.
- `FpgaReadBack` with capture reads all the frames two times and returns the second readback (`FpgaReadBack` in `server_readback.go`). This is why a readback with capture takes two times as long as a readback (3.17 s and 1.66 s in `perf_test`).

## Pipelining

The 100 writes of `write_100_seq` wait for each reply before the next call, so each one pays the full round trip. `write_100_pipelined` sends them together.

Use `PIPELINED = True` only if the server serializes the hardware access of concurrent calls. Otherwise the JTAG sequences of two calls can mix, and the frames that the device receives can be wrong. The frame check at the end shows this, and the client programs the FPGA again.

## Multi-board test: Basys 3, PYNQ-Z2, ZUBoard 1CG and TE0841

`src/multi_board.py` runs the calls of `src/main.py` on four boards with the same design, and compares them. It also measures the time to attach each board and the memory of each experiment.

| Board | Part | Family | Design clock |
| --- | --- | --- | --- |
| Basys 3 | XC7A35T | 7 series (Artix-7) | 100 MHz oscillator (W5) |
| PYNQ-Z2 | XC7Z020 | Zynq-7000, PL only | 125 MHz PL clock (H16) |
| ZUBoard 1CG | XCZU1CG | Zynq UltraScale+, PL only | internal oscillator: STARTUPE3 CFGMCLK (about 50 MHz) and an MMCM to 100 MHz |
| TE0841-02 on the TE0703-06 | XCKU040 | Kintex UltraScale | 200 MHz LVDS oscillator U11 (R25/R26) |

### The designs

`hw/build_brams_top.tcl` builds `brams_top` of `get_started/hw` for each board, in the PL only (the PS is not used). `brams_top` has CRAM, flip-flops (the BSCAN registers and the ECC logic) and one BRAM (RAMB36), so the test measures all the injection targets except LUTRAM. A LUTRAM injection is a CRAM access with no special routine. The script uses the sources of `brams_top` in `get_started/hw`, the same flow on each board (Vivado non-project mode, the EBD file and the LL file), and runs the BRAM hold pass (`auxiliary_components/bram_hold_pass`) after synthesis, as the `get_started` project does:

```bash
cd hw
vivado -mode batch -source build_brams_top.tcl -tclargs basys3
vivado -mode batch -source build_brams_top.tcl -tclargs pynqz2
vivado -mode batch -source build_brams_top.tcl -tclargs zuboard
vivado -mode batch -source build_brams_top.tcl -tclargs te0841
```

The files go to `hw/designs/<board>/brams_top/`: `brams_top.bit`, `.ebd`, `.ll`, `board.xdc` and `build_info.json` (part, clock, LUTs, FFs, BRAM tiles, WNS, build time). The routed checkpoint (`brams_top_routed.dcp`, to open in Vivado for the schematic and the device view) and the reports (utilization, timing, `bram_hold_pass.rpt`) go to `hw/build/<board>/brams_top/`.

- **Basys 3**: `get_started/hw/xdc/basys3/brams_top.xdc`, unchanged.
- **PYNQ-Z2**: `get_started/hw/xdc/pynqz2/brams_top.xdc`, unchanged. The clock is the 125 MHz PL clock (`clk_freq = 125`).
- **ZUBoard 1CG**: the board has no oscillator on a PL pin (its clocks go to the PS), so the top is `hw/src/brams_top_zuboard.vhd`: STARTUPE3 CFGMCLK, an MMCM (50 MHz x 24 / 12 = 100 MHz) and `brams_top` unchanged (`g_family = ULTRASCALEPLUS`, `clk_freq = 100`). The MMCM is needed because the PLL of `brams_top` needs an input of at least 70 MHz on UltraScale+. The constraints are `hw/xdc/zuboard/brams_top.xdc`. The OR of the three ECC correction flags goes to RGB LED 1 (green).
- **TE0841-02** (on the TE0703-06 carrier): the top `get_started/hw/sources_1/boards/te0841/brams_top_te0841.vhd` and `get_started/hw/xdc/te0841/brams_top.xdc`, unchanged.

Each XDC has the pblock `pblock_soft_sec_bram` on the RAMB36 site of the BRAM, which the pblock tests use.

The earlier runs used `targeted_top` (16 LUTs, 55 FFs, no BRAM), built by `hw/build_targeted_top.tcl`. The `Design` row of `results_boards.md` gives the design of each board.

### What the test measures

For each board, on the same SK-RAFT server:

| Experiment | What |
| --- | --- |
| `connect`, `get_devices` | `SkraftFpga.connect` and the JTAG scan, one time. |
| `attach_first` | The first `client.attach(serial)` (`FpgaConnect` and `FpgaSelectDevice`) of the board. |
| `attach_second` | The second `attach` of the board, after the `release` of the first: the first of the repeats. |
| `attach` | 10 times `attach` (`--attach-repeats`), each followed by `release` (`FpgaClose`). The median. A failed attach is counted (the "Failed attaches" row) and the test goes on. |
| `upload`, `program` | `upload_design_to_server` (bit, ebd, ll, and `board.xdc` for the pblock tests) and `program_fpga`. |
| The tests of `main.py` | `rpc_version`, `read_register`, `read_1`, `read_100`, `write_1`, `write_100_seq`, `inject_at`, `inject_random_ess`, `inject_random_ff`, `inject_at_ff`, each through the API (`_api`) and the stub (`_raw`). |
| `inject_random_bram` | `FpgaRandomBitFlip` into the BRAM content bits (`inject_random(BRAM)`). The upsets are not corrected: the FPGA is programmed again after the test. |
| `inject_at_bram` | `FpgaBitFlip` at one BRAM content bit (`inject_at(..., BRAM)`), an even number of times, so the bit ends as it started. |
| `inject_random_pblock` | `FpgaRandomBitFlip` into the essential bits of `pblock_soft_sec_bram` (`inject_random(ESSENTIAL_CRAM, pblock=...)`). |
| `inject_random_exclude` | `FpgaRandomBitFlip` into the essential bits outside `pblock_soft_sec_bram` (`inject_random(ESSENTIAL_CRAM, exclude_pblock=...)`). Each call is three RPCs: `FpgaExcludePblocks`, the injection and `FpgaIncludePblocks`. |
| `readback_full` | `dev.readback`: all the CRAM frames of the device, 3 times. The time per frame is also given. |

The memory of each experiment:

- **Server**: the working set (RSS) of the SK-RAFT server process, sampled every 5 ms during the experiment. The peak, and the peak minus the value before the experiment. The script finds the server by the port it listens on (or by its name), so the server must run on the same computer.
- **Client**: the same for the Python process.
- **Python allocations**: the peak of the Python allocations of one call (`tracemalloc`), in a separate call that is not timed, because `tracemalloc` slows the calls down.

The script also gives, for each board, the number of frames and words per frame, the CRAM, essential, FF and BRAM bits of the design, the size of the bitstream, and the memory of the server after the programming. After the read, write and `inject_at` tests it checks that the test frames did not change, as `main.py` does. After the pblock tests it checks each injected bit against the area of the pblocks (`pblock_by_clause`): every bit of `inject_random_pblock` inside the pblock, no bit of `inject_random_exclude` inside the excluded pblocks (the "Pblock check" row). The pblock tests need `board.xdc` in the design folder; without it they are skipped.

### Run it

Requirements: the SK-RAFT server with a full licence (the trial counters are too small for the test), the boards on JTAG, Python with `skraft` and `psutil` (`pip install psutil`).

```bash
cd src
python multi_board.py                         # every board that is connected
python multi_board.py --boards basys3,zuboard # some of them
python multi_board.py --quick                 # 10 repeats instead of 50
python multi_board.py --attach-repeats 5      # 5 attach + release instead of 10
python multi_board.py --fresh                 # forget the boards of earlier runs
python multi_board.py --addr 127.0.0.1:3210  # another server
```

The script finds the serial number of each board from its part number (`get_devices`); set `serial` in `BOARDS` to choose a board when two boards have the same part. A board that is not connected is skipped. The results go to `src/results_boards.json`, and the comparison tables to `src/results_boards.md` (the boards, the times, the overhead of the Python API, and the memory of each experiment).

A run keeps the boards of the earlier runs in `results_boards.json` (unless `--fresh`), so the boards can be measured one at a time: connect one board, start the server, run `python multi_board.py --boards <board>`, and repeat with the next board. The table then has a column for each board. Measure one board at a time with server 1.0.0.alpha.34-11: with two boards on JTAG, the server panics in `(*Bus).DisconnectDevice` when a board is attached.

If a step fails on a board (for example `program_fpga`), the script keeps what it measured before the failure: the tests that did not run show a dash, and the "Error" row gives the error of the server.

To only program a board, without the test: `python program_zuboard.py` or `python program_pynqz2.py` (attach, upload, program and release, with the time of each step).

### Results

Server 1.0.3 (full licence), Python client 3.14.0 with the `skraft` API of this repository, on Windows 11, one board on JTAG at a time, 10 attach + release repeats, 2026-11-18. Median of each test, in ms.

| | Basys 3 (XC7A35T) | PYNQ-Z2 (XC7Z020) | ZUBoard 1CG (XCZU1CG) | TE0841-02 (XCKU040) |
| --- | --- | --- | --- | --- |
| CRAM frames x words | 5,568 x 101 | 10,262 x 101 | 7,997 x 93 | 32,592 x 123 |
| CRAM bits | 17,995,776 | 33,166,784 | 23,799,072 | 128,282,112 |
| Essential bits | 18,563 | 18,893 | 67,609 | 71,970 |
| Bitstream | 2.19 MB | 4.05 MB | 2.98 MB | 15.88 MB |
| `get_devices` (JTAG scan) | 209 | 236 | 174 | 487 |
| `attach`, 1st | 145 | 169 | 144 | 536 |
| `attach`, 2nd | 133 | 214 | 124 | 378 |
| `attach`, median of 10 | 140 | 163 | 140 | 374 |
| `upload` (bit, ebd, ll, xdc) | 128 | 385 | 257 | 715 |
| `program` | 1,544 | 2,792 | 2,032 | 10,530 |
| `read_1` / `read_100` | 1.13 / 26.4 | 1.21 / 27.4 | 1.30 / 24.6 | 1.46 / 32.4 |
| `write_1` / `write_100_seq` | 0.86 / 84.9 | 0.89 / 92.9 | 1.05 / 105.9 | 0.96 / 96.9 |
| `inject_at` | 1.63 | 1.86 | 1.99 | 1.85 |
| `inject_random_ess` | 1.68 | 1.97 | 1.96 | 1.82 |
| `inject_random_pblock` | 1.65 | 1.82 | 2.08 | 1.82 |
| `inject_random_exclude` | 2.44 | 2.58 | 3.35 | 2.94 |
| `inject_random_ff` / `inject_at_ff` | 3.53 / 3.53 | 3.72 / 3.73 | 8.66 / 8.81 | 8.39 / 8.24 |
| `readback_full` | 1,678 | 3,148 | 2,248 | 12,665 |
| `readback_full`, per frame | 0.301 | 0.307 | 0.281 | 0.389 |
| Server RSS after `program` | 172 MB | 243 MB | 214 MB | 1,191 MB |
| Server, `get_devices` (peak - before) | +22 MB | +61 MB | +26 MB | +199 MB |
| Client, `readback_full` (peak - before) | +58 MB | +104 MB | +80 MB | +425 MB |
| Failed attaches, changed test frames, wrong pblock injections | 0, 0, 0 | 0, 0, 0 | 0, 0, 0 | 0, 0, 0 |

- **Attach** takes 120 to 210 ms on the Basys 3, the PYNQ-Z2 and the ZUBoard, and 350 to 540 ms on the TE0841. The 1st and the 2nd attach take about the same time, except on the TE0841, where the 1st takes about 160 ms more. With server 1.0.0.alpha.34 (2026-11-06), an attach took 20 to 50 s and the JTAG scan 18 to 62 s.
- In these runs, the 1st attach of the Basys 3, the ZUBoard and the PYNQ-Z2 was not the first since the server started: an earlier run on the same server had attached the board. Their first runs gave the same 140 to 160 ms. The TE0841 run was the first attach of the board on the server.
- **The calls on one frame** (reads, writes, `inject_at`, injections in essential bits, also limited to a pblock) take 1 to 2 ms on the four boards. Limiting the injection to a pblock costs nothing; excluding pblocks costs 0.6 to 1.4 ms, for the two extra calls (`FpgaExcludePblocks`, `FpgaIncludePblocks`).
- **The injections in flip-flops** take about 2.4 times longer on the UltraScale and UltraScale+ devices (8.3 to 8.8 ms) than on the 7 series boards (3.5 to 3.7 ms).
- **`readback_full`** takes about 0.3 ms per frame (0.39 ms for the 123-word frames of the XCKU040), so its time, and the memory of the client, grow with the device.
- **Memory**: the server is at 170 to 250 MB after the programming on the small devices, and at 1.2 GB on the XCKU040.
- **Essential bits**: the same 16 LUTs and 55 FFs give 3.6 to 3.9 times more essential bits on the UltraScale and UltraScale+ devices than on the 7 series boards.

The results of server 1.0.0.alpha.34 are in `src/results_boards_2026-11-06.md`.
