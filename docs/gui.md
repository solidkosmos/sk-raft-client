# The SK-RAFT GUI

The SK-RAFT GUI lets you run fault injection campaigns from your web browser, without writing Python scripts. With the GUI you can:

- program your board with a design,
- inject faults into the configuration memory (CRAM) bits and the application memory (ARAM: flip-flops, LUTRAM and BRAM),
- inject at random, exhaustively, or into chosen CRAM and ARAM bits,
- inject into the CRAM and ARAM of chosen modules of your design,
- inject into the CRAM and ARAM of chosen pblocks,
- monitor the temperature and supply voltages of the FPGA, with alarms,
- read and write the BSCAN registers of your design and talk to its UART,
- scrub the configuration memory.

The GUI is in beta. Its pages and controls can still change between versions.

The screenshots on this page show a Digilent Basys 3 with a hardened NEORV32 RISC-V design. Your pages look the same with any supported board and design.

## Start the GUI

Start the server in GUI mode:

- **Windows:** open the Start menu, type `sk-raft gui` and press Enter.
- **Linux:** select **sk-raft gui** in the applications menu.

The server starts in a terminal window and the GUI opens in your web browser at <http://127.0.0.1:8080>. Keep the terminal window open while you work. To stop both, press `Ctrl+C` in that window. You can also start it from a terminal with `sk-raft -mode=gui`, and select another port for the GUI with `-gui-port` ([Server](server.md)).

The server serves one client at a time. Close your notebooks and scripts before you use the GUI, and close the GUI before you run a script.

You can open the GUI in more than one browser tab or window. All of them show the same board, the same campaign and the same results, because the state is kept in the GUI and not in the browser. If you close the tab, a running campaign continues.

The GUI keeps its data (uploaded designs, saved settings, alarms) in `%LOCALAPPDATA%\SolidKosmos\sk-raft-gui` on Windows and `~/.local/share/sk-raft-gui` on Linux.

### The header

The header is the same on all pages. On the left are the links to the five pages: **Configuration**, **Fault injection**, **Scrubbing**, **XADC/SysMon** and **Terminals**. On the right, it shows in words:

- the alarms. A grey light when no alarm is on, yellow for a soft alarm (no notifications), red for a hard alarm (with a notification),
- the server version,
- the board that the GUI holds, if any, and "busy with" a job (a campaign, a scrub or the monitor) while one runs,
- the design on the board: a green light with "Programmed with" and the design name, or a red light with "Not programmed".

## Connect the board and program a design

![The configuration page with one design, programmed on a Basys 3](images/gui/configuration.png)

Do these steps on the **Configuration** page:

1. Connect the board to the computer through its USB JTAG cable and power it on. Close the Vivado Hardware Manager, because only one program can use the JTAG cable at a time.
2. Type a name for your design and press **add design**. A card for the design appears.
3. Upload the files of the design. Press the upload button on the right of each row and select the file. Only the bitstream is necessary. Each other file enables more targets:

   | File | What it enables |
   | --- | --- |
   | `.bit` | The bitstream. Necessary to program the board and to inject into the CRAM. |
   | `.ebd` | The essential bits. You can inject only into the bits that your design uses. |
   | `.ll` | The logic location file. You can inject into flip-flops, LUTRAM and BRAM. |
   | `.xdc` | The constraints. You can include or exclude pblocks. |
   | `.json` | The placement file. You can inject into chosen modules of your design, and see the faults per module. |

   Vivado writes the `.ebd` and `.ll` files with the bitstream when you enable them ([Requirements](requirements.md#design-files)). The placement file comes from the Vivado script `export_placement.tcl`, which reads the routed checkpoint (`.dcp`) of the design ([`auxiliary_components/export_placement`](../auxiliary_components/export_placement/README.md)).

   Under **fault injection supported**, the card shows what you can do with the files that you uploaded. A filled circle means that the target is available. An empty circle tells you which file is missing.
4. Under **program**, select your board in **device**. The GUI looks for boards when the page opens. If you connected the board later, press the refresh button on the right of **program**.
5. Press **attach**. The GUI reserves the board. Other programs cannot use it until you press **release** or close the GUI.
6. Press **program**. The GUI uploads the files to the server and programs the FPGA. When the FPGA reports that it is configured, the status next to the button changes to "Programmed with" and the name of the design.

The other pages need a design that the GUI programmed. Until then, they show "Program the device first". If you program the board with another tool, the GUI does not know which design is on it.

### Try the GUI with a prebuilt design

For the Basys 3 and the ZedBoard, the getting-started examples include prebuilt designs ([Prebuilt design files](../get_started/README.md#prebuilt-design-files)). After you extract them, each design is in `get_started/hw/design_examples/<board>/<top>/`, with all the files that the GUI takes: `<top>.bit`, `<top>.ebd`, `<top>.ll`, `board.xdc` and `<top>_placement.json`. Upload all five.

For **FF**, **BRAM** and **LUTRAM**, the GUI also needs the clock register of the design ([The clock register for application RAM](#the-clock-register-for-application-ram)):

| Design | Clock register |
| --- | --- |
| `ff_lut_top` | **register** USER1, **enable level** 1, **width** 1, **enable mask** `0x1` |
| `brams_top` | **register** USER1, **enable level** 1, **width** 1, **enable mask** `0x1` |
| `bram_readback_writeback_top` | **register** USER1, **enable level** 1, **width** 1, **enable mask** `0x1` |
| `targeted_top` | None. Use the CRAM targets only. |
| `bscan_adder_top` | None. Use the CRAM targets only. |

In the three designs with a clock register, the clock is stopped after the programming. **apply** starts it.

## Run a fault injection campaign

![The fault injection page after a random campaign of 300 faults](images/gui/fault-injection.png)

The **Fault injection** page has the settings on the left, the injected faults under them, and the floorplan of the FPGA on the right. When the page opens, it loads the floorplan of your device and your design. A window with "Loading the floorplan" stays on the page until it is done. This takes a few seconds, and longer on large devices.

### Select the target

Select the **automatic** tab, then:

1. Under **mode**, select **random** or **exhaustive**.
   - **random** injects the number of faults that you set, each at a random location of the target.
   - **exhaustive** injects every location of the target, one after the other. The number of locations shows when the campaign starts. On a large target this takes a long time.
2. Under **memory types**, select where to inject:
   - **Configuration RAM**, with **all bits** or **essential bits**. Essential bits need the `.ebd` file.
   - **Application RAM**, with **FF**, **BRAM** and **LUTRAM**. These need the `.ll` file and the clock register of the design (see below).
3. If you selected more than one memory for a random campaign, set how the faults are shared between them under **Where are the random faults injected?** Each fault goes into one memory. Type a share into a field, or drag a border on the bar. A share that you type is pinned, and the other memories share the rest, so the total is always 100 %. Press **equal** to give all memories the same share again. Inside one memory, every bit has the same chance.
4. Optional: under **pblocks**, select **target** to inject only into the pblocks that you select, or **exclude** to inject everywhere except into them. With no pblock selected in **exclude**, the target is the whole device. Pblocks need the `.xdc` file.
5. Optional: turn on **design modules** to inject only into modules of your design. Tick the modules in the tree. A ticked module includes its submodules. For application RAM, the faults go into the flip-flops, LUTRAM and BRAM of the module. For the CRAM, they go into the tiles where the module has at least its **tile share** of the cells. This needs the placement file.
6. For a random campaign, set **# of injections** under **campaign size**. Set a **seed** if you want the same faults again in a later run.
7. Optional: under **exclude fault locations**, press **show more** and type the frames or bits that the campaign must not hit, one per line. A line with only a frame address (FAR) excludes the whole frame. A line with `far, word, bit, memory` excludes one bit.

#### The clock register for application RAM

The GUI injects flip-flop, LUTRAM and BRAM faults while the design clock is stopped, so that the design does not change these memories during the injection ([Design rules](design-rules.md)). Your design must have a BSCAN USER register that enables its clock. When you select **Application RAM** for the first time, set:

- **register**: the USER register (USER1 to USER4),
- **enable level**: whether 1 or 0 lets the clock run,
- **width (bits)**: the width of the register,
- **enable mask**: the bit or bits of the register that gate the clock, for example `0x1`.

Then press **apply**. The GUI saves the clock register with the design and starts the clock. Until you set it, you cannot select **FF**, **BRAM** and **LUTRAM**.

### Set the timing

These settings apply to CRAM faults:

- **accumulate CRAM faults**: when it is off, the GUI flips each CRAM fault back after the **delay of correction**, so only one CRAM fault is in the device at a time. When it is on, the CRAM faults stay in the device until you program the design again.
- **delay between injections (ms)**: the time between one injection and the next.

The small timeline under these fields shows the order of the injection, the correction and the delay. Flip-flop, LUTRAM and BRAM faults are never flipped back.

### Start the campaign

Press **start**. The progress bar and the status line under it follow the campaign. Press **stop** to stop it after the current injection. While a campaign runs, the GUI holds the board: you cannot program it, scrub it or read its sensors until the campaign ends.

To inject a list of faults that you know, select the **manual** tab instead of **automatic**. Type or paste the faults, one per line, as `far, word, bit, memory`, where the memory is `cram`, `ff`, `bram` or `lutram`. Numbers can be decimal or hexadecimal with `0x`. You can also load the list from a `.txt` file with **load .txt**.

### Save the settings

To use the same settings again, press the save button next to **configuration** at the top of the settings, and give the settings a name. To use them again, select the name and press the load button. The GUI applies the configuration that you loaded or saved last each time the page opens. The menu next to the buttons downloads the settings as a JSON file, loads a JSON file, or deletes the selected configuration.

## Read the results

The GUI records where each fault went. It does not decide if your design failed. To see the effect of the faults on your design, read its registers in the BSCAN terminal or its output in the serial console ([Terminals](#terminals)).

### The status line

When the campaign ends, the status line under the progress bar shows the number of faults, for example `done · 300 upsets recorded · 146 active in the device`. The active faults are still in the device: flip-flop, LUTRAM and BRAM faults, and the CRAM faults of a campaign with **accumulate CRAM faults**.

### The Faults list

The **Faults** panel shows the newest 200 injections, newest first:

| Column | Meaning |
| --- | --- |
| **#** | The number of the injection in the campaign. |
| **site** | The FPGA site of the bit, for example `SLICE_X14Y13`, and its tile. |
| **module** | The module of your design at that place (with the placement file). |
| **state** | `corrected` if the fault was flipped back, `active` if it is still in the device. |
| **memory** | CRAM, essential CRAM, FF, LUTRAM or BRAM. |
| **FAR**, **word**, **bit** | The location of the bit in the configuration memory. |
| **clock region** | The clock region of the bit. |
| **net** | The net at the bit, when the server reports one (application RAM faults). |

Press **download list** to save all the faults of the campaign as a text file. Each line has the format of the manual list, so you can load the file in the **manual** tab to inject the same faults again.

### The floorplan

The floorplan shows the columns and tiles of your FPGA, with your design on top:

- The essential bits per tile, in shades of blue.
- The tiles with application RAM, in green.
- Your pblocks, and the modules of your design if you uploaded the placement file. The three largest modules have colours, and their submodules have shades of the same colour.
- A purple outline on each tile that had CRAM faults, and a dashed yellow outline on each tile with application RAM faults. When you zoom in, a number shows how many faults the tile had.

Scroll on the chart to zoom, and move the pointer over a tile to see its name, its contents and the modules that use it. The **legend** under the chart explains each colour. To hide a layer or a single entry, press **toggle legend attributes** and clear its box.

### Faults per module

With the placement file, **faults per module** under the floorplan shows a bar for each module of your design, with the faults that landed in it. The solid part of the bar counts the faults in tiles that only this module uses. The hatched part counts faults in tiles that the module shares with other modules. **hierarchy depth** sets how deep the GUI goes in the names of the modules: depth 2 groups all cells of `neorv32_top/neorv32_cpu/...` into `neorv32_top > neorv32_cpu`. Click a module to give it a colour on the floorplan, up to three at a time.

## Scrub the configuration memory

![The scrubbing page after 10 cycles with one injected MBU per cycle](images/gui/scrubbing.png)

The **Scrubbing** page runs a readback scrubber from the GUI. Before the first cycle, it reads the whole configuration memory back. These are the golden frames. In each cycle, it reads the frames again, compares them with the golden frames, and writes back each frame that is different. It uses only the readback and the frame write of SK-RAFT, like the readback scrubbing example in [`application_examples/readback_scrubbing`](../application_examples/readback_scrubbing/README.md).

1. Under **frames**, select **whole CRAM**, or **essential CRAM** for only the frames with essential bits (needs the `.ebd` file).
2. Under **readback**, select **all at once** (one readback of the whole CRAM per cycle) or **N frames at a time** (several smaller readbacks, each corrected before the next).
3. Under **cycles**, select **until stopped** or **a number of cycles**, and set a pause between the cycles if you want one.
4. To see the scrubber at work, turn on **test upsets**. Before each cycle, the GUI injects random upset events into the checked frames:
   - **SBU**: one bit.
   - **MBU**: adjacent bits in one frame. Set their number.
   - **MCU**: the same bit in consecutive frames. Set their number.

   Set **events per cycle** and, if you want the same upsets again, a **seed**.
5. Press **start**.

The scrubber does not check the BRAM content frames, because the design changes the BRAM contents while it runs. It also does not compare the LUTRAM and shift register bits of the `.ll` file, for the same reason. An upset that is already in the device when the run starts is part of the golden frames, so the scrubber does not correct it. While the scrubber runs, it holds the board.

On the right, the page shows the number of cycles, the corrected upsets, the frames written, the time of the last cycle and the mean time of a cycle. The chart shows the time of each cycle, with a red dot on each cycle that corrected upsets. The **upsets** table lists each corrected bit with its golden and its read-back word, and whether the GUI injected it. **download CSV** saves the table.

After each cycle, the GUI groups the corrected bits into events and classifies them with the model of Agiakatsikas et al. [1]:

- **SBU**: one bit.
- **MBU**: two or more bits in one frame. The ECC of a frame cannot correct an MBU, because it corrects only one bit per frame.
- **MCU**: bits in two or more neighbouring frames.

Two bits are in the same event if they are at most **max frame gap** frames and **max bit gap** bit positions apart. The default is 1 for both, which means direct neighbours only. The **events** table shows each event with its type and shape (frames x bits), whether frame ECC could correct it, and, for an injected event, whether the GUI classified it as the type that it injected.

## Monitor the FPGA sensors

![The XADC/SysMon page with two alarms](images/gui/xadc.png)

The **XADC/SysMon** page reads the temperature and the supply voltages of the FPGA from its XADC (7 series) or System Monitor (UltraScale and UltraScale+).

Set the **poll interval** and press **start**. **read once** reads the sensors one time. The **Stats** panel shows the newest value of each sensor with its maximum and minimum, and charts of the last 10 minutes. Under **sensors on the charts**, clear a box to remove a sensor from the charts. While the monitor runs, it holds the board: start it before or after a campaign, not during one.

### Alarms

An alarm turns on when the readings meet its **turn on when** constraints, and turns off when they meet its **turn off when** constraints. If an alarm has no turn-off constraints, it turns off when its turn-on constraints stop being true.

To add an alarm, type a name and press **add alarm**. Then add constraints, for example "Temperature > 70 °C". Inside a box, all constraints must be true (**and**). Between boxes, one box is enough (**or**). A **soft** alarm lights yellow in the header. A **hard** alarm lights red and shows a notification in every open tab. The alarms are checked on every reading while the monitor runs, and they stay saved when you close the GUI.

## Terminals

![The terminals page with the BSCAN terminal and the serial console](images/gui/terminals.png)

The **Terminals** page has two tools to see what your design does: the BSCAN terminal and the serial console.

### BSCAN terminal

The BSCAN terminal reads and writes the BSCAN USER registers of your design.

- Under **read or write now**, select the **register** and its width in **bits**, then press **read**, or type a value and press **write**.
- Under **watched registers**, add the registers that you want to see often, each with an optional label.
- Under **read mode**, select **read when the clock stops** to read the watched registers each time the GUI stops the design clock, for example before each application RAM fault. This shows the state of your design at each injection. Select **continuous polling** to read them at a fixed interval.
- Under **design clock**, **stop** and **start** stop and start the clock of the design with its clock register.

The **log** shows each read and write with its time. **save log** saves it as a text file.

### Serial console

The serial console shows what your design prints on its UART, and sends lines to it. On most boards, the UART is the second channel of the USB chip of the board, and JTAG is the first. So the console works during a campaign, a scrub or the monitor.

1. Under **port**, select the port. The GUI lists the USB ports. Select **all ports** to also see the other serial ports.
2. Type the baud rate of your design, for example `115200`. The default format is 8N1. Press **8N1** to change the data bits, parity and stop bits.
3. Press **connect**.

The log keeps the newest 5000 lines. Type in **filter** to show only the lines that contain a text, and select **time** to show when each line arrived. To send a line, type it and press Enter or **send**. **ending** sets what the console adds after the line (LF, CRLF, CR or nothing).

On Linux, your user needs access to the serial port. On most distributions the port belongs to the group `dialout`. Add your user to it once with `sudo usermod -aG dialout $USER`, then log out and log in again. Do not run the GUI as root.

## If something does not work

| Problem | Cause and fix |
| --- | --- |
| The header shows "SK-RAFT not connected" | The server does not run, or another client uses it. Start the server in GUI mode, and close your notebooks and scripts. |
| No board in **device** | The board is off, or the Vivado Hardware Manager holds the JTAG cable. Fix the cause and press the refresh button. |
| A page shows "Program the device first" | Program the board from the **Configuration** page. The page opens by itself when the FPGA is configured. |
| **FF**, **BRAM** and **LUTRAM** cannot be selected | Upload the `.ll` file and set the clock register of the design. |
| **start**, **program** or the monitor wait | Another job holds the board: a campaign, a scrub or the XADC/SysMon monitor. Stop it or wait until it ends. The header shows the job. |
| The serial console cannot open the port | On Linux, add your user to the group of the port (see [Serial console](#serial-console)). On all systems, close other programs that use the port. |

For other messages, see [Troubleshooting](troubleshooting.md).

## Reference

[1] D. Agiakatsikas et al., "Single Event Effects Assessment of UltraScale+ MPSoC Systems Under Atmospheric Radiation," *IEEE Transactions on Reliability*, vol. 73, no. 1, pp. 771-783, March 2024, doi: [10.1109/TR.2023.3312548](https://doi.org/10.1109/TR.2023.3312548).
