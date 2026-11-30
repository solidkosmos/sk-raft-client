# SK-RAFT notebooks

Jupyter notebooks that introduce SK-RAFT and fault injection in AMD-Xilinx FPGAs, step by step. Each notebook has its own code, explains each SK-RAFT call, and uses one of the prebuilt example designs for the Basys 3 or the ZedBoard.

Start with `00_start_here.ipynb`.

| Notebook | Subject | Design |
| --- | --- | --- |
| `00_start_here` | Set up and connect | None |

## Requirements

- The SK-RAFT server, installed and with an active licence.
- A Basys 3 or a ZedBoard, connected to the server computer through its USB JTAG cable.
- The prebuilt design files in `get_started/hw/design_examples/<board>/<top>/`.
- Python 3.9 or a later version, with the `skraft` client and JupyterLab.

## Open the notebooks

The SK-RAFT setup installs the `skraft` client in the virtual environment `.venv` of the examples folder. Install JupyterLab in the same environment one time. Then start JupyterLab from the examples folder.

Windows: double-click `get_started\open_terminal.bat`. Then type these commands in the terminal that opens:

```bat
python -m pip install jupyterlab
python -m jupyter lab jupyter_lab
```

Linux: in the examples folder, type these commands:

```bash
sh get_started/open_terminal.sh
python -m pip install jupyterlab
python -m jupyter lab jupyter_lab
```

JupyterLab opens in your web browser. The notebooks use the kernel **Python 3 (ipykernel)** of `.venv`.

Start the SK-RAFT server before you run a notebook: type `sk-raft` in a terminal.

## Rules for all the notebooks

- The server serves one client at a time. Run the last cell of a notebook before you open the next notebook, or shut down the kernel of the notebook.
- To stop a long cell, click the stop button (Interrupt the kernel).
- To remove all upsets from the FPGA, program the FPGA again. Each notebook programs the FPGA at its start.
