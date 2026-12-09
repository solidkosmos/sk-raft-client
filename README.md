<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/sk-raft-logo-dark-bg.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/sk-raft-logo-light-bg.svg">
  <img alt="SK-RAFT by SolidKosmos" src="docs/images/sk-raft-logo-light-bg.svg">
</picture>

# SK-RAFT: An EDA tool for emulating SEUs in digital designs implemented on AMD-Xilinx programmable FPGA devices

[![Beta](https://img.shields.io/badge/beta-v1.0.13--beta.2-orange)](https://solidkosmos.gr/#try)
[![API reference](https://img.shields.io/badge/API%20reference-solidkosmos.github.io-informational)](https://solidkosmos.github.io/)

SK-RAFT is an EDA software tool for emulating Single Event Upsets (SEUs) in digital circuits implemented on AMD-Xilinx programmable FPGA (Field-Programmable Gate Array) devices. The user connects the SK-RAFT software to the FPGA via JTAG and performs the reliability analysis needed to understand and evaluate the effects of radiation-induced bit flips in the implemented circuit.  

## How to get started?  

1. **Request a 30-day Free Trial (full features, no limitations)**: [https://solidkosmos.gr/#try](https://solidkosmos.gr/#try).
2. Install SK-RAFT
3. Run our  [*JupyterLab*](jupyter_lab/README.md) examples in *JupyterLab* or run them as standalone Python scripts from the command line.

The following shows a hello world example, all written in a Python script: a simplex (no redundancy) and a TMR-based adder (get started [example 2](get_started/example2/README.md)).

![example2_bscan_adder_top_abstract](get_started/example2/images/example2_bscan_adder_top_abstract.svg)

![SK-RAFT runs fault injection trials on a Basys 3. In each trial, it flips one essential bit of a simplex adder and one essential bit of a TMR adder. The simplex adder gives wrong results in approximately 45% of the trials. The TMR adder gives wrong results in approximately 2.6% of the trials.](docs/images/sk-raft-demo.gif)

In each trial, SK-RAFT injects one random fault (bitflip) into an essential configuration bit of the simplex adder and one into a random essential configuration bit of the TMR adder. The Python script then assesses each adder's SEU vulnerability using the vulnerability factor (VF) metric:

VF = # wrong results / # injected faults (bitflips)

This repository contains many open-source examples, from hello-world examples to real fault-injection campaigns on a RISC-V processor. 

## Features

- Fault Injection in 

  - Configuration RAM (CRAM) of any programmable tile, including CLBs, DSPs, BRAMs, IOBs, and routing resources. CRAM stores the bits that define the digital design's functionality.
  - Application RAM (ARAM) is the memory that retains the circuit's state during operation, i.e., Flip Flop (FF), BRAM, and LUTRAM contents

- Targeted faults into

  - Only the Essential CRAM bits (Ebits) that can corrupt the implemented circuit. In this way, the user does not need to spend time injecting and testing faults in unused programmable resources. This saves testing time.  

  - Specific PBLOCKs. The user can floorplan the design and target faults within any PBLOCK. 

  - CRAM and ARAM (FF, BRAM, and LUTRAM) of any component specified in a hierarchical RTL design.

- Sending and receiving data via BSCAN:

  - Users can provide test vectors and retrieve data from a circuit using the BSCAN primitive. This allows you to check whether a bit-flip fault in a targeted memory propagates to the output, making it observable.

- External configuration memory scrubbing

See all features in [SK-RAFT-main-functions.md](docs/SK-RAFT-main-functions.md).

## How SK-RAFT operates

SK-RAFT follows a server-client operating model:

- Server side: The SK-RAFT server connects to an AMD-Xilinx FPGA via an FTDI JTAG cable.
- Client side: A client (all Python-based examples in this repository) makes gRPC requests to the server over TCP/IP. 

For example, to inject a fault, your script sends a gRPC request to the server. The server performs the operation on the FPGA via JTAG. The server then returns the result to your script. The server and your script can run on the same computer (localhost, 127.0.0.1) or on different computers.

![Architecture of SK-RAFT. Your script and the skraft client send gRPC requests over TCP/IP to the SK-RAFT server. The server returns the results. The server connects over JTAG (USB) to the FPGA board, which has configuration memory, application memory, and a BSCAN interface to the user design.](docs/images/sk-raft-architecture.svg)

A typical `skraft` Python client does these steps:

1. Connect to the server: `SkraftFpga.connect(ip, port)`.
2. Reserve the board with its serial number: `client.attach(serial_number)`. To find the serial numbers of the connected boards, use `client.get_devices()`.
3. Upload the design files (bitstream, EBD, LL and XDC files) to the server: `dev.upload_design_to_server(design)`.
4. Program the FPGA with an uploaded design: `dev.program_fpga(design)`. The server keeps each uploaded design. This lets you upload several designs and then program the one you want to use.
5. Inject faults, for example: `dev.inject_random(TargetMemory.ESSENTIAL_CRAM)`.
6. Read the effect of the faults, for example through BSCAN: `dev.read_bscan(...)`.

Example:

```python
from skraft import Design, SkraftFpga, TargetMemory

with SkraftFpga.connect(ip="127.0.0.1", port=3210) as client:
    serial_number = client.get_devices()[0].serial_number  # the first board
    with client.attach(serial_number) as dev:
        design = Design(bit="top.bit", ebd="top.ebd")
        dev.upload_design_to_server(design)
        dev.program_fpga(design)
        report = dev.inject_random(TargetMemory.ESSENTIAL_CRAM)
        print(f"far {report.far:#010x} word {report.word_index} bit {report.bit_index}")
```

Before you inject into the application memory (flip-flops, LUTRAM, BRAM), read the setup rules in [`docs/general_guidelines.md`](docs/general_guidelines.md). For the concepts, refer to [`docs/concepts.md`](docs/concepts.md). For code snippets of the common routines, refer to [`docs/cheatsheet.md`](docs/cheatsheet.md).

## Quick start

1. Install the SK-RAFT server and activate its licence. Connect the licence dongle (if using a hardware licence instead of a software licence) and the FPGA board (via its USB JTAG cable) to the server computer. Close the Vivado Hardware Manager (hw_server). Only one instance of SK-RAFT can use a board via JTAG at a time.
2. Start the server. On Windows, open one of the SK-RAFT shortcuts: `sk-raft server`, `sk-raft jupyter (grpc server)` or `sk-raft gui (grpc server)`. On Linux, run `installation-path/sk-raft`. If the server does not see the board, refer to the troubleshooting chapter of the SK-RAFT Server User Manual.

   To run the educational notebooks in [`jupyter_lab`](jupyter_lab/README.md), start the server with the Jupyter flag, `sk-raft -mode=jupyter` (the shortcut `sk-raft jupyter (grpc server)`): the server also starts JupyterLab. To run the standard examples in [`get_started`](get_started/README.md), start the server without the flag, `sk-raft` (the shortcut `sk-raft server`).

   The server is ready when it prints:

   ```
    ================================================================
    SK-RAFT - Reliability Assessment Fault-emulation Toolkit
    Server 1.x.x (build ef71872, 2026-11-06T13:03:58Z)
    Copyright (c) 2026 SolidKosmos. All rights reserved.
    Use is subject to the SK-RAFT End User License Agreement.
    ----------------------------------------------------------------
    SK-RAFT licence: FULL (Dinkey dongle XXXXXXXXXX)
      Features: application memory injections, pblock injections
    ----------------------------------------------------------------
    Host       windows/amd64, go1.27.3, PID XXXXX
    Log file   C:\path\to\skraft.log
    Designs    C:\path\to\designs
    Listening  [::]:3210, TLS false, client key false
    ================================================================
   ```

   Keep the server running while you use it. The server serves one client at a time. Another client that connects in the meantime gets the error `the server serves only one client and another client is connected`.

   | Option | Description |
   | --- | --- |
   | `-port <number>` | The TCP port of the server. The default is `3210`. |
   | `-tls-cert <file>`, `-tls-key <file>` | The TLS certificate and private key (PEM) of the server. With them, the server accepts only TLS connections. |
   | `-tls-public-key <file>` | The public key (or certificate) of the clients that the server accepts. Refer to [`application_examples/tls_program`](application_examples/tls_program/README.md). |
   | `-mode=jupyter` | The server also starts JupyterLab, for the notebooks in [`jupyter_lab`](jupyter_lab/README.md). |
   | `-mode=gui` | The server also starts the web GUI. To show the modules of your design on the floorplan, the GUI needs a placement file of the design. Refer to [`auxiliary_components/export_placement`](auxiliary_components/export_placement/README.md). |

   The server runs in one mode at a time. To change the mode, stop the server and start it again with the other mode.

   `sk-raft -v` prints the version of the server. The server writes its log, `skraft.log`, and its cache in `%LOCALAPPDATA%\SolidKosmos\sk-raft` on Windows and in `~/.local/share/SolidKosmos/sk-raft` on Linux.
3. Open a terminal with the `skraft` Python client. The SK-RAFT setup installs the client in a virtual environment of your examples folder. On Windows, double-click `scripts\open_terminal.bat`. On Linux, run `sh scripts/open_terminal.sh`. Run the commands in the terminal that opens. If you cloned this repository from GitHub, install the client first: refer to [Setting up your virtual environment](#how-do-i-set-up-the-virtual-environment-myself).
4. Make sure that the server finds your board:

   ```bash
   python get_started/list_devices.py
   ```

   The script prints the serial number and part number of each board connected to the server. 
5. Run an example. Start with [`get_started`](get_started/README.md). It has prebuilt design files for the Basys 3 and the ZedBoard. Set `BOARD` at the top of the `main.py` of the example. The examples attach to the first board that the server lists, so connect only the target board to the server.

   To learn SK-RAFT step by step, use the notebooks in [`jupyter_lab`](jupyter_lab/README.md). Start with `00_start_here.ipynb`.

## Application examples

Each folder in [`application_examples`](application_examples) shows one use case of SK-RAFT. Its README tells how to build and run it.

| Example | Use case |
| --- | --- |
| [`readback_scrubbing`](application_examples/readback_scrubbing/README.md) | Use it to correct CRAM upsets from the test computer in radiation experiments, with no internal scrubber (e.g. SEM IP or ICAP logic) in the design. The script logs the frame, word and bit of each upset. You can change it, for example to check only the frames of one pblock. |
| [`sem_design_test`](application_examples/sem_design_test/README.md) | Use it to check a design with the SEM IP before a radiation test: inject known upsets while the SEM is idle, and check that the SEM detects, corrects and reports each one, with the word and the bit of the upset. |
| [`tls_program`](application_examples/tls_program/README.md) | Use it when the SK-RAFT server is on a network that other people also use, for example at a radiation facility. TLS encrypts the connection, and the server accepts only the clients whose public keys you gave it. |
| [`xadc_alarm`](application_examples/xadc_alarm/README.md) | Use it to set the temperature alarm of the FPGA from the test script and read its state, with no XADC in the design. For example, set an upper limit, and stop a campaign or a beam run when the alarm goes on. The XADC checks the temperature all the time, so the script only has to read the alarm state. |
| [`xadc_monitor`](application_examples/xadc_monitor/README.md) | Use it to record and monitor the die temperature and the supply voltages of the FPGA during a campaign or a beam run, with no XADC in the design and no extra wiring, either for safety or logging. The minimum and maximum values show the extremes since power-up or the last XADC reset. |

## Real campaigns

Each folder in [`real_campaigns`](real_campaigns) has a complete fault-injection campaign. Its README tells how to build and run it.

| Campaign | Use case |
| --- | --- |
| [`test_neo_hardened`](real_campaigns/test_neo_hardened/README.md) | Use it to measure what a hardening technique gives you: build the same design with and without the hardening (`HARDEN_EN`), run the same campaign on both, and compare the failures and the corrections. Use its test harness (clock control, reset and status over BSCAN) as a template for your own processor or SoC. |

## Folder structure

```
sk-raft-client/
├── api/python/                           Python client (skraft package) and offline bundle
├── application_examples/                 Example designs and scripts for specific use cases
├── auxiliary_components/                 Reusable BSCAN registers, safe clock, BRAM hold pass,
│                                         placement file for the GUI
├── docs/                                 Concepts, guidelines and cheat sheet
├── get_started/                          Example designs and scripts
├── jupyter_lab/                          Jupyter notebooks that teach SK-RAFT step by step
├── real_campaigns/                       Complete fault-injection campaigns
└── scripts/                              Setup and terminal scripts:
    ├── create_environment.bat, .sh       installs the skraft client into .venv
    ├── install_jupyter.bat, .sh          installs JupyterLab into .venv
    ├── open_terminal.bat, .sh            opens a terminal with .venv active
    └── release.py                        writes the version from a tag, commits and tags
```

## Setting up your virtual environment and SK-RAFT Python package

The `skraft` Python package is not on PyPI. The SK-RAFT setup installs it: your examples folder has a virtual environment, `.venv`, with the client from `api/python` in it.  See [`./api/python/offline_bundle`](./api/python/offline_bundle)

### How to run an example in a terminal?

On Windows, double-click `scripts\open_terminal.bat`. It opens a Command Prompt in the root folder of the examples, with `.venv` active.

On Linux, in the root folder of the examples:

```bash
sh scripts/open_terminal.sh
```

The script opens a shell with `.venv` active. Type `exit` to leave it.

### How do I set up the virtual environment myself?

Run `create_environment` in the `scripts` folder of `sk-raft-client`. It creates a .venv in the root folder and installs the client from `api/python` into it. 

- On Windows, double-click `scripts\create_environment.bat`. On Linux, in the root folder of the repository, run `sh scripts/create_environment.sh`. 
- On Ubuntu and Debian, the script needs the `python3-venv` package (`sudo apt install python3-venv`).
- The notebooks in [`jupyter_lab`](jupyter_lab/README.md) need JupyterLab in `.venv`. Install it one time with `scripts\install_jupyter.bat` (Windows) or `sh scripts/install_jupyter.sh` (Linux), in the root folder of the repository. Then start the server in Jupyter mode, `sk-raft -mode=jupyter`, which also starts JupyterLab. Refer to the [README of `jupyter_lab`](jupyter_lab/README.md).

The examples in `get_started`, `application_examples` and `real_campaigns` run in this terminal.

The `create_environment` script simply executes the following

Linux: 

```bash
cd your-project
python3 -m venv .venv
source .venv/bin/activate
pip install /path/to/api/python
```

Windows, Command Prompt:

```bat
cd your-project
python -m venv .venv
.venv\Scripts\activate.bat
pip install C:\path\to\api\python
```

Windows, PowerShell:

```powershell
cd your-project
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install C:\path\to\api\python
```

If PowerShell stops at `Activate.ps1` with the error "running scripts is disabled on this system", Windows execution policy is blocking PowerShell scripts. Run this command one time in PowerShell, then activate again. It changes the policy only for your Windows user, and it does not need administrator rights:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

If a group policy of your organisation sets the execution policy, you cannot change it. Then use Command Prompt, or use the Python of the virtual environment without activation: `.venv\Scripts\python -m pip install C:\path\to\api\python`, then `.venv\Scripts\python main.py`.

To use local changes to the client without a new installation, use `pip install -e /path/to/api/python`.

## Compatibility

The SK-RAFT server and the SK-RAFT client have the same version, in the form MAJOR.MINOR.PATCH, for example 1.0.13-beta.2. Use a client and a server of the same version. A client and a server with the same MAJOR.MINOR also work together. The PATCH numbers and the pre-release labels (for example `-beta.2`) do not matter.

- The version of the client: `pip show skraft`, or `skraft.__version__` from a script.
- The version of the server: `sk-raft -v`, or `client.version()` from a script.

When the client connects, it prints its version and the version of the server. It prints a warning when their MAJOR.MINOR differ.

Changes for each version are in [`CHANGELOG.md`](CHANGELOG.md).

## Documentation

The Python API reference is a web page at [solidkosmos.github.io](https://solidkosmos.github.io/). The same page is in this repository: [`api/python/python_api_reference.html`](api/python/python_api_reference.html).

The other documents are Markdown files in this repository:

- [`docs/concepts.md`](docs/concepts.md): the concepts of SK-RAFT.
- [`docs/general_guidelines.md`](docs/general_guidelines.md): the setup rules for injection into the application memory.
- [`docs/cheatsheet.md`](docs/cheatsheet.md): code snippets of the common routines.
- [`KNOWN_ISSUES.md`](KNOWN_ISSUES.md): the known issues of SK-RAFT.
- The README of each folder in `get_started`, `application_examples` and `real_campaigns`.

## Known issues

For the known issues of SK-RAFT, refer to [`KNOWN_ISSUES.md`](KNOWN_ISSUES.md).

## Report a problem

To report a bug in the client, the examples or the documents, open an issue in the Issues tab of this repository. Use the "Bug report" template. For more information, refer to [`CONTRIBUTING.md`](https://github.com/solidkosmos/sk-raft-client/blob/main/CONTRIBUTING.md).

SolidKosmos does not accept pull requests from persons outside SolidKosmos.

## License

[![Server license: Proprietary](https://img.shields.io/badge/server%20license-proprietary-red)](https://solidkosmos.gr/#try)[![Client license: Apache-2.0](https://img.shields.io/badge/client%20license-Apache--2.0-blue)](LICENSE.md)

- The Python client (`api/python`), the examples (`get_started/`, `application_examples/` and `real_campaigns/`), the auxiliary components (`auxiliary_components/`) and the documents (`docs/`) are open source under the Apache License 2.0. Refer to [`LICENSE.md`](LICENSE.md) and [`NOTICE.md`](NOTICE.md).
- Exception: the NEORV32 files in `real_campaigns/test_neo_hardened` are under the BSD 3-Clause License. Refer to [`NOTICE.md`](NOTICE.md).
- The SK-RAFT server is not open source. The SK-RAFT Trial Licence Agreement or the SK-RAFT End User Licence Agreement applies to the server.
- SK-RAFT and SolidKosmos are trademarks of SOLIDKOSMOS S.A. The Apache License 2.0 does not give permission to use these trademarks.
