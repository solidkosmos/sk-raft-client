# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.

"""Example: readback scrubbing of the configuration memory, in Python.

The script corrects upsets in the configuration memory (CRAM) of the FPGA.
It uses only the readback and the frame write of SK-RAFT. Each scrub cycle
checks all the checked frames. FRAMES_PER_READBACK sets how many frames
the script reads back at a time:

  0: read back all the frames of the CRAM, and then check them.
  N: read back the next N frames, and check them. Then do the same for the
     next N frames, up to the last frame.

To check a frame, the script compares it with its golden frame. The golden
frames are the readback at the start of the script. For each frame that is
different, the script writes the golden frame back.

SCRUB_TARGET selects the frames that the scrubber checks: all the frames of
the CRAM, or only the frames with essential bits. The script never checks
the dummy (pad) frames and the BRAM content frames.

For the whole CRAM, the script does not upload design files and does not
program the FPGA. It scrubs the design that is in the FPGA. For the
essential CRAM, the script programs the FPGA with DESIGN, because the server
gets the essential bits from the essential bits (EBD) file when it programs
the FPGA.

To show the scrubber at work, the script injects one random upset event
into the checked frames before each scrub cycle. Each scrub cycle starts
when the previous one ends.

The upset events follow the model of the paper below (Section IV-B4):

  SBU (single-bit upset): one bit.
  MBU (multi-bit upset): two or more bits in one configuration frame.
  MCU (multi-cell upset): bits in two or more neighbouring frames, that is,
    frames with consecutive logical addresses.

INJECTION_TYPE selects the event that the script injects. After each scrub
cycle, the script puts the corrected bits into events and classifies each
event with the same model. The functions upset_shape, inject_upset,
classify_upsets and classify_event do not use the scrubber. You can use
them in your own scripts.

Reference:
  D. Agiakatsikas et al., "Single Event Effects Assessment of UltraScale+
  MPSoC Systems Under Atmospheric Radiation," IEEE Transactions on
  Reliability, vol. 73, no. 1, pp. 771-783, March 2024,
  doi: 10.1109/TR.2023.3312548.
"""

import time
from collections import Counter
from dataclasses import dataclass
from enum import Enum
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Set, Tuple

from skraft import (
    Design,
    FpgaFrame,
    FrameAddressError,
    ReadbackOption,
    SkraftError,
    SkraftFpga,
    TargetMemory,
)

# --------------------------------------------------------------------------- #
# Configuration. Set these values for your setup.
# --------------------------------------------------------------------------- #
SK_RAFT_SERVER_IP = "127.0.0.1"
SK_RAFT_SERVER_PORT = 50051

# The frames that the scrubber checks and corrects:
#   TargetMemory.CRAM: all the frames of the CRAM. The script scrubs the
#     design that is in the FPGA.
#   TargetMemory.ESSENTIAL_CRAM: only the frames with essential bits. The
#     script programs the FPGA with DESIGN first.
# In both cases, the script does not check the BRAM content frames.
SCRUB_TARGET = TargetMemory.CRAM

# The number of frames that the script reads back at a time, in each scrub
# cycle:
#   0: one readback of all the frames of the CRAM. Then the script checks
#     all the frames.
#   N > 0: one readback of the next N checked frames. The script checks
#     them, and then reads back the next N frames, up to the last frame.
# The value must be smaller than the number of frames of the device.
FRAMES_PER_READBACK = 0

# The design for SCRUB_TARGET = TargetMemory.ESSENTIAL_CRAM: the bitstream
# and its essential bits (EBD) file. The default is the targeted_top design
# of get_started, for BOARD. Extract design_examples.zip there first, or set
# the paths of your design.
BOARD = "basys3"
HERE = Path(__file__).resolve().parent
DESIGN_DIR = (HERE.parents[2] / "get_started" / "hw" / "design_examples"
              / BOARD / "targeted_top")
DESIGN = Design(
    bit=str(DESIGN_DIR / "targeted_top.bit"),
    ebd=str(DESIGN_DIR / "targeted_top.ebd"),
)

# The number of scrub cycles. Each cycle starts when the previous one ends.
SCRUB_CYCLES = 10

# If True, inject one random upset event into the checked frames before each
# scrub cycle. Set it to False to scrub only.
INJECT_UPSETS = True
# The seed of the random injections. The same seed gives the same upsets.
SEED = 42

# The block type of the BRAM content frames, in the frame address (FAR).
BRAM_BLOCK_TYPE = 1


class UpsetType(Enum):
    """The upset events of the model of the paper (Section IV-B4)."""

    SBU = "SBU"  # one bit
    MBU = "MBU"  # two or more bits in one frame
    MCU = "MCU"  # bits in two or more neighbouring frames


# The event that the script injects before each scrub cycle.
INJECTION_TYPE = UpsetType.MCU
# The size of the injected event. SBU: not used. MBU: the number of
# adjacent bits in one frame. MCU: the number of consecutive frames, with one
# bit in each frame, at the same bit position.
UPSET_SIZE = 2

# The classification puts two corrected bits into the same event if their
# frames are at most MAX_FRAME_GAP frames apart (in the order of the
# readback), and their bit positions in the frame (word * 32 + bit) are at
# most MAX_BIT_GAP bits apart. 1 means neighbours only.
MAX_FRAME_GAP = 1
MAX_BIT_GAP = 1

# The number of tries to find a random location where the full injected
# event fits in the checked frames.
MAX_INJECTION_TRIES = 1000


@dataclass(frozen=True)
class BitLocation:
    """One bit of the CRAM: the frame address, the word and the bit."""

    far: int
    word_index: int
    bit_index: int

    def __str__(self) -> str:
        return (f"far {self.far:#010x} word {self.word_index:3d} "
                f"bit {self.bit_index:2d}")


@dataclass
class Upset:
    """One bit of a frame that is different from the golden data."""

    far: int
    word_index: int
    bit_index: int
    golden_word: int
    erroneous_word: int

    @property
    def location(self) -> BitLocation:
        return BitLocation(self.far, self.word_index, self.bit_index)

    def __str__(self) -> str:
        return (f"far {self.far:#010x} word {self.word_index:3d} "
                f"bit {self.bit_index:2d} (golden {self.golden_word:#010x}, "
                f"read {self.erroneous_word:#010x})")


def word_values(frame: FpgaFrame) -> List[int]:
    # Keep only the values of the words. Lists of integers are fast to
    # compare.
    return [word.value for word in frame.words]


def is_dummy(frames: List[FpgaFrame], index: int) -> bool:
    # The first and the last frame of a readback are dummy frames. A frame
    # with the same address as the frame before it is a pad frame. The
    # SK-RAFT server uses the same rule.
    if index == 0 or index == len(frames) - 1:
        return True
    return index >= 2 and frames[index].far == frames[index - 1].far


class FrameOrder:
    """The order of the frames in the readback, without the dummy frames.

    Two frames are neighbours if they are next to each other in this order,
    that is, if they have consecutive logical addresses. The paper uses the
    same definition. The physical cells can be at other places, because the
    device interleaves the cells of the frames.
    """

    def __init__(self, frames: List[FpgaFrame]):
        self.fars: List[int] = []
        self.position: Dict[int, int] = {}
        self.words: Dict[int, int] = {}
        for index, frame in enumerate(frames):
            if is_dummy(frames, index) or frame.far in self.position:
                continue
            self.position[frame.far] = len(self.fars)
            self.words[frame.far] = len(frame.words)
            self.fars.append(frame.far)


@dataclass
class UpsetEvent:
    """A group of neighbouring upset bits, classified with the model."""

    upset_type: UpsetType
    bits: List[BitLocation]
    frame_span: int
    bit_span: int

    @property
    def shape(self) -> str:
        # The shape as in Table III of the paper: frames x bits.
        return f"{self.frame_span}x{self.bit_span}"

    @property
    def ecc_correctable(self) -> bool:
        # The ECC of a frame corrects only one bit of the frame. Thus an ECC
        # scrubber corrects an SBU, and an MCU with one bit in each frame,
        # but not an MBU.
        fars = [bit.far for bit in self.bits]
        return len(fars) == len(set(fars))

    def __str__(self) -> str:
        frames = len(set(bit.far for bit in self.bits))
        return (f"{self.upset_type.value}: {len(self.bits)} bit(s) in "
                f"{frames} frame(s), shape {self.shape} (frames x bits), "
                f"frame ECC {'can' if self.ecc_correctable else 'cannot'} "
                f"correct it")


def bit_position(location: BitLocation) -> int:
    # The position of the bit in its frame.
    return location.word_index * 32 + location.bit_index


def upset_shape(upset_type: UpsetType, size: int = 2) -> List[Tuple[int, int]]:
    """Get the shape of an upset event of the model.

    The shape is a list of (frame offset, bit offset) pairs from the first
    bit of the event. The frame offset counts frames in the order of the
    readback. The bit offset counts bits in the frame (word * 32 + bit).

      SBU: [(0, 0)]. The size is not used.
      MBU: size adjacent bits in one frame, [(0, 0), (0, 1), ...].
      MCU: size consecutive frames, one bit each, [(0, 0), (1, 0), ...].

    Raises:
        ValueError: If the size of an MBU or an MCU is smaller than 2.
    """
    if upset_type == UpsetType.SBU:
        return [(0, 0)]
    if size < 2:
        raise ValueError(f"an {upset_type.value} needs a size of 2 or more")
    if upset_type == UpsetType.MBU:
        return [(0, offset) for offset in range(size)]
    return [(offset, 0) for offset in range(size)]


def shape_locations(first: BitLocation, shape: Sequence[Tuple[int, int]],
                    order: FrameOrder,
                    allowed_fars: Optional[Set[int]] = None
                    ) -> Optional[List[BitLocation]]:
    """Get the bits of a shape that starts at the bit first.

    Returns None if a bit of the shape is not in the device, is not in its
    frame, or is in a frame that is not in allowed_fars.
    """
    if first.far not in order.position:
        return None
    locations = []
    for frame_offset, bit_offset in shape:
        index = order.position[first.far] + frame_offset
        if not 0 <= index < len(order.fars):
            return None
        far = order.fars[index]
        if allowed_fars is not None and far not in allowed_fars:
            return None
        position = bit_position(first) + bit_offset
        if not 0 <= position < order.words[far] * 32:
            return None
        locations.append(BitLocation(far, position // 32, position % 32))
    return locations


def inject_upset(dev, upset_type: UpsetType, size: int, order: FrameOrder,
                 target: TargetMemory = TargetMemory.CRAM,
                 allowed_fars: Optional[Set[int]] = None,
                 max_tries: int = MAX_INJECTION_TRIES) -> List[BitLocation]:
    """Inject one upset event of the model at a random location.

    The server selects the first bit of the event at random in target. The
    function flips the other bits of the shape with inject_at. If the full
    event does not fit (for example, the next frame is not in
    allowed_fars), the function flips the first bit back and tries again.

    Returns:
        The bits of the injected event.

    Raises:
        RuntimeError: If no location fits after max_tries tries.
    """
    shape = upset_shape(upset_type, size)
    for _ in range(max_tries):
        # SK-RAFT: inject one upset into a random bit of target. The
        # server does not inject into the dummy frames, and into the frames
        # that it excludes, for example the frames of the IOBs.
        injected = dev.inject_random(target)
        first = BitLocation(injected.far, injected.word_index,
                            injected.bit_index)
        locations = shape_locations(first, shape, order, allowed_fars)
        if locations is None:
            # The event does not fit here. SK-RAFT: flip the same bit again
            # to remove the upset. Then try again.
            dev.inject_at(first.far, first.word_index, first.bit_index,
                          TargetMemory.CRAM)
            continue
        for location in locations[1:]:
            # SK-RAFT: flip the next bit of the event.
            dev.inject_at(location.far, location.word_index,
                          location.bit_index, TargetMemory.CRAM)
        return locations
    raise RuntimeError(f"no location fits an {upset_type.value} of size "
                       f"{size} after {max_tries} tries")


def classify_event(bits: Sequence[BitLocation]) -> UpsetType:
    """Classify one group of neighbouring upset bits with the model.

    One bit is an SBU. Two or more bits in one frame are an MBU. Bits in two
    or more frames are an MCU. As in the paper, an MCU can have more than
    one bit in a frame.
    """
    if len(bits) == 1:
        return UpsetType.SBU
    if len(set(bit.far for bit in bits)) == 1:
        return UpsetType.MBU
    return UpsetType.MCU


def classify_upsets(bits: Sequence[BitLocation], order: FrameOrder,
                    max_frame_gap: int = MAX_FRAME_GAP,
                    max_bit_gap: int = MAX_BIT_GAP) -> List[UpsetEvent]:
    """Put upset bits into events, and classify each event with the model.

    Two bits are in the same event if their frames are at most
    max_frame_gap frames apart and their bit positions are at most
    max_bit_gap bits apart. An event also gets the neighbours of the
    neighbours.
    """
    bits = sorted(set(bits), key=lambda bit: (order.position[bit.far],
                                              bit_position(bit)))
    # Union-find of the bits.
    parent = list(range(len(bits)))

    def root(index: int) -> int:
        while parent[index] != index:
            parent[index] = parent[parent[index]]
            index = parent[index]
        return index

    for i, a in enumerate(bits):
        for j in range(i + 1, len(bits)):
            b = bits[j]
            if order.position[b.far] - order.position[a.far] > max_frame_gap:
                break  # the bits are sorted by frame
            if abs(bit_position(b) - bit_position(a)) <= max_bit_gap:
                parent[root(j)] = root(i)

    groups: Dict[int, List[BitLocation]] = {}
    for index, bit in enumerate(bits):
        groups.setdefault(root(index), []).append(bit)

    events = []
    for group in groups.values():
        frames = [order.position[bit.far] for bit in group]
        positions = [bit_position(bit) for bit in group]
        events.append(UpsetEvent(
            upset_type=classify_event(group),
            bits=group,
            frame_span=max(frames) - min(frames) + 1,
            bit_span=max(positions) - min(positions) + 1,
        ))
    return events


class ReadbackScrubber:
    """Compares the CRAM with the golden frames and corrects it."""

    def __init__(self, dev, golden: List[FpgaFrame],
                 essential_fars: Optional[Set[int]],
                 frames_per_readback: int):
        self.dev = dev
        self.golden_frames = golden
        self.golden = [word_values(frame) for frame in golden]
        self.frames_per_readback = frames_per_readback

        # The indexes of the checked frames, in the order of the readback.
        # Never write a dummy frame: its address is the address of the
        # frame before it. Do not check the BRAM content frames: the
        # contents of the BRAMs change during operation.
        self.checked: List[int] = []
        for index, frame in enumerate(golden):
            if is_dummy(golden, index):
                continue
            if essential_fars is not None and frame.far not in essential_fars:
                continue
            # SK-RAFT: decode the frame address, to get the block type.
            if self.dev.decode_far(frame.far).blocktype == BRAM_BLOCK_TYPE:
                continue
            self.checked.append(index)
        self.checked_fars = {golden[index].far for index in self.checked}

    def readbacks_per_cycle(self) -> int:
        if self.frames_per_readback == 0:
            return 1
        return -(-len(self.checked) // self.frames_per_readback)

    def groups(self) -> List[List[int]]:
        # The indexes of the frames of each readback of a scrub cycle.
        if self.frames_per_readback == 0:
            return [self.checked]
        size = self.frames_per_readback
        return [self.checked[start:start + size]
                for start in range(0, len(self.checked), size)]

    def read_frames(self, indexes: List[int]) -> List[FpgaFrame]:
        # Read back the frames of one group, in the order of the group.
        if self.frames_per_readback == 0:
            # SK-RAFT: read back all the frames of the CRAM. A plain
            # readback does not capture the flip-flops.
            frames = self.dev.readback(ReadbackOption.READBACK)
            return [frames[index] for index in indexes]

        fars = [self.golden_frames[index].far for index in indexes]
        # read back the frames from the lowest to the highest FAR
        # of the group, with one readback. The result also has the frames
        # between them that the scrubber does not check (for example the
        # frames without essential bits), but no dummy frames.
        frames = self.dev.readback_range(min(fars), max(fars))
        by_far = {frame.far: frame for frame in frames}
        missing = [far for far in fars if far not in by_far]
        if missing:
            raise FrameAddressError(
                f"the range readback has no frame {missing[0]:#010x}")
        return [by_far[far] for far in fars]

    def check(self, indexes: List[int],
              frames: List[FpgaFrame]) -> Tuple[List[Upset], float]:
        # Compare the frames with the golden frames, and correct them.
        upsets: List[Upset] = []
        correction_s = 0.0
        for index, frame in zip(indexes, frames):
            current = word_values(frame)
            golden = self.golden[index]
            if current == golden:
                continue

            # Find each bit that is different from the golden data.
            for word_index, (read, gold) in enumerate(zip(current, golden)):
                different = read ^ gold
                for bit_index in range(32):
                    if (different >> bit_index) & 1:
                        upsets.append(Upset(frame.far, word_index, bit_index,
                                            gold, read))

            # SK-RAFT: write the golden frame back, at its frame address.
            start = time.monotonic()
            self.dev.write_frame(self.golden_frames[index])
            correction_s += time.monotonic() - start

        return upsets, correction_s

    def scrub(self) -> Tuple[List[Upset], float]:
        # One scrub cycle: read back each group of frames, and check it
        # before the next readback.
        upsets: List[Upset] = []
        correction_s = 0.0
        for indexes in self.groups():
            frames = self.read_frames(indexes)
            group_upsets, group_correction_s = self.check(indexes, frames)
            upsets += group_upsets
            correction_s += group_correction_s
        return upsets, correction_s


def main() -> int:
    injected_total = 0
    injected_corrected = 0
    injected_classified = 0
    corrected_total = 0
    event_types: Counter = Counter()
    event_shapes: Counter = Counter()

    if SCRUB_TARGET not in (TargetMemory.CRAM, TargetMemory.ESSENTIAL_CRAM):
        print("SCRUB_TARGET must be TargetMemory.CRAM or "
              "TargetMemory.ESSENTIAL_CRAM.")
        return 2
    try:
        upset_shape(INJECTION_TYPE, UPSET_SIZE)
    except ValueError as e:
        print(f"UPSET_SIZE: {e}.")
        return 2
    essential = SCRUB_TARGET == TargetMemory.ESSENTIAL_CRAM

    try:
        # SK-RAFT: open the connection. Then attach to the target device.
        with SkraftFpga.connect(ip=SK_RAFT_SERVER_IP,
                                port=SK_RAFT_SERVER_PORT) as client:
            # Select the first detected device.
            serial_number = client.get_devices()[0].serial_number

            with client.attach(serial_number) as dev:
                # Setup the SEED for deterministic behaviour.
                dev.configure_seed(0)

                print(f"Device: serial number {dev.serial_number}, "
                      f"part number {dev.part_number}")

                # get the frame addresses of the device, to check
                # FRAMES_PER_READBACK.
                device_frames = len(dev.far_list())
                if not 0 <= FRAMES_PER_READBACK < device_frames:
                    print(f"FRAMES_PER_READBACK must be from 0 to "
                          f"{device_frames - 1} (the device has "
                          f"{device_frames} frames).")
                    return 2

                essential_fars = None
                if essential:
                    # upload the design and program the FPGA. The
                    # server gets the essential bits from the EBD file when
                    # it programs the FPGA.
                    dev.upload_design_to_server(DESIGN)
                    dev.program_fpga(DESIGN)
                    print(f"Programmed {DESIGN.bit}")
                    # SK-RAFT: get the frames that have essential bits. The
                    # script uses only their frame addresses.
                    essential_fars = {frame.far
                                      for frame in dev.essential_frames()}

                # SK-RAFT: read back the CRAM at the start. These frames are
                # the golden frames.
                golden = dev.readback(ReadbackOption.READBACK)
                scrubber = ReadbackScrubber(dev, golden, essential_fars,
                                            FRAMES_PER_READBACK)
                if not scrubber.checked:
                    print("The scrubber has no frames to check.")
                    return 1
                order = FrameOrder(golden)
                frames_per_readback = (FRAMES_PER_READBACK
                                       if FRAMES_PER_READBACK else "all")
                print(f"Scrub target: "
                      f"{'essential CRAM' if essential else 'whole CRAM'}, "
                      f"frames per readback: {frames_per_readback}")
                print(f"Golden frames: {len(golden)}, checked frames: "
                      f"{len(scrubber.checked)}, readbacks per cycle: "
                      f"{scrubber.readbacks_per_cycle()}")
                if INJECT_UPSETS:
                    size = ("" if INJECTION_TYPE == UpsetType.SBU
                            else f", size {UPSET_SIZE}")
                    print(f"Injection: {INJECTION_TYPE.value}{size}")

                # SK-RAFT: set the seed of the random injections, after
                # attach. Then each run injects the same upsets.
                dev.configure_seed(SEED)
                print("-" * 80)

                for cycle in range(1, SCRUB_CYCLES + 1):
                    injected: Optional[List[BitLocation]] = None
                    if INJECT_UPSETS:
                        injected = inject_upset(
                            dev, INJECTION_TYPE, UPSET_SIZE, order,
                            SCRUB_TARGET, scrubber.checked_fars)
                        injected_total += 1

                    # The time of the cycle is the time that the scrub
                    # actually takes. The injection is not part of it.
                    start = time.monotonic()
                    upsets, correction_s = scrubber.scrub()
                    cycle_s = time.monotonic() - start
                    corrected_total += len(upsets)

                    # Put the corrected bits into events, and classify
                    # the events with the SBU/MBU/MCU model.
                    by_location = {upset.location: upset for upset in upsets}
                    events = classify_upsets(list(by_location), order)
                    for event in events:
                        event_types[event.upset_type] += 1
                        event_shapes[(event.upset_type.value,
                                      event.shape)] += 1

                    print(f"Cycle {cycle:2d}: {len(upsets)} upset(s) in "
                          f"{len(events)} event(s) corrected | correction "
                          f"{correction_s:.3f} s | cycle {cycle_s:.3f} s")
                    for event in events:
                        print(f"    {event}")
                        for bit in event.bits:
                            print(f"        {by_location[bit]}")
                    if injected is not None:
                        injected_set = set(injected)
                        found = injected_set <= set(by_location)
                        injected_corrected += found
                        # The injected event is classified correctly if one
                        # event has exactly its bits and the injected type.
                        hit = [event for event in events
                               if injected_set & set(event.bits)]
                        match = (len(hit) == 1
                                 and set(hit[0].bits) == injected_set
                                 and hit[0].upset_type == INJECTION_TYPE)
                        injected_classified += match
                        types = ", ".join(event.upset_type.value
                                          for event in hit) or "none"
                        print(f"    injected {INJECTION_TYPE.value} at "
                              f"{injected[0]}: "
                              f"{'corrected' if found else 'NOT corrected'}"
                              f", classified as {types}")
    except RuntimeError as e:
        print(f"Injection failed: {e}")
        return 1
    except SkraftError as e:
        print(f"Example failed: {e}")
        return 1
    except KeyboardInterrupt:
        print("Interrupted.")
        return 130

    print("-" * 80)
    print(f"Upsets corrected: {corrected_total}")
    total_events = sum(event_types.values())
    for upset_type in UpsetType:
        count = event_types[upset_type]
        share = 100 * count / total_events if total_events else 0.0
        print(f"{upset_type.value} events: {count} ({share:.1f} %)")
    if event_shapes:
        shapes = ", ".join(f"{name} {shape}: {count}" for (name, shape), count
                           in sorted(event_shapes.items()))
        print(f"Shapes (frames x bits): {shapes}")
    if INJECT_UPSETS:
        print(f"Injected events corrected: {injected_corrected} of "
              f"{injected_total}")
        print(f"Injected events classified as {INJECTION_TYPE.value}: "
              f"{injected_classified} of {injected_total}")
    print("Example done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
