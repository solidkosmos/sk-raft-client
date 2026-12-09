# Examples

This repository has four kinds of examples. Each folder has a README that lists its examples and explains how to build and run them.

| If you want to | Go to |
| --- | --- |
| Learn SK-RAFT step by step, with explanations | [`jupyter_lab`](../jupyter_lab/README.md): ten notebooks, from `00_start_here` to `09_xadc_sensors` |
| Run a short script for each main function | [`get_started`](../get_started/README.md): six examples and a speed test, with prebuilt designs for the Basys 3 and the ZedBoard |
| Solve a specific task, for example in a radiation test | [`application_examples`](../application_examples/README.md): readback scrubbing, SEM IP testing, TLS, XADC alarm and monitor |
| See a complete campaign on a real design | [`real_campaigns`](../real_campaigns/README.md): a hardened NEORV32 RISC-V SoC, with and without hardening |
| Prepare your own design | [`auxiliary_components`](../auxiliary_components/README.md): BSCAN registers, safe-startup clock, BRAM hold register pass, placement file for the GUI. Read [Design rules](design-rules.md) first. |

The notebooks and the getting-started examples cover the same subjects. The notebooks explain each call; the examples are scripts that you can copy into your own work. The table in [`jupyter_lab/README.md`](../jupyter_lab/README.md#notebooks-of-the-lab) shows which notebook matches which example.

## Build the designs for your own board

The getting-started examples and notebooks include prebuilt designs only for the Basys 3 and the ZedBoard. For another board, `get_started/hw/create_project.tcl` builds each design and puts the bitstream, EBD, LL and XDC files where the example expects them. You copy a template with the pins of your board and add one line for your board to the script. The steps are in [`get_started/hw/README.md`](../get_started/hw/README.md#build-a-bitstream).

The application examples and the real campaign have their own build scripts, described in their READMEs.
