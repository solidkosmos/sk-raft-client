# SK-RAFT getting-started examples

## Layout

```
get_started/
├── example1/ .. example6/               SK-RAFT client examples (src/main.py)
├── speed_test/                          the time of the SK-RAFT functions (src/main.py)
├── list_devices.py                      lists the boards connected to the server
└── hw/                                  Vivado project (create_project.tcl)
    ├── design_examples/                 design files: design_examples.zip and build output
    ├── sources_1/new/                   VHDL sources
    └── xdc/                             basys3/, zedboard/, custom_template/
```

## Examples

| # | Example | Design | Purpose |
| --- | --- | --- | --- |
| 1 | [example1](example1/README.md) | [`targeted_top`](hw/sources_1/new/targeted_top.vhd) (two 16-bit shift registers with a feedback loop, each in its own pblock, with their parities on two LEDs) | Showing how to perform fault injection (FI) into random CRAM bits, random essential CRAM bits, and targeted FI into a Pblock. |
| 2 | [example2](example2/README.md) | [`bscan_adder_top`](hw/sources_1/new/bscan_adder_top.vhd) (simplex adder and TMR adder, each in its own pblock. Input and output are provided via BSCAN) | Showing how to set up and control a design during fault campaigns through BSCAN. |
| 3 | [example3](example3/README.md) | [`ff_lut_top`](hw/sources_1/new/ff_lut_top.vhd) (flip-flop shift register and LUTRAM) | Showing how to inject faults into the ARAM layer, e.g., flip-flop and LUTRAM contents. |
| 4 | [example4](example4/README.md) | [`brams_top`](hw/sources_1/new/brams_top.vhd) (one BRAM with a Hamming SEC code for each byte) | Showing how to inject faults into the content of a BRAM (ARAM, block type 1 frames), and how a SEC code corrects them. |
| 5 | [example5](example5/README.md) | [`bscan_adder_top`](hw/sources_1/new/bscan_adder_top.vhd) (the design of example 2: the three BSCAN registers are components of the design hierarchy) | Showing how to list the components of a design as a tree, from the flip-flop nets of the LL file, and how to perform random fault injection into the flip-flops of one component, with the net of each flip-flop that an upset hits. |
| 6 | [example6](example6/README.md) | [`bram_readback_writeback_top`](hw/sources_1/new/bram_readback_writeback_top.vhd) (one BRAM with the built-in ECC, no output register, no hold register) | Showing why a BRAM needs a hold register: SK-RAFT and the design share the write and read paths of the BRAM. A configuration read changes the BRAM output while the clock is stopped, and the built-in ECC encoder makes new parity bits for an injected bit, so the ECC does not see it. |

[`speed_test`](speed_test/README.md) measures the time of the main SK-RAFT functions on `brams_top`, the design of example 4: the programming, the frame reads and writes, the full readback, the flip-flop and BRAM injections, and the CRAM and essential CRAM scrubbing.

Each example operates with one design. The README of each example shows how to create the files that the SK-RAFT client script uploads to the SK-RAFT server for testing. These files are the bitstream and the EBD, LL and XDC files where necessary. Vivado builds these files from the `sources_1/new/*.vhd` files of that design in [`hw`](hw/).

## Before you start

Install SK-RAFT, start **sk-raft server** and open a terminal with `scripts/open_terminal` ([Get started](../docs/get-started.md)). Connect only the target board: the examples attach to the first board that the server lists.

## Prebuilt design files

SolidKosmos supplies prebuilt design files for the Basys 3 (`basys3`) and the ZedBoard (`zedboard`) in `hw/design_examples/design_examples.zip`. To extract them, run the script for your operating system:

```bash
cd hw/design_examples
./unzip_designs.sh        # Linux
.\unzip_designs.bat       # Windows
```

The script extracts the bitstream and the EBD, LL, placement JSON and XDC files of each design to `hw/design_examples/<board>/<top>/`. The SK-RAFT GUI uses the placement JSON (`<top>_placement.json`) to show the modules of the design on the floorplan. Then set `BOARD` in the `main.py` of the example to your board.

For all other boards, build the design as described below.

## Build a design

To build the designs yourself, for example for another board, run `create_project.tcl` in [`hw`](hw/README.md#build-a-bitstream):

```bash
cd hw
vivado -mode batch -source create_project.tcl -tclargs <board> <top>
```

| `<top>` | Example |
| --- | --- |
| `targeted_top` | example1 |
| `bscan_adder_top` | example2, example5 |
| `ff_lut_top` | example3 |
| `brams_top` | example4, speed_test |
| `bram_readback_writeback_top` | example6 |

The script copies the bitstream, EBD, LL, placement JSON and XDC files to `hw/design_examples/<board>/<top>/`, where the example expects them. [`hw/README.md`](hw/README.md) explains how to add your own board and what the BRAM hold register pass does for `brams_top`.

## Run an example

Run the example in the terminal that `open_terminal.bat` or `open_terminal.sh` opens, or in another terminal where the virtual environment of the client is active. The terminal of `open_terminal` starts in the root folder of the repository:

```bash
cd get_started/exampleN/src
python main.py
```

The examples do not use command-line options. To configure an example, change the constants at the top of its `main.py`: `SK_RAFT_SERVER_IP`, `BOARD` and the other constants of that example. Then run the script. Each example attaches to the first board that the server lists, so connect only the target board to the server. To see the boards that the server finds, run `python get_started/list_devices.py` in the root folder of the repository.

Each example ends with exit code 0 when it is done, 1 on an error and 130 after Ctrl+C.

Examples 1 to 5 inject faults until you press Enter. Then the example continues to its next step, or it stops. Example 6 injects one fault and runs without input. The speed test (`get_started/speed_test/src`) runs without input, and programs the FPGA again at the end.

Examples 1 and 2 correct each upset. Examples 3, 4, 5 and 6 program the FPGA again at the end.

Each example programs the FPGA at the start. Thus you can run the examples in any order, also after you stop one with Ctrl+C. If you write your own script, program the FPGA first.

### Notebooks

The notebooks in [`jupyter_lab`](../jupyter_lab/README.md#notebooks-of-the-lab) teach the subjects of these examples step by step, with the same prebuilt designs.
