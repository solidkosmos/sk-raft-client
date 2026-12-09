# Placement file for the SK-RAFT GUI

The SK-RAFT GUI can show the modules of your design on the FPGA floorplan, and it can inject faults into one module only. For this, the GUI needs a placement file of your design: `<top>_placement.json`.

`export_placement.tcl` makes this file in Vivado, from your implemented design.

The script only reads the design. It does not change your design or your bitstream.

## What you need

- Vivado.
- Your design after implementation (after `route_design`). A synthesized design or a placed design that is not routed does not have the necessary data.

## Name and location of the file

Use the name of your bitstream, with `_placement.json` at the end. Put the file in the same folder as the `.bit` file.

| Bitstream | Placement file |
| --- | --- |
| `my_top.bit` | `my_top_placement.json` |

The GUI uses this name to find the placement file of the bitstream.

## Method 1: in the Vivado GUI

1. Open your project in Vivado.
2. Run the implementation, if it is not done.
3. Open the implemented design: in the Flow Navigator, click **Open Implemented Design**.
4. In the Tcl Console, enter these two commands. Use your paths, with forward slashes (`/`), also on Windows.

   ```tcl
   source C:/path/to/sk-raft-client/auxiliary_components/export_placement/export_placement.tcl
   export_placement::write C:/path/to/my_project/my_project.runs/impl_1/my_top_placement.json
   ```

5. Make sure that the Tcl Console shows this line:

   ```
   SK-RAFT placement export: ... modules, ... placed cells and ... routed nets written to ...
   ```

## Method 2: from a routed checkpoint

Vivado writes the routed design to `<top>_routed.dcp`, in the implementation folder (for example `my_project.runs/impl_1/`). You can make the placement file from this file, without the Vivado GUI:

```bash
vivado -mode batch -nojournal -nolog -source export_placement.tcl -tclargs my_top_routed.dcp my_top_placement.json
```

Use the full paths of the files, or run the command in the folder of the files.

## Method 3: automatically in each build

You can make Vivado write the placement file each time it writes the bitstream. Do this one time in your project. In the Tcl Console, enter:

```tcl
set_property STEPS.WRITE_BITSTREAM.TCL.PRE C:/path/to/sk-raft-client/auxiliary_components/export_placement/export_placement_hook.tcl [get_runs impl_1]
```

After this, each "Generate Bitstream" also writes `<top>_placement.json` next to `<top>.bit`, in `my_project.runs/impl_1/`.

If the placement file cannot be written, Vivado does not write the bitstream, and the run shows an error.

The getting-started designs use this method. `get_started/hw/create_project.tcl` also copies the placement file to `design_examples/<board>/<top>/`, with the other design files.

## If you get an error

| Message | What to do |
| --- | --- |
| `no design is open` | Open the implemented design (method 1, step 3). |
| `the design has no placed cells` | You opened the synthesized design. Open the implemented design. |
| `the design has no routed nets` | The implementation is not complete. Run the implementation to the end (`route_design`). |
| `couldn't read file ".../export_placement.tcl"` | The path in the `source` command is not correct. Use forward slashes (`/`). |

## Run time

For a small design, the script takes less than a second. For a large design, it can take some minutes.

## Limits

The file has the BRAM and DSP columns of the device only for 7-series devices. For UltraScale and UltraScale+ devices, the list of columns is empty. The modules, the cells and the routing are in the file for all the devices.

## What is in the file

For the GUI, you do not need this section.

- The modules of the design, with their hierarchy.
- In each module, its placed cells (LUT, flip-flop, carry, LUTRAM, BRAM, DSP and others) and their locations on the device.
- In each module, its routed nets and the routing switches that they use.
- The BRAM and DSP columns of the device.

```json
{"format": "sk-raft-placement", "version": 1,
 "part": "xc7a35tcpg236-1", "design": "my_top",
 "columns": [{"x": 6, "kind": "BRAM", "first_row": 0, "last_row": 149}],
 "top": {"name": "", "ref": "my_top", "orig_ref": "my_top",
         "cells": [{"name": "...", "ref": "...", "site": "...", "bel": "...", "tile": "..."}],
         "nets": [{"name": "...", "type": "...", "pips": {"INT_L_X10Y20": 3}}],
         "children": []}}
```

| Field | Meaning |
| --- | --- |
| `part`, `design` | The FPGA part and the top module of the design. |
| `columns` | The BRAM and DSP columns: `x` of the tile, `kind`, and the first and the last CLB row. |
| `top`, `children` | A module. `name` is its full hierarchical name (empty for the top). `ref` is the module. `orig_ref` is the module it was made from, before Vivado gave it a `__parameterized` name. |
| `cells` | The placed cells of the module: name, cell type (`ref`), `site`, `bel` and `tile`. |
| `nets` | The routed nets of the module: name, type, and the number of routing switches (`pips`) in each interconnect tile. |
