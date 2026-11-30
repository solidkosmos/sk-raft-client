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

## Open the notebooks

The SK-RAFT setup installs the `skraft` client in the virtual environment `.venv` of the examples folder. Install JupyterLab in the same environment one time. It needs internet access. On Windows, double-click `get_started\install_jupyter.bat`. On Linux, in the examples folder, type:

```bash
sh get_started/install_jupyter.sh
```

Then start the SK-RAFT server in Jupyter mode. The server also starts JupyterLab from `.venv`:

```
sk-raft -mode=jupyter
```

Server 1.0.3 does not have the Jupyter mode. With this server, start the server with `sk-raft` in a terminal, and start JupyterLab yourself. Open a terminal with the client: on Windows, double-click `get_started\open_terminal.bat`; on Linux, type `sh get_started/open_terminal.sh` in the examples folder. Then type:

```bash
python -m jupyter lab jupyter_lab
```

JupyterLab opens in your web browser. The notebooks use the kernel **Python 3 (ipykernel)** of `.venv`.

## Rules for all the notebooks

- The server serves one client at a time. Run the last cell of a notebook before you open the next notebook, or shut down the kernel of the notebook.
- To stop a long cell, click the stop button (Interrupt the kernel).
- To remove all upsets from the FPGA, program the FPGA again. Each notebook programs the FPGA at its start.
