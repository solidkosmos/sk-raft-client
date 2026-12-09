# SK-RAFT documentation

This folder is the SK-RAFT user manual. The same pages are in `SK-RAFT_Manual.pdf`, which comes with the installer (Start menu: **SK-RAFT Manual**) and is attached to each [release](https://github.com/solidkosmos/sk-raft-client/releases) on GitHub. Download the manual of 1.0.13-beta.9: [SK-RAFT_Manual.pdf](https://github.com/solidkosmos/sk-raft-client/releases/download/v1.0.13-beta.9/SK-RAFT_Manual.pdf). After you change a page, build the PDF again with `scripts/build_manual.py` ([`manual`](manual/README.md)).

New to SK-RAFT? Start with [Get started](get-started.md).

| Page | Content |
| --- | --- |
| [Get started](get-started.md) | From the installer to your first injected fault |
| [Introduction](introduction.md) | What SK-RAFT does and how it works |
| [Concepts](concepts.md) | CRAM and ARAM, essential bits, targeting, bit locations |
| [Requirements](requirements.md) | Computer, board, JTAG cable, licence, design files, Python |
| [Installation](installation.md) | Install, activate, update, uninstall, unattended installation |
| [Server](server.md) | Start the server, modes, options, output, log, performance |
| [GUI](gui.md) | Run campaigns, scrubbing, sensors and terminals from your web browser |
| [Placement file](../auxiliary_components/export_placement/README.md) | Make the placement file of your design for the GUI |
| [Connection](connection.md) | JTAG, network, TLS |
| [Device support](device-support.md) | Supported devices, functions per family, tested boards |
| [Design rules](design-rules.md) | What your design needs for correct injection results |
| [Cheat sheet](cheatsheet.md) | Code for the common tasks |
| [Examples](examples.md) | Guide to the examples, notebooks, campaigns and components |
| [Troubleshooting](troubleshooting.md) | Messages, causes and fixes |
| [Support](support.md) | Report a problem, versions and compatibility |

Also in this repository:

- [Python API reference](https://solidkosmos.github.io/), online. The same reference, generated from the code, is in [`api/python/python_api_reference.md`](../api/python/python_api_reference.md).
- [gRPC protocol](../api/README.md), for clients in other languages.
- [Known issues](../KNOWN_ISSUES.md) and [changelog](../CHANGELOG.md).
