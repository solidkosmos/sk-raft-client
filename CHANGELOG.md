# Changelog

The changes of each release of the SK-RAFT client. The SK-RAFT server and the client have the same version. Refer to [Compatibility](README.md#compatibility) in the README.

## Unreleased

### Documentation

- `docs/manual` builds the PDF of the user manual, `SK-RAFT_Manual.pdf`, from the pages of `docs` and `KNOWN_ISSUES.md`. Run `python scripts/build_manual.py`, or `scripts/build_manual.bat` (Linux: `scripts/build_manual.sh`). The title page takes the release from `api/python/skraft/_version.py`. Before, the LaTeX of the manual was in the sk-raft-installer repository.
- `docs` is now the SK-RAFT user manual and the one place for the documentation. `SK-RAFT_Manual.pdf` of the installer is built from these pages, so the SK-RAFT Server User Manual has no text of its own any more. New pages: `get-started.md`, `introduction.md`, `requirements.md`, `installation.md`, `server.md`, `connection.md`, `device-support.md`, `examples.md`, `troubleshooting.md` and `support.md`, with the content of the server manual. `docs/README.md` lists the pages.
- `docs/general_guidelines.md` is now `docs/design-rules.md`. `docs/SK-RAFT-main-functions.md` is merged into `docs/introduction.md`.
- The README, the READMEs of `get_started` and `jupyter_lab`, and `KNOWN_ISSUES.md` no longer repeat the requirements, the server options, the setup of `.venv` and the troubleshooting. They link to the pages of `docs`.
- The installation pages follow the new installer: online activation is the default on Windows, the Start menu folder is `SolidKosmos\SK-RAFT <version>`, the uninstaller has two ticks (the client and the device databases), and on Linux the installer creates the group `solidkosmos` and the udev rules of the FTDI cables. The server keeps its files in `~/.local/state/sk-raft` on Linux. The Kria K26 SOM is no longer listed (not tested).
- `KNOWN_ISSUES.md` lists each issue with its workaround. The supported devices and the tested boards are in `docs/device-support.md`.
- Fixed in the server 1.0.13-beta.4, so removed from `KNOWN_ISSUES.md`: after a client left without an attached board, the next client got `failed to fetch the available USB devices`. The server now closes its USB connection and tries again before it lists the devices.
- `docs/server.md` and `docs/troubleshooting.md` show the messages of the server as it prints them (`Programmed <family> (<part>) ...`, `stopping`), and the new ones: one server for each computer (exit codes 2, 3 and 4), the licence check that timed out. The log is in the user folder on Linux too: `~/.local/share/SolidKosmos/sk-raft/logs`.

## 1.0.13-beta.2 (2026-12-04)

From this version, the SK-RAFT server and the client have the same version. The client version goes from 1.0.1 to 1.0.13-beta.2.

### Python client (`api/python`, package `skraft`)

- Exhaustive injection one location at a time: `FpgaDevice.exhaustive_start` finds the locations of the selected memories, and each `FpgaDevice.inject_next` injects the next location. `inject_next` returns an `FpgaExhaustiveInjectionReport`, with the position in the run (`done`, `total`, `finished`). By default, the server corrects the upset of the previous `inject_next` first. With `accumulate=True`, the upset stays. `FpgaDevice.exhaustive_position` gives the position.
- Excluded locations: `FpgaDevice.set_excluded_locations` sets the bits, the words and the frames (`FaultLocation`) that `inject_random`, `exhaustive_start` and the bit counts must not use. `FpgaDevice.excluded_locations` returns them. They do not apply to `inject_at`.
- `FpgaDevice.clear_configuration` clears the configuration memory of the device with JPROGRAM. The server forgets the programmed design, but keeps the uploaded designs.
- `inject_random`, `inject_exhaustive` and `exhaustive_start` with `TargetMemory.CRAM` and an application memory (for example `CRAM | FF`) inject into the CRAM too. Before, they injected only into the application memory. With `CRAM` and `ESSENTIAL_CRAM`, the report gives a CRAM upset as `CRAM`.
- These functions need a server with their RPCs (see "Protocol" below). On a server without these RPCs, the calls fail with the gRPC status `UNIMPLEMENTED`.

### Protocol

- `api/skraft_client.proto`: the RPCs of these functions, `FpgaExhaustiveStart`, `FpgaExhaustiveNext`, `FpgaExhaustiveGetPosition`, `FpgaSetExcludedLocations`, `FpgaGetExcludedLocations` and `FpgaClearConfiguration`, and their messages.
- `FpgaInjectionOptions.include_cram`: inject into the CRAM too, with the memory kinds of the request. A server without this field ignores it, and injects only into the memory kinds.

### Examples

- `jupyter_lab`: a new folder with ten Jupyter notebooks, `00_start_here` to `09_xadc_sensors`, that teach SK-RAFT step by step on the prebuilt designs of `get_started`. They replace the notebooks of examples 1 to 6 (`get_started/exampleN/NOTEBOOK.ipynb`), which are removed. The README of each example names the notebook of its subject.
- The setup and terminal scripts are in the new folder `scripts/`: `create_environment.bat` and `.sh` (before, `get_started/install_client.bat` and `.sh`) install the client into `.venv`, `install_jupyter.bat` and `.sh` install JupyterLab, for the notebooks, and `open_terminal.bat` and `.sh` (before, in `get_started`) open a terminal with `.venv` active. A server with the Jupyter mode (`sk-raft -mode=jupyter`) also starts JupyterLab: it needs `scripts/install_jupyter` at its new path.
- `get_started/speed_test`: a new test that measures the time of the main SK-RAFT functions on the design of example 4 (`brams_top`): the programming, the frame reads and writes, the full readback, the flip-flop and BRAM injections, and the CRAM and essential CRAM scrubbing.
- Removed the application example `mmcm_drp_interface`.
- Renamed the application example `sem_arbitration` to `sem_design_test`, with its Vivado projects and its top entities (`sem_design_test_7series`, `sem_design_test_us`).
- The hardened NEORV32 SoC (`test_neo_hardened`) moved from `application_examples/` to the new folder `real_campaigns/`.
- `sem_design_test` and the ZedBoard and ZUBoard scripts of `xadc_monitor` find the board by its part number and attach to it. Set the part number (`part_number` of the board in `sem_design_test`, `PART_NUMBER` in `xadc_monitor`), not a serial number.
- `sem_design_test`: experiment 3 also sets the seed of the Python random generator, so that each run injects the same bits.
- `xadc_monitor`: when the standard input is closed, the scripts stop after the first reading. Before, they did not stop.
- `get_started/hw/design_examples/unzip_designs.bat` calls the tar of Windows by its full path. Before, a GNU tar first on the PATH (Git, MSYS2, Cygwin) could not open the ZIP file.
- `readback_scrubbing`: the SBU, MBU and MCU model of upset events of Agiakatsikas et al. (IEEE Transactions on Reliability, 2024). `INJECTION_TYPE` and `UPSET_SIZE` select the injected event. After each scrub cycle, the script classifies the corrected bits as SBU, MBU or MCU events, with their shape (frames x bits), and the report gives the count of each type and shape. The functions `upset_shape`, `inject_upset`, `classify_upsets` and `classify_event` do not use the scrubber, so other scripts can use them.

### Documentation

- `api/python/python_api_reference.html`: the Python API reference as one HTML page, the same page as [solidkosmos.github.io](https://solidkosmos.github.io/). The website now has only the API reference. The concepts, guidelines, examples and cheat sheet are in this repository.
- `KNOWN_ISSUES.md`: the known issues of SK-RAFT.

## 1.0.1 (2026-11-26)

### Python client (`api/python`, package `skraft`)

- The package has the metadata for PyPI (description, README, license, links), and the minimum versions of its dependencies: grpcio 1.76.0 and protobuf 6.31.1. The generated gRPC code needs these versions.
- `SkraftFpga.connect()` prints the versions of the client and of the server. It prints a warning only when their major or minor versions (X.Y of X.Y.Z) differ. Before, it printed a warning for each server version other than the version of the client.
- When the block of `with client.attach(...) as dev:` raises an error and the release of the device also fails, for example because the server stopped, the client reports the error of the block. Before, the error of the release replaced it.
- Removed `FpgaDevice.scrub` and its types `ScrubbingType`, `FpgaScrubReport`, `FpgaScrubSummary` and `FpgaScrubWordSummary`. To scrub the CRAM, read back the frames and write the frames that changed back from your script, as [`readback_scrubbing`](application_examples/readback_scrubbing/README.md) does.

### Examples

- Example 1: the design `targeted_top` has two 16-bit shift registers with a feedback loop, each in its own pblock (`pblock_sr_0`, `pblock_sr_1`), with their even parities on LD0 and LD1. Before, it had two heartbeat counters. The prebuilt designs for the Basys 3 and the ZedBoard are new. Step 1 stops after 200 upsets, or earlier when you press Enter, and each step is a function of `main.py`.
- Example 4: the script injects only into the BRAM content (block type 1). The README tells why the configuration frames (block type 0) also affect the BRAM. The BRAM of `brams_top` is now `soft_sec_bram` (pblock `pblock_soft_sec_bram`), and the prebuilt designs are new.
- Example 6: the readback and writeback part of example 4 (`example4/readback_writeback`) is now example 6. It explains why a BRAM needs a hold register: the BRAM shares its write and read paths with the configuration layer, so an SK-RAFT access changes the BRAM output, and the built-in ECC encoder makes new parity bits for an injected bit.

### Documents

- Removed `docs/html-gen`, the generator of the HTML file of the documents. The documents website, [solidkosmos.github.io](https://solidkosmos.github.io/), has its own build.

## 1.0.0 (2026-11-09)

The first release.

### Python client (`api/python`, package `skraft`)

- Connect to the server, with or without TLS, list the boards and attach a board.
- Upload a design and program the FPGA.
- Read back the configuration frames, also with GCAPTURE, and write frames.
- Inject into the CRAM and into the application memory (flip-flops, LUTRAM, BRAM): random, exhaustive or at one location. Limit the injection to the essential bits, to a pblock or to RTL components.
- Count the bits of each memory, and list the frame addresses, the pblocks and the components of a design.
- Write and read the BSCAN user registers USER1 to USER4.
- Run external scrubbing sessions and fault-injection campaigns.
- Read and write the configuration registers.
- Read the XADC and System Monitor sensors, and set their alarms.
- Set the JTAG clock (TCK) frequency and the FTDI latency: `configure_jtag_frequency` and `configure_latency`.
- Typed exceptions, all derived from `SkraftError`.

### Protocol

- `api/skraft_client.proto`: the gRPC service of the server, for clients in other languages.

### Examples and components

- `get_started/`: examples 1 to 5, with prebuilt designs for the Basys 3 and the ZedBoard.
- `application_examples/`: MMCM DRP interface, readback scrubbing, SEM arbitration, hardened NEORV32 SoC, TLS, XADC alarm and XADC monitor.
- `auxiliary_components/`: BSCAN user registers, safe-startup clock and BRAM hold pass.

### Documents and tools

- `docs/`: concepts, general guidelines and cheat sheet.
- `docs/html-gen`: builds all the documents and the API reference into one HTML file.
- `api/python/offline_bundle`: an installation bundle for computers without internet access.
