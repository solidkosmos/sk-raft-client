# Device support

SK-RAFT works on SRAM-based AMD FPGAs and on the programmable logic (PL) of AMD SoCs. It reads and writes the configuration memory through JTAG. How it does so depends on the configuration architecture of the device.

| Architecture | Families | Status |
| --- | --- | --- |
| Configuration module (CM) | 7 series, UltraScale, UltraScale+ | Supported |
| Platform Loader and Manager (PLM) | Versal | Planned |

On CM-based devices, JTAG commands go directly to the configuration module, which reads and writes the configuration frames. On Versal, configuration goes through the platform management controller (PMC) and its firmware, the PLM, to the configuration frame interface. SK-RAFT does not support this path yet.

## Functions by family

| Function | 7 series | UltraScale | UltraScale+ |
| --- | --- | --- | --- |
| CRAM injection | Yes | Yes | Yes |
| Essential-bit injection (EBD) | Yes | Yes | Yes |
| Flip-flop, LUTRAM, BRAM injection | Yes | Yes | Yes |
| Component (RTL hierarchy) injection | Yes | Yes | Yes |
| Pblock injection and exclusion | Yes, except devices marked \* | Yes | Yes, except devices marked \* |
| I/O blocks and hard blocks left out of injection | Yes, except devices marked \* | Yes | Yes, except devices marked \* |
| BSCAN USER1 to USER4 | Yes | Yes | Yes |
| Readback, readback capture, frame write | Yes | Yes | Yes |
| Sensors and alarms | XADC | System Monitor | System Monitor |
| Frame address format | 7 series (with top/bottom) | UltraScale | UltraScale+ (UltraScale fields, other bit positions) |

### Limitations on all families

- **SoCs.** On Zynq-7000 and Zynq UltraScale+, SK-RAFT injects only into the PL. The processing system (PS) and its operating system keep running.
- **I/O blocks and hard blocks.** By default, SK-RAFT does not inject into the I/O blocks (IOB) or the hard blocks (for example PCIe). It finds and leaves out their frames automatically, except on the devices marked \* in the tables below. To inject into them too, start the server with `-inject-all-frames` ([Server](server.md#command-line-options)). An upset in an I/O block can change the behaviour of a pin, for example its direction or drive, so use this option only when you know what the pins of the board are connected to.
- **Multi-die (SSI) devices.** SK-RAFT injects only into SLR0, not into the other SLRs.

## 7 series

Frame addresses have the fields block type, top/bottom half, row, column and minor frame (`FpgaFar7series`). Reference: AMD UG470, *7 Series FPGAs Configuration User Guide*.

| Family | Devices |
| --- | --- |
| Spartan-7 | XC7S6\*, XC7S15\*, XC7S25\*, XC7S50, XC7S75, XC7S100 |
| Artix-7 | XC7A12T\*, XC7A15T, XC7A25T\*, XC7A35T, XC7A50T, XC7A75T, XC7A100T, XC7A200T |
| Kintex-7 | XC7K70T, XC7K160T, XC7K325T, XC7K355T, XC7K410T, XC7K420T, XC7K480T |
| Virtex-7 | XC7V585T, XC7VX330T, XC7VX415T, XC7VX485T, XC7VX550T, XC7VX690T, XC7VX980T |
| Zynq-7000 (PL) | XC7Z007\*, XC7Z010\*, XC7Z012S, XC7Z014\*, XC7Z015, XC7Z020, XC7Z030, XC7Z035, XC7Z045, XC7Z100 |

\* No pblock functions, and the I/O blocks and hard blocks are not left out of injection automatically.

Sensors: the XADC (temperature, VCCINT, VCCAUX, VCCBRAM, and on Zynq-7000 also VCCPINT, VCCPAUX and VCCO_DDR).

## UltraScale

Frame addresses have the fields block type, row, column and minor frame, without the top/bottom half (`FpgaFarUltraScale`). Reference: AMD UG570, *UltraScale Architecture Configuration User Guide*.

| Family | Devices |
| --- | --- |
| Kintex UltraScale | XCKU025, XCKU035, XCKU040, XCKU060, XCKU095 |
| Virtex UltraScale | XCVU065, XCVU080, XCVU095 |

Sensors: the System Monitor.

## UltraScale+

Frame addresses have the same fields as UltraScale (`FpgaFarUltraScale`), but at other bit positions in the FAR. `dev.decode_far()` uses the layout of the attached device, so do not decode a FAR by hand with the UltraScale bit positions. Reference: AMD UG570.

All the devices below have a configuration module (CM), as the 7 series and UltraScale devices do. None of them is configured through the PLM (that is Versal, see below).

| Family | Devices |
| --- | --- |
| Artix UltraScale+ | XCAU7P, XCAU10P, XCAU15P, XCAU20P, XCAU25P |
| Kintex UltraScale+ | XCKU3P, XCKU5P, XCKU9P, XCKU11P, XCKU13P, XCKU15P, XCKU19P |
| Virtex UltraScale+ | XCVU3P, XCVU23P, XCVU31P, XCVU33P |
| Zynq UltraScale+ MPSoC (PL) | XCZU1CG, XCZU1EG, XCZU2CG, XCZU2EG, XCZU3CG, XCZU3EG, XCZU3TCG, XCZU3TEG, XCZU4CG, XCZU4EG, XCZU4EV, XCZU5CG, XCZU5EG, XCZU5EV, XCZU6CG, XCZU6EG, XCZU7CG, XCZU7EG, XCZU7EV, XCZU9CG, XCZU9EG, XCZU11EG, XCZU15EG, XCZU17EG, XCZU19EG, XAZU1EG\* (automotive) |
| Zynq UltraScale+ RFSoC (PL) | XCZU21DR, XCZU25DR, XCZU27DR, XCZU28DR, XCZU29DR, XCZU39DR, XCZU42DR, XCZU43DR, XCZU46DR, XCZU47DR, XCZU48DR, XCZU49DR |

\* No pblock functions, and the I/O blocks and hard blocks are not left out of injection automatically.

Sensors: the System Monitor.

## Versal (planned)

SolidKosmos plans to support the AMD Versal adaptive SoCs, for example the XCVE2302. Versal devices use a programmable device image (PDI) and the PLM for configuration, which SK-RAFT does not support yet ([Known issues](../KNOWN_ISSUES.md)).

## Tested boards

SolidKosmos tested SK-RAFT on these boards. The last column shows where this repository has ready designs or scripts for the board.

| Board | Device | Family | Ready designs and scripts |
| --- | --- | --- | --- |
| Digilent Basys 3 | XC7A35T | Artix-7 | `get_started` (prebuilt), `jupyter_lab`, `sem_design_test`, `xadc_monitor` |
| Digilent ZedBoard | XC7Z020 | Zynq-7000 | `get_started` (prebuilt), `jupyter_lab`, `xadc_monitor` |
| TUL PYNQ-Z2 | XC7Z020 | Zynq-7000 | |
| Trenz Electronic TE0841 | XCKU040 | Kintex UltraScale | `sem_design_test` |
| Avnet ZUBoard 1CG | XCZU1CG | Zynq UltraScale+ MPSoC | `xadc_monitor` |

Any other board with a supported device and an FTDI JTAG interface should work. To build the example designs for it, refer to [Examples](examples.md#build-the-designs-for-your-own-board). The first attach of a large device takes longer, up to about 30 s, while the server reads and caches its frame addresses.
