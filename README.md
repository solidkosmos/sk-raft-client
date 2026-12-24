<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/sk-raft-logo-dark-bg.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/sk-raft-logo-light-bg.svg">
  <img alt="SK-RAFT by SolidKosmos" src="docs/images/sk-raft-logo-light-bg.svg">
</picture>

# SK-RAFT: An EDA tool for emulating SEUs in digital designs implemented on AMD-Xilinx programmable FPGA devices

[![Beta](https://img.shields.io/github/v/tag/solidkosmos/sk-raft-client?include_prereleases&sort=semver&label=beta&color=orange)](https://solidkosmos.gr/#try)
[![API reference](https://img.shields.io/badge/API%20reference-solidkosmos.github.io-informational)](https://solidkosmos.github.io/)

SK-RAFT emulates Single Event Upsets (SEUs) in designs implemented on AMD FPGAs. It flips bits in the configuration memory and in the flip-flops, LUTRAM and block RAM of the FPGA through JTAG while your design runs, so you can measure how the design reacts to radiation-induced faults.

This repository is the SK-RAFT Client: the `skraft` Python package, examples, notebooks, reusable HDL components and the user manual.

## Get started

1. Request a free 31-day trial: [solidkosmos.gr/#try](https://solidkosmos.gr/#try).
2. Install SK-RAFT with the installer that we send you.
3. Connect your board through its USB JTAG cable and start the SK-RAFT server in Jupyter mode:
   - **Windows:** open the Start menu, type `sk-raft jupyter` and press Enter. The shortcut is in **All apps > SolidKosmos**.
   - **Linux:** select **sk-raft jupyter** in the applications menu, or type in a terminal:
     `/opt/SolidKosmos/sk-raft/bin/v<version>/sk-raft -mode=jupyter`

   The server starts in a terminal window, and JupyterLab opens in your web browser. JupyterLab opens on the `jupyter_lab` folder: open `00_start_here.ipynb`.

The full steps are in [Get started](docs/get-started.md).

The demo below runs [example 2](get_started/example2/README.md) on a Basys 3. In each trial, SK-RAFT flips one random essential configuration bit of a simplex adder and one of a TMR adder, and the script compares the results with the expected sums.

![example2_bscan_adder_top_abstract](get_started/example2/images/example2_bscan_adder_top_abstract.svg)

![SK-RAFT runs fault injection trials on a Basys 3. In each trial, it flips one essential bit of a simplex adder and one essential bit of a TMR adder. The simplex adder gives wrong results in approximately 45% of the trials. The TMR adder gives wrong results in approximately 2.6% of the trials.](docs/images/sk-raft-demo.gif)

The vulnerability factor of each adder is VF = wrong results / injected faults: about 45% for the simplex adder and 2.6% for the TMR adder.

## Documentation

The user manual is in [`docs`](docs/README.md). The same pages are in `SK-RAFT_Manual.pdf`, which comes with the installer and is attached to each [release](https://github.com/solidkosmos/sk-raft-client/releases) on GitHub. Download the manual of 1.0.13-beta.9: [SK-RAFT_Manual.pdf](https://github.com/solidkosmos/sk-raft-client/releases/download/v1.0.13-beta.9/SK-RAFT_Manual.pdf).

| I want to | Read |
| --- | --- |
| Install SK-RAFT and inject a first fault | [Get started](docs/get-started.md) |
| Understand what SK-RAFT does | [Introduction](docs/introduction.md), [Concepts](docs/concepts.md) |
| Check my device and board | [Device support](docs/device-support.md) |
| Prepare my own design | [Design rules](docs/design-rules.md) |
| Find the code for a task | [Cheat sheet](docs/cheatsheet.md), [Python API reference](https://solidkosmos.github.io/) |
| Choose an example | [Examples](docs/examples.md) |
| Fix a problem | [Troubleshooting](docs/troubleshooting.md), [Known issues](KNOWN_ISSUES.md) |

## Folder structure

```
sk-raft-client/
├── api/                    gRPC protocol, Python client (skraft package) and offline bundle
├── application_examples/   examples for specific use cases
├── auxiliary_components/   BSCAN registers, safe-startup clock, BRAM hold register pass,
│                           placement file for the GUI
├── docs/                   the user manual
├── get_started/            getting-started examples, prebuilt designs and Vivado build script
├── jupyter_lab/            notebooks that teach SK-RAFT step by step
├── real_campaigns/         complete fault-injection campaigns
└── scripts/                create the Python environment, install JupyterLab, open a terminal
```

## Report a problem

Open an issue in the Issues tab of this repository with the "Bug report" template, or email `info@solidkosmos.gr`. What to include is in [Support](docs/support.md#report-a-problem). SolidKosmos does not accept pull requests from outside SolidKosmos ([`CONTRIBUTING.md`](CONTRIBUTING.md)).

## License

[![Server license: Proprietary](https://img.shields.io/badge/server%20license-proprietary-red)](https://solidkosmos.gr/#try)[![Client license: Apache-2.0](https://img.shields.io/badge/client%20license-Apache--2.0-blue)](LICENSE.md)

- The Python client (`api/python`), the examples (`get_started/`, `application_examples/` and `real_campaigns/`), the auxiliary components (`auxiliary_components/`) and the documents (`docs/`) are open source under the Apache License 2.0. Refer to [`LICENSE.md`](LICENSE.md) and [`NOTICE.md`](NOTICE.md).
- Exception: the NEORV32 files in `real_campaigns/test_neo_hardened` are under the BSD 3-Clause License. Refer to [`NOTICE.md`](NOTICE.md).
- The SK-RAFT server is not open source. The SK-RAFT Trial Licence Agreement or the SK-RAFT End User Licence Agreement applies to the server.
- SK-RAFT and SolidKosmos are trademarks of SOLIDKOSMOS S.A. The Apache License 2.0 does not give permission to use these trademarks.
