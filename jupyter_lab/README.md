# SK-RAFT notebooks

Jupyter notebooks that introduce SK-RAFT and fault injection on AMD-Xilinx FPGAs, step by step. Each notebook includes its own code, explains each SK-RAFT call, and uses one of the prebuilt example designs for the Basys 3 or the ZedBoard. We also provide Tcl implementation scripts for each example design to support custom boards. 

## Start JupyterLab

Connect a Basys 3 or a ZedBoard, close the Vivado Hardware Manager, and start the SK-RAFT server in Jupyter mode:

- **Windows:** open the Start menu, type `sk-raft jupyter` and press Enter (the shortcut is in **All apps > SolidKosmos**).
- **Linux:** select **sk-raft jupyter** in the applications menu, or type `/opt/SolidKosmos/sk-raft/bin/v<version>/sk-raft -mode=jupyter` in a terminal.

JupyterLab opens in your web browser. It opens on this folder: open `00_start_here.ipynb`. If JupyterLab asks for a kernel, select **Python 3 (ipykernel)**.

The requirements and the full first steps are in [Get started](../docs/get-started.md#run-the-notebooks-recommended).

## Quick start with JupyterLab 

The notebook `00_start_here` starts with a short tutorial, **How to use JupyterLab**: it shows how to run the cells, how the kernel keeps the variables, and how to stop and restart. This table lists the main actions:

| Action | How |
|---|---|
| Run cell, go to next | `Shift+Enter` |
| Run cell, stay | `Ctrl+Enter` |
| Run cell, add new cell below | `Alt+Enter` |
| Run all cells | Menu: Run > Run All Cells |
| Restart and run all | Menu: Kernel > Restart Kernel and Run All Cells |
| Stop a running cell | `I, I` (press `Esc` first) |

## If a cell fails

The common notebook errors and their fixes are in [Troubleshooting](../docs/troubleshooting.md#notebooks).

## Rules for all the notebooks

- The server serves one client at a time. Run the last cell of a notebook before you open the next notebook, or shut down the kernel of the notebook.
- To stop a long cell, click the stop button (Interrupt the kernel).
- To remove all upsets from the FPGA, program the FPGA again. Each notebook programs the FPGA at its start.

## Notebooks of the lab

| Notebook | Subject | Design | Same subject as |
| --- | --- | --- | --- |
| `00_start_here` | Set up and connect | None | |
| `01_configuration_memory` | The configuration memory: frames, readback and the location of a bit | `targeted_top` | example 1 |
| `02_cram_injection` | Inject faults into the configuration memory | `targeted_top` | example 1 |
| `03_bscan_io` | Write inputs and read outputs through JTAG (BSCAN) | `bscan_adder_top` | example 2 |
| `04_campaign_simplex_vs_tmr` | A fault-injection campaign: a simplex adder against a TMR adder | `bscan_adder_top` | example 2 |
| `05_application_memory` | Inject faults into flip-flops, LUTRAM and RTL components | `ff_lut_top` | examples 3 and 5 |
| `06_bram_and_ecc` | Inject faults into block RAM content, and correct them with an ECC | `brams_top` | example 4 |
| `07_bram_hold_register` | Why a BRAM output needs a hold register | `bram_readback_writeback_top` | example 6 |
| `08_readback_scrubbing` | Find and correct upsets with readback scrubbing | `targeted_top` | `readback_scrubbing` |
| `09_xadc_sensors` | Read the temperature and the supply voltages of the FPGA | None | `xadc_monitor` |

The examples are in [`get_started`](../get_started/README.md) and [`application_examples`](../application_examples/README.md).
