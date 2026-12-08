# Introduction

SK-RAFT (Reliability Assessment Fault-emulation Toolkit) is a fault-injection tool for SRAM-based AMD FPGAs. It emulates single-event upsets (SEUs) by flipping bits in the memory of the FPGA while your design runs. Use it to measure how a design reacts to radiation-induced faults, to compare mitigation techniques such as TMR or ECC, and to prepare and support radiation tests.

## Main functions

- **CRAM injection.** Flip any bit of the configuration memory: CLBs, DSPs, BRAM configuration, clock managers and routing.
- **ARAM injection.** Flip flip-flop, LUTRAM and BRAM content bits.
- **Targeted injection.** Limit injection to the essential bits of the design (from the Vivado EBD file), to a pblock, or to the flip-flops of one component of your RTL hierarchy. Exclude pblocks, frames, words or bits.
- **Bit counts.** Count the CRAM, essential, flip-flop, LUTRAM and BRAM bits of the design, in the whole device or in a pblock.
- **Injection modes.** Random (with a seed for repeatable runs), exhaustive in one call, exhaustive one location at a time, at a given location, and timed campaigns that run on the server.
- **BSCAN access.** Write inputs to the design and read its outputs through the JTAG USER registers USER1 to USER4, of any width.
- **Readback and frame write.** Read configuration frames, with or without the captured flip-flop values (GCAPTURE), and write frames back.
- **External scrubbing.** Correct the CRAM from the test computer through JTAG, for example during a radiation test.
- **Programming.** Program the FPGA with a bitstream, and clear its configuration.
- **Monitoring.** Read the temperature and supply sensors of the XADC (7 series) or the System Monitor (UltraScale, UltraScale+), and set their alarms.
- **Secure connection.** TLS between client and server, with optional client authentication.

The trial includes all functions. With a purchased licence, application memory injection and pblock injection are paid options ([Requirements](requirements.md#licence)). The functions available on each device family are in [Device support](device-support.md).

## How SK-RAFT works

SK-RAFT has two parts:

- **The SK-RAFT server**, a proprietary program installed on the computer that the FPGA board is connected to. It accesses the FPGA through a USB JTAG cable.
- **The SK-RAFT Client**, this open-source repository: the `skraft` Python package, examples, notebooks, reusable HDL components and this documentation.

Your script sends gRPC requests over TCP/IP to the server. The server performs each operation on the FPGA through JTAG and returns the result. Script and server can run on the same computer or on different computers.

![Architecture of SK-RAFT. Your script and the skraft client send gRPC requests over TCP/IP to the SK-RAFT server. The server returns the results. The server connects over JTAG (USB) to the FPGA board, which has configuration memory, application memory, and a BSCAN interface to the user design.](images/sk-raft-architecture.svg)

There are three ways to drive the server:

- **Python scripts** that use the `skraft` package. This is the main way to run campaigns. Every function of the package is in the [Python API reference](https://solidkosmos.github.io/), online at <https://solidkosmos.github.io/>. Other languages work through the [gRPC protocol](../api/README.md).
- **JupyterLab**, which the server starts in Jupyter mode, with the notebooks in [`jupyter_lab`](../jupyter_lab/README.md).
- **The SK-RAFT GUI**, which the server starts in GUI mode, for interactive work in a web browser.

## A typical session

```python
from skraft import Design, SkraftFpga, TargetMemory

with SkraftFpga.connect(ip="127.0.0.1", port=3210) as client:
    serial_number = client.get_devices()[0].serial_number   # the first board
    with client.attach(serial_number) as dev:               # reserve it
        design = Design(bit="top.bit", ebd="top.ebd")
        dev.upload_design_to_server(design)
        dev.program_fpga(design)
        report = dev.inject_random(TargetMemory.ESSENTIAL_CRAM)
        print(f"far {report.far:#010x} word {report.word_index} bit {report.bit_index}")
```

The steps are:

1. Connect to the server.
2. Reserve (attach) a board by its serial number. Until you release it, no other program can use its JTAG cable.
3. Upload the design files. The server keeps each uploaded design, so you can upload several and program the one you need.
4. Program the FPGA. Programming again removes all injected upsets.
5. Inject faults.
6. Observe the effect, for example through BSCAN ([Cheat sheet](cheatsheet.md#read-and-write-bscan-registers)).

## Conventions

Commands, options, file names, code and messages are in `monospace`. Replace a name in angle brackets, such as `<version>`, with your own value. In code, `dev` is the device object that `client.attach()` returns. Paths are relative to the root folder of this repository unless they are absolute.
