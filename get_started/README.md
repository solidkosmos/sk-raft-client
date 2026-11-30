# SK-RAFT getting-started examples

## Layout

```
get_started/
├── example1/ .. example6/               SK-RAFT client examples (src/main.py, NOTEBOOK.ipynb)
├── speed_test/                          the time of the SK-RAFT functions (src/main.py)
├── list_devices.py                      lists the boards connected to the server
├── install_client.bat, .sh              installs the skraft client into .venv 
├── install_jupyter.bat, .sh             installs JupyterLab into .venv, for the notebooks
├── open_terminal.bat, .sh               opens a terminal with .venv active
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

## Requirements

- Tested with Vivado 2025.2. 
- Python 3.9 or a later version, with the `skraft` package (`api/python`). The SK-RAFT setup installs it in the virtual environment `.venv` of the examples folder. Open a terminal for the examples with `open_terminal.bat` in this folder (Windows), or with `sh get_started/open_terminal.sh` in the root folder of the examples (Linux). In a clone of the repository from GitHub, install the client first with `install_client.bat` or `sh get_started/install_client.sh`. Refer to [Installation](../README.md#installation).
- SK-RAFT server
- Target FPGA board connected via JTAG to the SK-RAFT server.
- The design files are listed in each example's README. The script uploads these files to the server.

## Prebuilt design files

SolidKosmos supplies prebuilt design files for the Basys 3 (`basys3`) and the ZedBoard (`zedboard`) in `hw/design_examples/design_examples.zip`. To extract them, run the script for your operating system:

```bash
cd hw/design_examples
./unzip_designs.sh        # Linux
.\unzip_designs.bat       # Windows
```

The script extracts the bitstream and the EBD, LL and XDC files of each design to `hw/design_examples/<board>/<top>/`. Then set `BOARD` in the `main.py` of the example to your board.

For all other boards, build the design as described below.

## Build a design

The script `create_project.tcl` (in `hw/`) does the full build, from synthesis to bitstream. Then it copies the results to the folder where the `main.py` of that example expects them. You can run the example immediately after the build.

```bash
cd hw
vivado -mode batch -source create_project.tcl -tclargs <device> <top>
```

`<device>` selects the board. `<top>` selects the example:

| `<top>` | Example |
| --- | --- |
| `targeted_top` | example1 |
| `bscan_adder_top` | example2, example5 |
| `ff_lut_top` | example3 |
| `brams_top` | example4, speed_test |
| `bram_readback_writeback_top` | example6 |

SolidKosmos tested and supplies only `basys3` and `zedboard` as `<device>`. To add your own board, refer to "Build a bitstream" in [`hw/README.md`](hw/README.md#build-a-bitstream). That section tells you how to:

1. Copy `xdc/custom_template/`.
2. Write the pins of your board.
3. Add your board to `device_info`.
4. Run the build command.

To open the project in the Vivado GUI after the build, add `-gui` at any position in the arguments. Vivado then stays open. For example:

```bash
vivado -mode batch -source create_project.tcl -tclargs zedboard brams_top -gui
```

After a successful build, the script copies the bitstream, the EBD file, the LL file and `board.xdc` into `hw/design_examples/<device>/<top>/`. If this folder does not exist (for example, for your own board), the script creates it. You do not have to copy files manually.

### BRAM hold register pass (`brams_top`)

For `brams_top`, the build runs the BRAM hold register pass before `opt_design`. The pass is in [`auxiliary_components/bram_hold_pass`](../auxiliary_components/bram_hold_pass/README.md).

An SK-RAFT access to BRAM content frames (readback, inject, revert) overwrites the output latch of the block RAMs without an output register. The stored content does not change, but the design would read the overwritten value after the clock resumes. The pass adds a hold register (a flip-flop on the opposite clock edge) behind each BRAM output in use, so the design keeps the word it read before the freeze.

The build prints the report of the pass, and also writes it to `bram_hold_pass.rpt` in the `impl_1` run directory. For `brams_top`, the report shows the read port of `soft_sec_bram` as held. The other tops have no block RAM, so the build does not run the pass for them.

The prebuilt `brams_top` files in `design_examples.zip` were built with the pass.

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

### Run an example in JupyterLab

Examples 1 to 6 also have a notebook, `NOTEBOOK.ipynb`, in the folder of the example. The notebook does the steps of `main.py` in cells, with the explanations of the README between them.

1. Install JupyterLab into `.venv` one time. It needs internet access. On Windows, double-click `install_jupyter.bat` in this folder. On Linux, run `sh get_started/install_jupyter.sh` in the root folder of the examples. If `.venv` does not exist, the script installs the client first, with `install_client`.
2. Start the SK-RAFT server in Jupyter mode:

   ```
   sk-raft -mode=jupyter
   ```

   The server also starts JupyterLab from `.venv`. If `.venv` has no JupyterLab, the server runs `install_jupyter` first. Server 1.0.3 does not have the Jupyter mode. With this server, start the server with `sk-raft`, and start JupyterLab yourself: in the terminal of `open_terminal`, type `jupyter lab`.
3. In JupyterLab, open `get_started/exampleN/NOTEBOOK.ipynb`, and run the cells in order.

The notebook is different from `main.py`:

- Its first cells install the client from `api/python` into the kernel and extract the prebuilt design files.
- It attaches to the board with the serial number `SERIAL_NUMBER`, not to the first board that the server lists. In the setup cell, set `SERIAL_NUMBER` to the serial number of your board (`python get_started/list_devices.py` shows it), and set `SK_RAFT_SERVER_IP` and `BOARD`.
- Examples 1 to 5 do a fixed number of injections or trials, `N_OF_INJECTIONS`, and do not wait for the Enter key.
- The paths of the design files are relative to the folder of the notebook.
- No cell releases the board or closes the connection. To use the board from `main.py` or from another notebook, restart or shut down the kernel first.

