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

For example, if a bit flip takes 1.7 ms in Python and `rpc_version` takes about 0.3 ms, then about 1.4 ms is in the server and the hardware, and a faster client cannot remove it.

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
| `inject_random_ess` | `FpgaRandomBitFlip` into the essential bits. |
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

2026-12-14, Basys 3 (XC7A35T), SK-RAFT server 1.0.13-beta.8 and client 1.0.13-beta.9 on the same Windows computer. Median of each test, in ms:

| Test | Python API | Python stub |
| --- | --- | --- |
| `rpc_version` | - | 0.324 |
| `read_register` | 0.590 | 0.560 |
| `read_1` | 1.190 | 1.156 |
| `read_100` | 28.3 | 26.2 |
| `write_1` | 0.848 | 0.884 |
| `write_100_seq` | 85.3 | 84.8 |
| `inject_at` | 1.714 | 1.649 |
| `inject_random_ess` | 1.632 | 1.617 |
| `inject_random_ff` | 3.419 | 3.456 |
| `inject_at_ff` | 3.460 | 3.497 |

The frame checks found 0 changed frames.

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

A run keeps the boards of the earlier runs in `results_boards.json` (unless `--fresh`), so the boards can be measured one at a time: connect one board, start the server, run `python multi_board.py --boards <board>`, and repeat with the next board. The table then has a column for each board.

If a step fails on a board (for example `program_fpga`), the script keeps what it measured before the failure: the tests that did not run show a dash, and the "Error" row gives the error of the server.

To only program a board, without the test: `python program_zuboard.py` or `python program_pynqz2.py` (attach, upload, program and release, with the time of each step).

### Results

The results of the last runs are in the files that the scripts wrote:

- `src/results_boards_targeted_top.md`: `multi_board.py --design targeted_top` on the ZUBoard 1CG.
- `src/results_attach.md`: `attach_test.py` on the four boards.
