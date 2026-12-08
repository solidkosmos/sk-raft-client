# Requirements

## Server computer

| Item | Requirement |
| --- | --- |
| Operating system | Windows 10 or 11, 64-bit (x86-64). Linux, 64-bit, on x86-64 or ARM (aarch64), with glibc 2.38 or later and OpenSSL 3, for example Ubuntu 24.04. On Linux, `.venv` of the client also needs zlib (`libz.so.1`) and the C++ runtime (`libstdc++.so.6`, `libgcc_s.so.1`). Ubuntu 24.04 has them. |
| Computer | A physical computer. SK-RAFT does not run in virtual machines or containers. |
| Memory | About 60 MB while the server waits for a client, plus about 130 MB during the JTAG scan of the boards. With a programmed FPGA, the server keeps a model of the whole configuration memory: 172.5 MB for an XC7A35T, 213.9 MB for an XCZU1CG, 242.9 MB for an XC7Z020 and 1,191.2 MB for an XCKU040. A full readback in the Python client needs 50 to 100 MB more. |
| Disk | 1.5 GB for the device databases, shared by all installed versions. For each version: about 200 MB (Linux: 280 MB) for the server, its Python, and the GUI, and 360 MB (Linux: 450 MB) for the client's `.venv`. Also space for uploaded designs, logs, and cache ([Server](server.md#files-of-the-server)). |
| USB | One free USB port per FPGA board, plus one for the licence dongle if you use one. |
| Network | Only for clients on other computers: open the server TCP port (default 3210) in the firewall. |

## FPGA board

A board with a supported AMD device. [Device support](device-support.md) lists the devices, the functions for each family, and the boards SolidKosmos tested.

## JTAG cable

SK-RAFT accesses the FPGA through a USB JTAG interface with an FTDI chip, using the FTDI D2XX driver. Most development boards have one on board, for example the Basys 3 and the ZedBoard. Interfaces without an FTDI chip are not supported.

The installer sets up the access to the cable:

- **Windows.** The server comes with the FTDI D2XX library (`ftd2xx.dll`). To check that Windows sees the board, connect it and open the **Device Manager**: the board appears as **USB Serial Converter** under **Universal Serial Bus controllers**.
- **Linux.** The installer writes the udev rules `/etc/udev/rules.d/60-sk-raft-ftdi.rules` and creates the group `solidkosmos`, whose members can open the FTDI cables. It adds the user who ran the installer; log out and log in again after the installation. To add another user, type `sudo usermod -aG solidkosmos <user>`.

Only one program can use a JTAG cable at a time. Close the Vivado Hardware Manager and `hw_server` before you attach a board. The JTAG clock and the other link settings are in [Connection](connection.md#jtag).

## Licence

The server runs only with a valid SK-RAFT licence.

| Licence | Description |
| --- | --- |
| Full | A purchased SK-RAFT USB dongle (Dinkey Pro). Plug it into the server computer before you start the server. Application memory injection and pblock injection are paid options. |
| Trial | A free SK-RAFT USB trial dongle, or an online trial key for one computer. The trial lasts 31 days from activation and gives the full product: all functions and all devices. The online trial key requires an internet connection each time the server starts. |

**Paid options.** With a purchased licence, two functions are options that you buy in addition: **application memory injection** (flip-flops, LUTRAM, BRAM) and **pblock injection**. The trial includes them. The header that the server prints at start-up lists the options of your licence, in its line `Features` ([Server](server.md#header)).

To activate a licence, refer to [Installation](installation.md#activate-sk-raft).

## Design files

Your script uploads the design files to the server. Generate them with AMD Vivado, all from the same implementation run.

| File | Needed for | How to generate it |
| --- | --- | --- |
| Bitstream (`.bit`) | Always | `write_bitstream` |
| Essential bits (`.ebd`) | Injection into essential bits | `set_property BITSTREAM.SEU.ESSENTIALBITS YES [current_design]` before `write_bitstream` |
| Logic location (`.ll`) | Injection into flip-flops, LUTRAM and BRAM, and into components | `write_bitstream -logic_location_file` |
| Constraints (`.xdc`) | Pblock injection and exclusion | The constraints file of the design, with its `create_pblock` commands |
| Mask and readback (`.msd`, `.rbd`) | Masked readback compare | `write_bitstream -mask_file -readback_file` |

The `create_project.tcl` scripts of the examples set all of this ([Examples](examples.md#build-the-designs-for-your-own-board)).

SK-RAFT is tested with design files from AMD Vivado 2025.2. Design files from other Vivado versions also work.

## Python client

- Python 3.9 or later, with the `skraft` package of this repository (`api/python`) and its dependencies `grpcio` (1.76.0 or later) and `protobuf` (6.31.1 or later). The installer sets all of this up in `.venv` of your copy of the client, with its own Python 3.13 ([Installation](installation.md#the-python-environment)).
- Or any gRPC client generated from [`api/skraft_client.proto`](../api/README.md).
- Use the client of the same version as the server ([Support](support.md#versions-and-compatibility)).
