# Known issues

Before you report a problem, read [`docs/general_guidelines.md`](docs/general_guidelines.md). Incorrect results of an injection may come from a design that does not obey the setup rules in it.

The known issues of SK-RAFT:

- SK-RAFT fails to fetch the IDCODES out of the AVNET external JTAG module (AES-ACC-USB-JTAG).
- We tested SK-RAFT on small devices only. On larger devices, the first connection to the device can take more time. We tested SK-RAFT on these boards:
  - Digilent Basys 3 (Artix-7 XC7A35T)
  - TUL PYNQ-Z2 (Zynq-7000 XC7Z020)
  - Digilent ZedBoard (Zynq-7000 XC7Z020)
  - Avnet ZUBoard 1CG (Zynq UltraScale+ MPSoC XCZU1CG)
  - Trenz TE0841 (Kintex UltraScale XCKU040)
- SK-RAFT does not support Stacked Silicon Interconnect (SSI) devices.
- SK-RAFT does not support devices that use a programmable device image (PDI) for configuration, for example AMD Versal devices. A future version of SK-RAFT will support these devices.
- We tested SK-RAFT only on boards with an FTDI USB-to-JTAG chip that uses the FTDI D2XX driver (FTD2XX).
