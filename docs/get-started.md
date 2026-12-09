# Get started

This page takes you from the installer to your first injected fault. It takes about 15 minutes.

If you have a Digilent Basys 3 or a ZedBoard, you can use the prebuilt designs and do not need Vivado. For any other board, check [Device support](device-support.md) first, then build the example designs for your board ([Examples](examples.md#build-the-designs-for-your-own-board)).

## Install SK-RAFT

Run the installer that SolidKosmos sent you:

- **Windows:** extract the zip file and run `SK-RAFT-<version>-Setup.exe`.
- **Linux:** extract the `.tar.gz` file and run `sudo ./install.sh`.

The installer:

1. installs the server,
2. activates your licence (online trial key by default, or a USB dongle),
3. copies this repository (the SK-RAFT Client) to `Documents\SolidKosmos\sk-raft\v<version>\sk-raft-client` (Linux: `~/SolidKosmos/sk-raft/v<version>/sk-raft-client`), with the Python client and JupyterLab ready in its `.venv` folder.

[Installation](installation.md) describes each page of the installer, other folders, updates and unattended installation.

## Connect the board

1. Connect the board to the computer through its USB JTAG cable, and power it on.
2. If you use a USB dongle, plug it in.
3. Close the Vivado Hardware Manager. Only one program can use a JTAG cable at a time.

On Linux, log out and log in again after the installation. The installer adds you to the group `solidkosmos`, which can open the JTAG cable, and the membership takes effect at the next login ([Requirements](requirements.md#jtag-cable)).

## Run the notebooks (recommended)

Start the SK-RAFT server in Jupyter mode:

- **Windows:** open the Start menu, type `sk-raft jupyter` and press Enter. The shortcut is in **All apps > SolidKosmos**. From a terminal: `"C:\Program Files\SolidKosmos\sk-raft\bin\v<version>\sk-raft.exe" -mode=jupyter`
- **Linux:** select **sk-raft jupyter** in the applications menu. From a terminal: `/opt/SolidKosmos/sk-raft/bin/v<version>/sk-raft -mode=jupyter`

The server starts in a terminal window and JupyterLab opens in your web browser. Keep the server window open while you work. To stop both, press `Ctrl+C` in that window.

JupyterLab opens on the `jupyter_lab` folder of your copy of the client. Open `00_start_here.ipynb` and run its cells with `Shift+Enter`. The notebook checks Python and the `skraft` client, extracts the prebuilt designs, and connects to the server and your board.

Then continue with the notebooks `01` to `09`. `02_cram_injection` injects the first faults. They teach SK-RAFT step by step ([`jupyter_lab`](../jupyter_lab/README.md#notebooks-of-the-lab)).

## Or run the examples from a terminal

1. Start the SK-RAFT server. Keep its window open.
   - **Windows:** open the Start menu, type `sk-raft server` and press Enter. From a terminal: `"C:\Program Files\SolidKosmos\sk-raft\bin\v<version>\sk-raft.exe"`
   - **Linux:** select **sk-raft server** in the applications menu. From a terminal: `/opt/SolidKosmos/sk-raft/bin/v<version>/sk-raft`
2. Open a terminal with the Python client ready: double-click `scripts\open_terminal.bat` (Linux: `sh scripts/open_terminal.sh` in the root folder of the client).
3. Check that the server sees your board:

   ```bash
   python get_started/list_devices.py
   ```

   It prints the serial number and part number of each board.
4. Extract the prebuilt designs and run the first example:

   ```bash
   cd get_started/hw/design_examples
   .\unzip_designs.bat              # Linux: ./unzip_designs.sh
   cd ../../example1/src
   python main.py
   ```

   Set `BOARD` at the top of `main.py` to `basys3` or `zedboard` first.

## If something does not work

Look up the message in [Troubleshooting](troubleshooting.md). The most common causes are:

- the Vivado Hardware Manager still holds the JTAG cable,
- on Linux, you did not log out and log in again after the installation,
- another notebook or script is still connected to the server (the server serves one client at a time).

## Next steps

| To do this | Read |
| --- | --- |
| Understand CRAM, ARAM, essential bits and bit locations | [Concepts](concepts.md) |
| Prepare your own design for clean results | [Design rules](design-rules.md) |
| Find the code for a task | [Cheat sheet](cheatsheet.md) |
| Look up a function | [Python API reference](https://solidkosmos.github.io/) (online) |
| Check what SK-RAFT supports on your device | [Device support](device-support.md) |
| Use SK-RAFT in a radiation test | [Application examples](../application_examples/README.md) |
