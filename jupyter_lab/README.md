# SK-RAFT notebooks

Jupyter notebooks that introduce SK-RAFT and fault injection on AMD-Xilinx FPGAs, step by step. Each notebook includes its own code, explains each SK-RAFT call, and uses one of the prebuilt example designs for the Basys 3 or the ZedBoard. We also provide Tcl implementation scripts for each example design to support custom boards. 

## Requirements

- The SK-RAFT server, installed and with an active licence.
- A Basys 3 or a ZedBoard, connected to the server computer through its USB JTAG cable.
- The prebuilt design files in `get_started/hw/design_examples/<board>/<top>/`.
- Python 3.9 or a later version, with the `skraft` client and JupyterLab.

## Run JupyterLab examples

1. Connect the board to your PC through its USB JTAG cable. Close the Vivado Hardware Manager: only one program (i.e., SK-RAFT) can use a JTAG cable at a time.
2. Start `sk-raft` in Jupyter mode. JupyterLab opens in your web browser. 
   1. Windows: Double-click on the sk-raft jupyter shortcut in the start menu
   2. Linux: run `sk-raft -mode=jupyter`
3. In the file browser of JupyterLab (on the left), open the `jupyter_lab` folder. Double-click `00_start_here.ipynb`. If JupyterLab asks for a kernel, select **Python 3 (ipykernel)**.
4. If you have not used Jupyter notebooks before, do the short tutorial **How to use JupyterLab** at the start of `00_start_here`. The [Quick start](#quick-start-with-jupyterlab) table below lists the main actions.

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

## Troubleshooting - If a cell fails

- **`the server serves only one client and another client is connected`**: another notebook or script holds the connection. Run the last cell of that notebook, or select **Kernel > Shut Down Kernel** in it. Then run the cell again.
- **The server lists no board**: make sure the board is on, its USB JTAG cable is connected, and Vivado Hardware Manager is closed. Then run the cell again.
- **A design file is not found**: run `00_start_here` again. Its Step 3 extracts the prebuilt design files.
- **A cell runs too long**: click the stop button (Interrupt the kernel). Then run the last cell of the notebook, to release the board.

## Rules for all the notebooks

- The server serves one client at a time. Run the last cell of a notebook before you open the next notebook, or shut down the kernel of the notebook.
- To stop a long cell, click the stop button (Interrupt the kernel).
- To remove all upsets from the FPGA, program the FPGA again. Each notebook programs the FPGA at its start.

## Notebooks of the lab
| Notebook | Subject | Design |
| --- | --- | --- |
| `00_start_here` | Set up and connect | None |
| `01_configuration_memory` | The configuration memory: frames, readback and the location of a bit | `targeted_top` |
| `02_cram_injection` | Inject faults into the configuration memory | `targeted_top` |
| `03_bscan_io` | Write inputs and read outputs through JTAG (BSCAN) | `bscan_adder_top` |
| `04_campaign_simplex_vs_tmr` | A fault-injection campaign: a simplex adder against a TMR adder | `bscan_adder_top` |
| `05_application_memory` | Inject faults into flip-flops, LUTRAM and RTL components | `ff_lut_top` |
| `06_bram_and_ecc` | Inject faults into block RAM content, and correct them with an ECC | `brams_top` |
| `07_bram_hold_register` | Why a BRAM output needs a hold register | `bram_readback_writeback_top` |
| `08_readback_scrubbing` | Find and correct upsets with readback scrubbing | `targeted_top` |
| `09_xadc_sensors` | Read the temperature and the supply voltages of the FPGA | None |
