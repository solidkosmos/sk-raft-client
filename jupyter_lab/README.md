# SK-RAFT notebooks

Jupyter notebooks that introduce SK-RAFT and fault injection in AMD-Xilinx FPGAs, step by step. Each notebook has its own code, explains each SK-RAFT call, and uses one of the prebuilt example designs for the Basys 3 or the ZedBoard.

Start with `00_start_here.ipynb`.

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

## Requirements

- The SK-RAFT server, installed and with an active licence.
- A Basys 3 or a ZedBoard, connected to the server computer through its USB JTAG cable.
- The prebuilt design files in `get_started/hw/design_examples/<board>/<top>/`.
- Python 3.9 or a later version, with the `skraft` client and JupyterLab.

## Run JupyterLab

1. Install JupyterLab in the virtual environment `.venv` of the examples folder, one time. The SK-RAFT setup installs the `skraft` client in this environment. The installation needs internet access.
   - Windows: double-click `get_started\install_jupyter.bat`.
   - Linux: in the examples folder, type `sh get_started/install_jupyter.sh`.
2. Connect the board to the server computer through its USB JTAG cable. Close the Vivado Hardware Manager: only one program can use a JTAG cable at a time.
3. Start the SK-RAFT server and JupyterLab together. Type in a terminal:

   ```
   sk-raft -mode=jupyter
   ```

   JupyterLab opens in your web browser. Keep the terminal open while you use the notebooks.

If the server already runs, or runs on a different computer, start only JupyterLab. In the examples folder, type `.venv\Scripts\jupyter lab` on Windows, or `.venv/bin/jupyter lab` on Linux. For a server on a different computer, set `SK_RAFT_SERVER_IP` in each notebook to the address of that computer.

To stop JupyterLab, select **File > Shut Down** in JupyterLab.

## Run the labs

1. In the file browser of JupyterLab (on the left), open the `jupyter_lab` folder. Double-click `00_start_here.ipynb`.
2. If JupyterLab asks for a kernel, select **Python 3 (ipykernel)**.
3. In the settings cell at the top, set these values. Then run the cell.

   | Value | Set it to |
   | --- | --- |
   | `SK_RAFT_SERVER_IP` | The address of the server computer. `"127.0.0.1"` if the server runs on this computer. |
   | `SK_RAFT_SERVER_PORT` | The TCP port of the server. The default is `50051`. |
   | `BOARD` | Your board: `"basys3"` or `"zedboard"`. |
   | `SERIAL_NUMBER` | The serial number of your board. `None` selects the first board that the server lists. |

   Each notebook has its own settings cell. Set the same values in each notebook.
4. Run the cells one at a time, from top to bottom. Read the text above a cell, then click the cell and push Shift+Enter. While a cell runs, it shows `[*]` on its left. Wait until it shows a number before you run the next cell.
5. Run all of `00_start_here` first. It checks Python and the `skraft` client, extracts the prebuilt design files, and connects to your board. The other notebooks need these design files.
6. In notebooks 01 to 08, the cell "Connect and program the FPGA" programs the FPGA with the design of the notebook. Wait until the cell prints `Programmed <serial number> (<part>) with <design>.` Then continue. Notebooks 00 and 09 do not program the FPGA.
7. In notebooks 01 to 09, run the last cell: "Release the board", or "Clean the device and release the board". It releases the board and closes the connection, and prints `Released the board and closed the connection.` Then open the next notebook. `00_start_here` releases the board in its Step 5.
8. Do the notebooks in the order of the table.

### If a cell fails

- **`the server serves only one client and another client is connected`**: another notebook or script holds the connection. Run the last cell of that notebook, or select **Kernel > Shut Down Kernel** in it. Then run the cell again.
- **The server lists no board**: make sure that the board is on and its USB JTAG cable is connected, and that the Vivado Hardware Manager is closed. Then run the cell again.
- **A design file is not found**: run `00_start_here` again. Its Step 3 extracts the prebuilt design files.
- **A cell runs too long**: click the stop button (Interrupt the kernel). Then run the last cell of the notebook, to release the board.

## Rules for all the notebooks

- The server serves one client at a time. Run the last cell of a notebook before you open the next notebook, or shut down the kernel of the notebook.
- To stop a long cell, click the stop button (Interrupt the kernel).
- To remove all upsets from the FPGA, program the FPGA again. Each notebook programs the FPGA at its start.
