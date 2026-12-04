# Readback scrubbing in Python

This example corrects upsets in the configuration memory (CRAM) of the FPGA with a readback scrubber that runs on the client. The script uses only the readback and the frame write of SK-RAFT. Thus you can see each step of the scrubber, and change it.

You can select:

- The frames to scrub (`SCRUB_TARGET`): the whole CRAM, or only the essential CRAM (the frames with essential bits). In both cases, the scrubber does not check the BRAM content frames.
- The number of frames that the scrubber reads back at a time (`FRAMES_PER_READBACK`). All the frames, or N frames. Each scrub cycle checks all the configuration frames in both cases.
- The upset event that the script injects (`INJECTION_TYPE`, `UPSET_SIZE`): an SBU, an MBU or an MCU. See [The upset model](#the-upset-model-sbu-mbu-mcu).

For the whole CRAM, the script does not need design files, and it does not program the FPGA. It scrubs the design that is in the FPGA. For the essential CRAM, the script programs the FPGA with a design that has an essential bits (EBD) file.

To show the scrubber at work, the script injects one random upset event into the checked frames before each scrub cycle. Each scrub cycle starts when the previous one ends. After each scrub cycle, the script classifies the corrected bits as SBU, MBU or MCU events.

The output has this form (the values are only an example):

```
Device: serial number 210183BFD452A, part number XC7A35T
Scrub target: whole CRAM, frames per readback: all
Golden frames: 5568, checked frames: 4512, readbacks per cycle: 1
Injection: MBU, size 2
--------------------------------------------------------------------------------
Cycle  1: 2 upset(s) in 1 event(s) corrected | correction 0.012 s | cycle 2.100 s
    MBU: 2 bit(s) in 1 frame(s), shape 1x2 (frames x bits), frame ECC cannot correct it
        far 0x00401f00 word  12 bit  7 (golden 0x00000000, read 0x00000180)
        far 0x00401f00 word  12 bit  8 (golden 0x00000000, read 0x00000180)
    injected MBU at far 0x00401f00 word  12 bit  7: corrected, classified as MBU
...
--------------------------------------------------------------------------------
Upsets corrected: 20
SBU events: 0 (0.0 %)
MBU events: 10 (100.0 %)
MCU events: 0 (0.0 %)
Shapes (frames x bits): MBU 1x2: 10
Injected events corrected: 10 of 10
Injected events classified as MBU: 10 of 10
```

## How the scrubber works

1. For the essential CRAM, the script programs the FPGA with the design, and gets the frames with essential bits.
2. The script reads back all the frames of the CRAM. These frames are the golden frames.
3. The script selects the checked frames. The frames of the scrub target, without the frames in the table below.
4. In each scrub cycle, the script reads back all the checked frames, all at once or N frames at a time, and compares each frame with its golden frame.
5. For each frame that is different, the script writes the golden frame back, at its frame address (FAR).

The script does not check these frames:

| Frames | Why |
| --- | --- |
| Dummy (pad) frames | The first and the last frame of a readback, and each frame with the same FAR as the frame before it. A dummy frame does not hold configuration data. |
| BRAM content frames (block type 1) | The contents of the BRAMs change during operation. |
| Frames without essential bits | Only for the essential CRAM. |

### The frames of each readback

Each scrub cycle checks all the checked frames. `FRAMES_PER_READBACK` sets the number of checked frames that the scrubber reads back at a time:

| `FRAMES_PER_READBACK` | Each scrub cycle |
| --- | --- |
| `0` | Reads back all the frames of the CRAM with `dev.readback`, and then compares all the checked frames. |
| `1` | Reads back the next checked frame with `dev.readback_range`, and compares it. Then it does the same for the next frame, up to the last checked frame. |
| N (2, 3, ...) | Reads back the next N checked frames with `dev.readback_range`, and compares them. Then it does the same for the next N frames, up to the last checked frame. The last readback can have fewer frames. |

N must be smaller than the number of frames of the device. The output shows the number of readbacks of each cycle (`readbacks per cycle`). The scrubber corrects the frames of a readback before the next readback.

`dev.readback_range` reads back all the frames from the lowest to the highest FAR of the N frames. For the essential CRAM, the result can also have frames without essential bits, between the checked frames. The script does not compare them.

The scrubber has these limits:

- The golden frames come from the readback at the start of the script. If an upset is in the CRAM before this readback, the scrubber does not correct it.
- For the essential CRAM, the script compares all the bits of each frame with essential bits, not only the essential bits.
- At the start, the script decodes the FAR of each frame that it can check (one `dev.decode_far` call for each frame), to find the BRAM content frames. On a large device, this takes some time.

## The upset model (SBU, MBU, MCU)

The script uses the model of upset events of [the paper](#reference) (Section IV-B4, Table III). The paper follows JEDEC:

| Event | Definition | Frame ECC scrubbing |
| --- | --- | --- |
| SBU (single-bit upset) | One bit. | Corrects it. |
| MBU (multi-bit upset) | Two or more bits in one configuration frame. | Cannot correct it. The ECC of a frame corrects only one bit. |
| MCU (multi-cell upset) | Bits in two or more neighbouring frames. Neighbouring frames have consecutive logical addresses. | Corrects it if each frame has only one bit. |

The readback scrubber of this example writes the full golden frame back. Thus it corrects all three events.

The shape of an event is the number of frames by the number of bits (frames x bits), as in Table III of the paper. The frames are counted in the order of the readback, and the bits by their position in the frame (word x 32 + bit). Under neutrons, the paper saw 93.80 % SBUs and 5.92 % MCUs on the XCZU9EG (Table III), with MCUs from 2 to 8 frames and up to 3 bits. It saw no MBUs, because the device interleaves the cells of a frame. For the same reason, neighbouring logical bits are not always neighbouring physical cells.

### Injection

`INJECTION_TYPE` and `UPSET_SIZE` set the event that the script injects before each scrub cycle:

| `INJECTION_TYPE` | Shape | `UPSET_SIZE` |
| --- | --- | --- |
| `UpsetType.SBU` | One random bit. | Not used. |
| `UpsetType.MBU` | `UPSET_SIZE` adjacent bits in one frame, from a random bit. | 2 or more bits. |
| `UpsetType.MCU` | The same bit in `UPSET_SIZE` consecutive frames, from a random bit. | 2 or more frames. |

The server selects the first bit with `dev.inject_random`. The script flips the other bits with `dev.inject_at`. If the full event does not fit in the checked frames, the script flips the first bit back and selects a new one.

### Classification

After each scrub cycle, the script puts the corrected bits into events. Two bits are in the same event if their frames are at most `MAX_FRAME_GAP` frames apart and their bit positions are at most `MAX_BIT_GAP` bits apart. Then the script classifies each event:

- One bit: SBU.
- Two or more bits in one frame: MBU.
- Bits in two or more frames: MCU. As in the paper, an MCU can have more than one bit in a frame. The output then shows that the frame ECC cannot correct it.

Two independent upsets in neighbouring bits in the same scrub cycle look like one MBU or MCU. The paper uses a statistical method to separate them. This example injects one event in each cycle, so this does not occur with the injections only.

### Functions that you can use again

These functions do not use the scrubber. Copy them into your own scripts.

| Function | Use |
| --- | --- |
| `upset_shape(upset_type, size)` | Get the shape of an event of the model, as (frame offset, bit offset) pairs. |
| `FrameOrder(frames)` | Get the order of the frames of a readback, without the dummy frames. The model uses it to find neighbouring frames. |
| `shape_locations(first, shape, order, allowed_fars)` | Get the bits of a shape from a first bit, or None if the shape does not fit. |
| `inject_upset(dev, upset_type, size, order, target, allowed_fars)` | Inject one event of the model at a random location. Returns its bits. |
| `classify_upsets(bits, order, max_frame_gap, max_bit_gap)` | Put upset bits into events, and classify each event. Returns `UpsetEvent` objects with the type, the bits, the shape and if the frame ECC can correct the event. |
| `classify_event(bits)` | Classify one group of neighbouring bits as SBU, MBU or MCU. |

## The calls of the example

| Call | Use in the example |
| --- | --- |
| `dev.far_list()` | Get the frame addresses of the device, to check `FRAMES_PER_READBACK`. |
| `dev.upload_design_to_server(design)`, `dev.program_fpga(design)` | Upload the design and program the FPGA. The server gets the essential bits from the EBD file when it programs the FPGA. |
| `dev.essential_frames()` | Only for the essential CRAM. Get the frames with essential bits. The script uses only their frame addresses. |
| `dev.readback(ReadbackOption.READBACK)` | Read back all the frames of the CRAM, for the golden frames, and in each scrub cycle with `FRAMES_PER_READBACK = 0`. |
| `dev.readback_range(start_far, end_far)` | Read back the next N checked frames, with `FRAMES_PER_READBACK` = N > 0. |
| `dev.write_frame(frame)` | Write a golden frame back, at its frame address. |
| `dev.decode_far(far)` | Get the block type of a frame, to find the BRAM content frames. |
| `dev.configure_seed(seed)` | Set the seed of the random injections. The same seed gives the same upsets in each run. |
| `dev.inject_random(SCRUB_TARGET)` | Inject one upset into a random bit of the CRAM, or of the essential CRAM. This is the first bit of the injected event. The server does not inject into the dummy frames, and into the frames that it excludes, for example the frames of the IOBs. |
| `dev.inject_at(far, word, bit, TargetMemory.CRAM)` | Flip the other bits of an MBU or an MCU. Also flip the first bit back if the event does not fit. |

## Requirements

- SK-RAFT server, with the FPGA board connected through JTAG.
- Python 3.9 or a later version, with the `skraft` package installed (`api/python`).
- Only for the essential CRAM. The bitstream (`.bit`) and the essential bits file (`.ebd`) of a design for your board. The default is the `targeted_top` design in `get_started/hw/design_examples/<board>/`. Extract `design_examples.zip` there first.

## Run the example

1. At the top of `src/main.py`, set `SK_RAFT_SERVER_IP`, `SCRUB_TARGET` and `FRAMES_PER_READBACK`. For the essential CRAM, also set `BOARD` (or `DESIGN`). The script attaches to the first board that the server lists. Connect only the target board to the server.
2. Run the script:

```bash
cd src
python main.py
```

| Constant | Default | Description |
| --- | --- | --- |
| `SK_RAFT_SERVER_IP` / `SK_RAFT_SERVER_PORT` | `"127.0.0.1"` / `50051` | The address of the SK-RAFT server. |
| `SCRUB_TARGET` | `TargetMemory.CRAM` | The frames to scrub: `TargetMemory.CRAM` (the whole CRAM) or `TargetMemory.ESSENTIAL_CRAM` (only the frames with essential bits). |
| `FRAMES_PER_READBACK` | `0` | The number of frames that the scrubber reads back at a time: `0` for all the frames, or N for N frames. N must be smaller than the number of frames of the device. |
| `BOARD` | `"basys3"` | Only for the essential CRAM: the board of the default design (`basys3` or `zedboard`). |
| `DESIGN` | `targeted_top` of `BOARD` | Only for the essential CRAM: the `.bit` and `.ebd` files of the design. |
| `SCRUB_CYCLES` | `10` | The number of scrub cycles. Each cycle starts when the previous one ends. |
| `INJECT_UPSETS` | `True` | If `True`, the script injects one upset event into the checked frames before each scrub cycle. |
| `SEED` | `42` | The seed of the random injections. |
| `INJECTION_TYPE` | `UpsetType.SBU` | The injected event: `UpsetType.SBU`, `UpsetType.MBU` or `UpsetType.MCU`. |
| `UPSET_SIZE` | `2` | MBU: the number of adjacent bits in one frame. MCU: the number of consecutive frames. Not used for an SBU. |
| `MAX_FRAME_GAP` / `MAX_BIT_GAP` | `1` / `1` | The classification puts two bits into the same event if they are at most this number of frames and bits apart. |

The notebook `08_readback_scrubbing` in [`jupyter_lab`](../../jupyter_lab/README.md) teaches the same subject step by step.

## Result

In each cycle, the script shows the events of the corrected bits, with their type and shape, and the bits of each event. It also shows if it corrected the injected event, and the type that the classification gave to it. The script also shows:

| Value | Meaning |
| --- | --- |
| correction | The time of the frame writes of the cycle. |
| cycle | The time that the full scrub cycle took. The readbacks, the comparison and the frame writes. The injection before the cycle is not part of it. |

At the end, the script shows the number of corrected upsets, the number and percentage of SBU, MBU and MCU events, the number of events of each shape, and how many injected events it corrected and classified as `INJECTION_TYPE`. An injected event is classified correctly if one event has exactly its bits and the injected type.

## Reference

D. Agiakatsikas et al., "Single Event Effects Assessment of UltraScale+ MPSoC Systems Under Atmospheric Radiation," *IEEE Transactions on Reliability*, vol. 73, no. 1, pp. 771-783, March 2024, doi: [10.1109/TR.2023.3312548](https://doi.org/10.1109/TR.2023.3312548).
