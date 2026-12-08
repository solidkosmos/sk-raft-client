# Known issues

The known issues of the current version of SK-RAFT. When an issue is fixed, [`CHANGELOG.md`](CHANGELOG.md) says so and the issue is removed from this list.

Before you report a problem, read [`docs/design-rules.md`](docs/design-rules.md). Incorrect injection results often come from a design that does not follow these rules.

| Issue | Workaround |
| --- | --- |
| SK-RAFT cannot read the IDCODEs through the Avnet external JTAG module (AES-ACC-USB-JTAG). | Use the on-board FTDI JTAG interface of the board. |
| After a client leaves without having attached a board, the server keeps the USB bus open. The next client gets `failed to fetch the available USB devices`. | Restart the server. |
| Multi-die (SSI) devices: SK-RAFT injects only into SLR0. | None. |
| Versal and other devices configured through a programmable device image (PDI) are not supported. | A future version will support them. |
| SK-RAFT is tested only with FTDI USB JTAG interfaces that use the FTDI D2XX driver. | Use an FTDI-based interface. |
| The first connection to a large device can take up to about 30 s, while the server reads and caches its frame addresses. | None needed. The next connections take less than 0.5 s. |

The devices, functions and tested boards are listed in [`docs/device-support.md`](docs/device-support.md).
