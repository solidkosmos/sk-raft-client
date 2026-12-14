# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.

"""Multi-board speed test: the same SK-RAFT calls on three boards.

The script runs the calls of main.py on each board, with the same design
(brams_top, built for each board by hw/build_brams_top.tcl), and compares
the boards. brams_top has CRAM, flip-flops and one BRAM: the test measures
all the injection targets except LUTRAM (a LUTRAM injection is a CRAM
access with no special routine):

  Basys 3      XC7A35T   (7 series, Artix-7)
  PYNQ-Z2      XC7Z020   (Zynq-7000, PL only)
  ZUBoard 1CG  XCZU1CG   (Zynq UltraScale+, PL only)
  TE0841       XCKU040   (Kintex UltraScale)

For each board it measures:

  connect, get_devices   SkraftFpga.connect and the JTAG scan.
  attach                 client.attach(serial) (FpgaConnect and
                         FpgaSelectDevice), ATTACH_REPEATS times, each
                         followed by release (FpgaClose). The first attach
                         (attach_first) and the second one, the first of
                         the repeats (attach_second), are also reported
                         apart.
  upload, program        upload_design_to_server and program_fpga.
  the calls of main.py   rpc_version, read_register, read_1, read_100,
                         write_1, write_100_seq, inject_at,
                         inject_random_ess, inject_random_ff, inject_at_ff,
                         each through the skraft API (_api) and the gRPC
                         stub (_raw).
  inject_random_bram     FpgaRandomBitFlip into the BRAM content bits.
  inject_at_bram         FpgaBitFlip at one BRAM content bit.
  inject_random_pblock   FpgaRandomBitFlip into the essential bits of one
                         pblock (PBLOCK).
  inject_random_exclude  FpgaRandomBitFlip into the essential bits outside
                         the EXCLUDED_PBLOCKS: FpgaExcludePblocks, the
                         injection and FpgaIncludePblocks at each call.
                         Both pblock tests need board.xdc, and check each
                         injected bit against the area of the pblocks.
  readback_full          dev.readback: all the CRAM frames of the device.

And the memory of each experiment:

  server_peak_mb, server_delta_mb
      The memory that only the SK-RAFT server process uses (USS: its
      private pages in RAM, without the pages of the DLLs that it shares
      with other processes), sampled every SAMPLE_S during the
      experiment: its peak, and the peak minus the
      value before the experiment.
  client_peak_mb, client_delta_mb
      The same for this Python process.
  server_idle_mb
      The USS of the server before the script connects. Restart the
      server before each run, so that this is the memory of a server that
      waits for its first client. The report gives the memory of the
      steps as the increase over this value.
  py_alloc_kb
      The peak of the Python allocations of one call (tracemalloc), in a
      separate call that is not timed (tracemalloc slows the calls down).

The server must run on this computer, so that the script can read its
memory. It finds the process by the port it listens on, or by its name.

The results go to results_boards.json and results_boards.md (the
comparison tables).

Usage, from src/:
  python multi_board.py                     all the boards found
  python multi_board.py --boards basys3,zuboard
  python multi_board.py --quick             fewer repeats
  python multi_board.py --addr 127.0.0.1:50052
  python multi_board.py --fresh             forget the earlier boards
"""

import argparse
import json
import platform
import statistics
import threading
import time
import tracemalloc
from datetime import datetime, timezone
from pathlib import Path

import psutil
from google.protobuf import empty_pb2
from skraft import (Design, ReadbackOption, SkraftError, SkraftFpga,
                    TargetMemory)
from skraft import skraft_client_pb2 as pb

# --------------------------------------------------------------------------- #
# Configuration. Set these values for your setup.
# --------------------------------------------------------------------------- #
SK_RAFT_SERVER_IP = "127.0.0.1"
SK_RAFT_SERVER_PORT = 3210

HERE = Path(__file__).resolve().parent
DESIGNS = HERE.parent / "hw" / "designs"
# The design of the test (hw/build_brams_top.tcl).
DESIGN = "brams_top"

# The boards. The script finds the serial number of each board from the
# part number that get_devices returns. Set "serial" to choose a board when
# several boards have the same part.
BOARDS = [
    {"name": "basys3", "label": "Basys 3", "part": "XC7A35T", "serial": None},
    {"name": "pynqz2", "label": "PYNQ-Z2", "part": "XC7Z020", "serial": None},
    {"name": "zuboard", "label": "ZUBoard 1CG", "part": "XCZU1CG",
     "serial": None},
    {"name": "te0841", "label": "TE0841", "part": "XCKU040", "serial": None},
]

REPEATS = 50          # each single call
BATCH_REPEATS = 10    # each 100-frame batch
FULL_REPEATS = 3      # each full readback
ATTACH_REPEATS = 10   # attach and release
WARMUP = 3            # calls before each test that are not measured
BATCH_FRAMES = 100
FIRST_FRAME_INDEX = 100
INJECT_WORD = 50
INJECT_BIT = 0
REGISTER_ADDR = 0x0C  # IDCODE
# The pblocks of the design (board.xdc): the pblock test injects into
# PBLOCK, the exclusion test outside EXCLUDED_PBLOCKS. brams_top has one
# pblock, on the RAMB36 site of its BRAM.
PBLOCK = "pblock_soft_sec_bram"
EXCLUDED_PBLOCKS = ["pblock_soft_sec_bram"]
# --design: the designs, with their pblocks and results files. targeted_top
# (hw/build_targeted_top.tcl, no BRAM) is the design of the speed test of
# the manual (SK-RAFT 1.0.3).
DESIGN_SETUPS = {
    "brams_top": {"pblock": "pblock_soft_sec_bram",
                  "excluded": ["pblock_soft_sec_bram"],
                  "results": "results_boards"},
    "targeted_top": {"pblock": "pblock_fast_heartbeat",
                     "excluded": ["pblock_fast_heartbeat",
                                  "pblock_slow_heartbeat"],
                     "results": "results_boards_targeted_top"},
}
SAMPLE_S = 0.005      # the memory sampling period
FRESH_SERVER_S = 120  # a server started less than this before the run
                      # counts as freshly started

RESULTS_JSON = HERE / "results_boards.json"
RESULTS_MD = HERE / "results_boards.md"

MB = 1024 * 1024


# --------------------------------------------------------------------------- #
# Memory
# --------------------------------------------------------------------------- #
def find_server_process() -> "psutil.Process | None":
    """The SK-RAFT server: the process that listens on the server port."""
    try:
        for c in psutil.net_connections(kind="tcp"):
            if (c.status == psutil.CONN_LISTEN and c.laddr
                    and c.laddr.port == SK_RAFT_SERVER_PORT and c.pid):
                return psutil.Process(c.pid)
    except (psutil.AccessDenied, OSError):
        pass
    for p in psutil.process_iter(["name"]):
        if "skraft" in (p.info["name"] or "").lower():
            return p
    return None


def server_idle(server: "psutil.Process | None") -> tuple:
    """The USS of the server in MB before any call, and its uptime in s."""
    if server is None:
        return None, None
    try:
        return (server.memory_full_info().uss / MB,
                time.time() - server.create_time())
    except psutil.Error:
        return None, None


class MemorySampler:
    """Samples the USS of the server and of this process in a thread."""

    def __init__(self, server: "psutil.Process | None"):
        self.server = server
        self.client = psutil.Process()

    def _uss(self, proc) -> int:
        try:
            return proc.memory_full_info().uss
        except (psutil.Error, AttributeError):
            return 0

    def __enter__(self):
        self.base_s = self._uss(self.server) if self.server else 0
        self.base_c = self._uss(self.client)
        self.peak_s, self.peak_c = self.base_s, self.base_c
        self._stop = threading.Event()
        self._thread = threading.Thread(target=self._run, daemon=True)
        self._thread.start()
        return self

    def _run(self):
        while not self._stop.wait(SAMPLE_S):
            if self.server:
                self.peak_s = max(self.peak_s, self._uss(self.server))
            self.peak_c = max(self.peak_c, self._uss(self.client))

    def __exit__(self, *exc):
        self._stop.set()
        self._thread.join()
        if self.server:
            self.peak_s = max(self.peak_s, self._uss(self.server))
        self.peak_c = max(self.peak_c, self._uss(self.client))

    def result(self) -> dict:
        return {
            "server_peak_mb": self.peak_s / MB,
            "server_delta_mb": (self.peak_s - self.base_s) / MB,
            "client_peak_mb": self.peak_c / MB,
            "client_delta_mb": (self.peak_c - self.base_c) / MB,
        }


def python_alloc_kb(call) -> float:
    """The peak of the Python allocations of one call, in kB."""
    tracemalloc.start()
    tracemalloc.reset_peak()
    try:
        call()
        _, peak = tracemalloc.get_traced_memory()
    finally:
        tracemalloc.stop()
    return peak / 1024


# --------------------------------------------------------------------------- #
# Timing
# --------------------------------------------------------------------------- #
def stats(times: list, frames: int = 1) -> dict:
    times = sorted(times)
    return {
        "n": len(times),
        "frames": frames,
        "min_ms": times[0],
        "median_ms": statistics.median(times),
        "mean_ms": statistics.fmean(times),
        "p95_ms": times[min(len(times) - 1, int(0.95 * len(times)))],
        "max_ms": times[-1],
    }


class Runner:
    """Runs the experiments of one board and keeps their results."""

    def __init__(self, server):
        self.server = server
        self.results = {}

    def measure(self, name, call, repeats, frames=1, warmup=WARMUP,
                alloc=True):
        """Time call() repeats times, with the memory of the experiment."""
        for _ in range(warmup):
            call()
        times = []
        with MemorySampler(self.server) as mem:
            for _ in range(repeats):
                start = time.perf_counter_ns()
                call()
                times.append((time.perf_counter_ns() - start) / 1e6)
        r = stats(times, frames)
        r.update(mem.result())
        r["py_alloc_kb"] = python_alloc_kb(call) if alloc else None
        self.results[name] = r
        print(f"  {name:<24} median {r['median_ms']:9.3f} ms   "
              f"server peak {r['server_peak_mb']:7.1f} MB "
              f"(+{r['server_delta_mb']:.1f})   "
              f"client +{r['client_delta_mb']:.1f} MB")
        return r

    def once(self, name, call):
        """Time and measure one call (connect, upload, program)."""
        with MemorySampler(self.server) as mem:
            start = time.perf_counter_ns()
            value = call()
            ms = (time.perf_counter_ns() - start) / 1e6
        r = stats([ms])
        r.update(mem.result())
        r["py_alloc_kb"] = None
        self.results[name] = r
        print(f"  {name:<24} {ms:9.3f} ms   "
              f"server peak {r['server_peak_mb']:7.1f} MB "
              f"(+{r['server_delta_mb']:.1f})")
        return value


# --------------------------------------------------------------------------- #
# One board
# --------------------------------------------------------------------------- #
def design_for(board: dict) -> Design:
    folder = DESIGNS / board["name"] / DESIGN
    files = {ext: folder / f"{DESIGN}.{ext}" for ext in ("bit", "ebd", "ll")}
    missing = [str(p) for p in files.values() if not p.exists()]
    if missing:
        raise FileNotFoundError(
            f"build the design first (hw/build_{DESIGN}.tcl): "
            + ", ".join(missing))
    # The constraints, with the pblocks: the pblock tests need them.
    xdc = folder / "board.xdc"
    return Design(bit=str(files["bit"]), ebd=str(files["ebd"]),
                  ll=str(files["ll"]),
                  xdc=str(xdc) if xdc.exists() else None)


def pblock_area(dev, name: str) -> "dict[int, list[tuple]] | None":
    """The frames of a pblock, each with the (first word, last word, first
    bit, last bit) areas that the pblock occupies. None if the design has
    no pblock of that name."""
    pblock = next((p for p in dev.pblocks() if p.name == name), None)
    if pblock is None:
        return None
    area = {}
    for clause in pblock.clauses:
        for f in dev.pblock_by_clause(clause):
            area.setdefault(f.far, []).extend(
                (a.word_range.start, a.word_range.end,
                 a.bit_range.start, a.bit_range.end)
                for a in f.occupied_area)
    return area


def in_area(area: dict, far: int, word: int, bit: int) -> bool:
    """True if the bit is inside the area. A frame without occupied areas
    counts as a whole. The bit range of an area is the position of the bit
    in the frame (word x 32 + bit), not the bit in the word: words 78 to 91
    with bits 2496 to 2927 end at bit 15 of word 91."""
    if far not in area:
        return False
    pos = word * 32 + bit
    return not area[far] or any(w0 <= word <= w1 and b0 <= pos <= b1
                                for w0, w1, b0, b1 in area[far])


def run_pblock_tests(run, dev, stub, design, info) -> None:
    """Random upsets into the essential bits, limited by the pblocks of the
    design: into PBLOCK, and outside the EXCLUDED pblocks (the exclusion
    is set and removed on the server at each call). Each injected bit is
    checked against the area of the pblocks. The upsets are not
    corrected: the FPGA is programmed again after each test."""
    areas = {name: pblock_area(dev, name) for name in EXCLUDED_PBLOCKS}
    if PBLOCK not in areas:
        areas[PBLOCK] = pblock_area(dev, PBLOCK)
    missing = [name for name, area in areas.items() if area is None]
    if missing:
        info["pblock_error"] = "no pblock " + ", ".join(missing)
        print(f"  pblock tests skipped: {info['pblock_error']}")
        return

    inside = []

    def api_inside():
        r = dev.inject_random(TargetMemory.ESSENTIAL_CRAM, pblock=PBLOCK)
        inside.append((r.far, r.word_index, r.bit_index))

    req_inside = pb.FpgaInjectionOptions(essentials=True, include_pblock=True,
                                         pblock_name=PBLOCK)

    def raw_inside():
        t = stub.FpgaRandomBitFlip(req_inside).target
        inside.append((t.frame_address, t.word_index, t.bit_index))

    run.measure("inject_random_pblock_api", api_inside, REPEATS)
    run.measure("inject_random_pblock_raw", raw_inside, REPEATS)
    dev.program_fpga(design)

    outside = []

    def api_outside():
        r = dev.inject_random(TargetMemory.ESSENTIAL_CRAM,
                              exclude_pblock=EXCLUDED_PBLOCKS)
        outside.append((r.far, r.word_index, r.bit_index))

    req_random_ess = pb.FpgaInjectionOptions(essentials=True)
    req_exclude = pb.FpgaPblockListExcludeRequest(
        pblock_names=EXCLUDED_PBLOCKS)
    req_include = pb.FpgaPblockListIncludeRequest(
        pblock_names=EXCLUDED_PBLOCKS)

    def raw_outside():
        stub.FpgaExcludePblocks(req_exclude)
        try:
            t = stub.FpgaRandomBitFlip(req_random_ess).target
        finally:
            stub.FpgaIncludePblocks(req_include)
        outside.append((t.frame_address, t.word_index, t.bit_index))

    run.measure("inject_random_exclude_api", api_outside, REPEATS)
    run.measure("inject_random_exclude_raw", raw_outside, REPEATS)
    dev.program_fpga(design)

    # The check: every bit of the pblock test inside PBLOCK, no bit of the
    # exclusion test inside an excluded pblock.
    wrong_in = sum(not in_area(areas[PBLOCK], *t) for t in inside)
    wrong_out = sum(any(in_area(areas[n], *t) for n in EXCLUDED_PBLOCKS)
                    for t in outside)
    info["pblock_check"] = {
        "pblock": PBLOCK, "excluded": EXCLUDED_PBLOCKS,
        "pblock_frames": len(areas[PBLOCK]),
        "inside_injections": len(inside), "outside_pblock": wrong_in,
        "exclude_injections": len(outside), "inside_excluded": wrong_out,
    }
    print(f"  pblock check: {wrong_in} of {len(inside)} pblock injections "
          f"outside {PBLOCK}, {wrong_out} of {len(outside)} exclusion "
          "injections inside an excluded pblock")


def run_bram_tests(run, dev, stub, design, flips) -> None:
    """Random upsets into the BRAM content bits, then one BRAM bit an even
    number of times. The FPGA is programmed again after each test."""
    req_random_bram = pb.FpgaInjectionOptions(include_brams=True)
    run.measure("inject_random_bram_api",
                lambda: dev.inject_random(TargetMemory.BRAM), REPEATS)
    run.measure("inject_random_bram_raw",
                lambda: stub.FpgaRandomBitFlip(req_random_bram), REPEATS)
    dev.program_fpga(design)

    bram = stub.FpgaRandomBitFlip(req_random_bram).target
    req_flip_bram = pb.FpgaInjectionTarget(
        frame_address=bram.frame_address, word_index=bram.word_index,
        bit_index=bram.bit_index, kind=pb.FPGA_TARGET_KIND_BRAM)
    run.measure("inject_at_bram_api",
                lambda: dev.inject_at(bram.frame_address,
                                      bram.word_index, bram.bit_index,
                                      TargetMemory.BRAM), flips)
    run.measure("inject_at_bram_raw",
                lambda: stub.FpgaBitFlip(req_flip_bram), flips)
    dev.program_fpga(design)


def run_board(client: SkraftFpga, board: dict, server, info: dict) -> dict:
    """Measure one board. If a step fails, the results measured before it
    are kept, and info["error"] tells which step failed and why."""
    run = Runner(server)
    try:
        _run_board(client, board, server, info, run)
    except (SkraftError, FileNotFoundError) as e:
        info["error"] = str(e)
        print(f"  {board['label']} stopped: {e}")
    return run.results


def _run_board(client, board, server, info, run) -> None:
    design = design_for(board)
    serial = board["serial"]
    print(f"\n=== {board['label']} ({board['part']}, {serial})")

    # Attach: the first one, then ATTACH_REPEATS attach + release pairs.
    dev = run.once("attach_first", lambda: client.attach(serial))
    run.once("release", dev.release)
    # A failed attach (for example a wrong IDCODE read on the JTAG chain)
    # is counted, and the repeats go on.
    # The first repeat is the second attach of the board (attach_second).
    attach_times, release_times, failures = [], [], []
    second_ms = None
    with MemorySampler(server) as mem:
        for i in range(ATTACH_REPEATS):
            start = time.perf_counter_ns()
            try:
                dev = client.attach(serial)
            except SkraftError as e:
                failures.append(str(e))
                print(f"  attach failed: {e}")
                continue
            attach_times.append((time.perf_counter_ns() - start) / 1e6)
            if i == 0:
                second_ms = attach_times[0]
            start = time.perf_counter_ns()
            dev.release()
            release_times.append((time.perf_counter_ns() - start) / 1e6)
    info["attach_failures"] = len(failures)
    info["attach_errors"] = failures
    if second_ms is not None:
        run.results["attach_second"] = {**stats([second_ms]),
                                        "py_alloc_kb": None}
        print(f"  {'attach_second':<24} {second_ms:9.3f} ms")
    if attach_times:
        run.results["attach"] = {**stats(attach_times), **mem.result(),
                                 "py_alloc_kb": None,
                                 "times_ms": attach_times}
        run.results["release_repeat"] = {**stats(release_times),
                                         **mem.result(), "py_alloc_kb": None}
        print(f"  {'attach':<24} median "
              f"{run.results['attach']['median_ms']:9.3f} ms   "
              f"({len(attach_times)} attach + release, "
              f"{len(failures)} failed)")

    # The attach for the tests: up to 3 tries.
    for attempt in range(3):
        try:
            dev = client.attach(serial)
            break
        except SkraftError as e:
            info["attach_failures"] = info.get("attach_failures", 0) + 1
            info.setdefault("attach_errors", []).append(str(e))
            print(f"  attach failed ({attempt + 1}/3): {e}")
            if attempt == 2:
                raise
    try:
        stub = client._stub
        run.once("upload", lambda: dev.upload_design_to_server(design))
        run.once("program", lambda: dev.program_fpga(design))
        dev.configure_seed(0)

        server_after_program = (server.memory_full_info().uss / MB
                                if server else None)
        fars = dev.far_list()
        counts = dev.all_bit_counts()
        first = min(FIRST_FRAME_INDEX, len(fars) - BATCH_FRAMES)
        far0, far_last = fars[first], fars[first + BATCH_FRAMES - 1]
        golden_1 = dev.readback_range(far0, far0)
        golden = dev.readback_range(far0, far_last)
        words_per_frame = len(golden_1[0].words)
        build = DESIGNS / board["name"] / DESIGN / "build_info.json"
        info.update({
            "serial": serial,
            "frames": len(fars),
            "words_per_frame": words_per_frame,
            "cram_bits": counts.get("cram_bits"),
            "essential_bits": counts.get("essential_cram_bits"),
            "ff_bits": counts.get("flip_flop_bits"),
            "bram_bits": counts.get("bram_bits"),
            "bit_bytes": Path(design.bit).stat().st_size,
            "server_uss_after_program_mb": server_after_program,
            "build": json.loads(build.read_text()) if build.exists() else {},
        })
        print(f"  {len(fars)} frames of {words_per_frame} words, "
              f"{counts.get('cram_bits')} CRAM bits, "
              f"{counts.get('essential_cram_bits')} essential, "
              f"{counts.get('flip_flop_bits')} FF bits, "
              f"{counts.get('bram_bits')} BRAM bits")

        req_version = empty_pb2.Empty()
        req_register = pb.FpgaReadRegisterRequest(addr=REGISTER_ADDR)
        req_read_1 = pb.FpgaReadbackTarget(start_frame_address=far0,
                                           end_frame_address=far0)
        req_read_n = pb.FpgaReadbackTarget(start_frame_address=far0,
                                           end_frame_address=far_last)
        req_writes = [
            pb.FpgaWriteFrameRequest(frame=pb.FpgaFrame(
                frame_address=f.far, words=[w.value for w in f.words]))
            for f in golden
        ]
        req_flip = pb.FpgaInjectionTarget(
            frame_address=far0, word_index=INJECT_WORD, bit_index=INJECT_BIT,
            kind=pb.FPGA_TARGET_KIND_CRAM)

        run.measure("rpc_version", lambda: stub.Version(req_version), REPEATS)
        run.measure("read_register_api",
                    lambda: dev.read_register(REGISTER_ADDR), REPEATS)
        run.measure("read_register_raw",
                    lambda: stub.FpgaReadRegister(req_register), REPEATS)
        run.measure("read_1_api", lambda: dev.readback_range(far0, far0),
                    REPEATS)
        run.measure("read_1_raw", lambda: stub.FpgaReadBackRange(req_read_1),
                    REPEATS)
        run.measure("read_100_api",
                    lambda: dev.readback_range(far0, far_last),
                    BATCH_REPEATS, len(golden))
        run.measure("read_100_raw",
                    lambda: stub.FpgaReadBackRange(req_read_n),
                    BATCH_REPEATS, len(golden))
        run.measure("write_1_api", lambda: dev.write_frame(golden_1[0]),
                    REPEATS)
        run.measure("write_1_raw", lambda: stub.FpgaWriteFrame(req_writes[0]),
                    REPEATS)

        def write_seq_api():
            for frame in golden:
                dev.write_frame(frame)

        def write_seq_raw():
            for request in req_writes:
                stub.FpgaWriteFrame(request)

        run.measure("write_100_seq_api", write_seq_api, BATCH_REPEATS,
                    len(golden))
        run.measure("write_100_seq_raw", write_seq_raw, BATCH_REPEATS,
                    len(golden))

        # An even number of flips (WARMUP + timed + the tracemalloc call),
        # so the bit ends as it started.
        flips = REPEATS + (WARMUP + REPEATS + 1) % 2
        run.measure("inject_at_api",
                    lambda: dev.inject_at(far0, INJECT_WORD, INJECT_BIT,
                                          TargetMemory.CRAM), flips)
        run.measure("inject_at_raw", lambda: stub.FpgaBitFlip(req_flip),
                    flips)

        # The full readback: all the frames of the device.
        run.measure("readback_full",
                    lambda: dev.readback(ReadbackOption.READBACK),
                    FULL_REPEATS, len(fars), warmup=1)

        after = dev.readback_range(far0, far_last)
        changed = sum(a.far != g.far or [w.value for w in a.words]
                      != [w.value for w in g.words]
                      for a, g in zip(after, golden))
        info["frame_check_changed"] = changed
        print(f"  frame check: {changed} of {len(golden)} test frames "
              "changed")

        # Random upsets, not corrected: program again after each test.
        req_random_ess = pb.FpgaInjectionOptions(essentials=True)
        req_random_ff = pb.FpgaInjectionOptions(include_flip_flops=True)
        run.measure("inject_random_ess_api",
                    lambda: dev.inject_random(TargetMemory.ESSENTIAL_CRAM),
                    REPEATS)
        run.measure("inject_random_ess_raw",
                    lambda: stub.FpgaRandomBitFlip(req_random_ess), REPEATS)
        dev.program_fpga(design)
        run.measure("inject_random_ff_api",
                    lambda: dev.inject_random(TargetMemory.FF), REPEATS)
        run.measure("inject_random_ff_raw",
                    lambda: stub.FpgaRandomBitFlip(req_random_ff), REPEATS)
        dev.program_fpga(design)

        ff = stub.FpgaRandomBitFlip(req_random_ff).target
        req_flip_ff = pb.FpgaInjectionTarget(
            frame_address=ff.frame_address, word_index=ff.word_index,
            bit_index=ff.bit_index, kind=pb.FPGA_TARGET_KIND_FLIP_FLOP)
        run.measure("inject_at_ff_api",
                    lambda: dev.inject_at(ff.frame_address, ff.word_index,
                                          ff.bit_index, TargetMemory.FF),
                    flips)
        run.measure("inject_at_ff_raw",
                    lambda: stub.FpgaBitFlip(req_flip_ff), flips)
        dev.program_fpga(design)

        # BRAM content: random upsets (not corrected), then the same BRAM
        # bit an even number of times. The design clock is stopped
        # (USER1 = 0 after programming). Skipped if the design has no BRAM.
        if counts.get("bram_bits"):
            run_bram_tests(run, dev, stub, design, flips)
        else:
            print("  BRAM tests skipped: the design has no BRAM")

        if design.xdc:
            run_pblock_tests(run, dev, stub, design, info)
        else:
            info["pblock_error"] = "no board.xdc in the design folder"
            print("  pblock tests skipped: no board.xdc")
    finally:
        try:
            dev.release()
        except SkraftError:
            pass


# --------------------------------------------------------------------------- #
# Report
# --------------------------------------------------------------------------- #
TIMING_ROWS = [
    ("connect", "connect (SkraftFpga.connect)"),
    ("get_devices", "get_devices (JTAG scan)"),
    ("attach_first", "attach, 1st"),
    ("attach_second", "attach, 2nd"),
    ("attach", "attach, median of the repeats"),
    ("release_repeat", "release (FpgaClose)"),
    ("upload", "upload design (bit+ebd+ll+xdc)"),
    ("program", "program"),
    ("rpc_version", "rpc_version"),
    ("read_register_raw", "read_register"),
    ("read_1_raw", "read_1"),
    ("read_100_raw", "read_100"),
    ("write_1_raw", "write_1"),
    ("write_100_seq_raw", "write_100_seq"),
    ("inject_at_raw", "inject_at"),
    ("inject_random_ess_raw", "inject_random_ess"),
    ("inject_random_ff_raw", "inject_random_ff"),
    ("inject_at_ff_raw", "inject_at_ff"),
    ("inject_random_bram_raw", "inject_random_bram"),
    ("inject_at_bram_raw", "inject_at_bram"),
    ("inject_random_pblock_raw", "inject_random_pblock (essential, in "
     "the pblock)"),
    ("inject_random_exclude_raw", "inject_random_exclude (essential, "
     "outside the excluded pblocks)"),
    ("readback_full", "readback_full (all frames)"),
]

API_ROWS = ["read_register", "read_1", "read_100", "write_1",
            "write_100_seq", "inject_at", "inject_random_ess",
            "inject_random_ff", "inject_at_ff", "inject_random_bram",
            "inject_at_bram", "inject_random_pblock",
            "inject_random_exclude"]

IDLE_ROWS = ["get_devices", "attach_first", "upload", "program",
             "read_100_api", "inject_random_ff_raw", "inject_random_bram_raw",
             "readback_full"]
MEMORY_ROWS = ["attach_first", "attach", "upload", "program",
               "read_100_api", "read_100_raw", "write_100_seq_api",
               "inject_random_ess_raw", "inject_random_ff_raw",
               "inject_at_ff_raw", "inject_random_bram_raw",
               "inject_at_bram_raw", "inject_random_pblock_raw",
               "inject_random_exclude_raw", "readback_full"]


def fmt_ms(v):
    if v is None:
        return "-"
    return f"{v:,.0f}" if v >= 1000 else (f"{v:.1f}" if v >= 100
                                          else f"{v:.3f}")


def fmt(v, digits=1):
    return "-" if v is None else f"{v:,.{digits}f}"


def with_unit(v, unit, digits=1):
    return "-" if v is None else f"{fmt(v, digits)} {unit}"


def fmt_int(v):
    return "-" if v is None else f"{v:,}"


def write_report(report: dict) -> str:
    boards = [b for b in report["boards"] if b["name"] in report["results"]]
    head = "| | " + " | ".join(f"{b['label']}" for b in boards) + " |"
    sep = "| --- |" + " --- |" * len(boards)
    res, info = report["results"], report["info"]
    lines = [
        "# Multi-board speed test",
        "",
        f"Python client {report['python']} on {report['host']}. "
        "Median of each test. The design of each board is in the Design "
        f"row (hw/build_{DESIGN}.tcl builds {DESIGN}).",
        "",
        "## Boards and designs",
        "",
        head, sep,
    ]

    def row(label, f):
        lines.append(f"| {label} | " + " | ".join(f(b) for b in boards)
                     + " |")

    def over_idle(b, mb):
        idle = info[b["name"]].get("server_idle_mb")
        if mb is None or idle is None:
            return "-"
        return f"+{mb - idle:,.1f} MB"

    row("Measured", lambda b: info[b["name"]].get("date", "-"))
    row("Server", lambda b: info[b["name"]].get("server_version", "-"))
    row("Part", lambda b: b["part"])
    row("Serial", lambda b: f"`{info[b['name']].get('serial', '-')}`")
    row("Design", lambda b: info[b["name"]].get("build", {})
        .get("design", "targeted_top"))
    row("Design clock", lambda b: info[b["name"]].get("build", {})
        .get("clock", "-"))
    row("LUTs / FFs / BRAM tiles of the design",
        lambda b: "{} / {} / {}".format(
            info[b["name"]].get("build", {}).get("luts", "-"),
            info[b["name"]].get("build", {}).get("flip_flops", "-"),
            info[b["name"]].get("build", {}).get("brams", 0)))
    row("Bitstream", lambda b: fmt(
        (info[b["name"]].get("bit_bytes") or 0) / MB or None, 2) + " MB")
    row("CRAM frames x words", lambda b: "{} x {}".format(
        fmt_int(info[b["name"]].get("frames")),
        info[b["name"]].get("words_per_frame", "-")))
    row("CRAM bits", lambda b: fmt_int(info[b["name"]].get("cram_bits")))
    row("Essential bits", lambda b: fmt_int(
        info[b["name"]].get("essential_bits")))
    row("FF bits", lambda b: fmt_int(info[b["name"]].get("ff_bits")))
    row("BRAM bits", lambda b: fmt_int(info[b["name"]].get("bram_bits")))
    row("Server USS idle (before connect)", lambda b: with_unit(
        info[b["name"]].get("server_idle_mb"), "MB"))
    row("Server started before the run", lambda b: with_unit(
        info[b["name"]].get("server_uptime_s"), "s", 0))
    row("Server USS after program, over idle", lambda b: over_idle(
        b, info[b["name"]].get("server_uss_after_program_mb")))
    row("Error", lambda b: ": ".join(
        info[b["name"]]["error"].replace("|", "/").split(": ")[-2:])
        if info[b["name"]].get("error") else "-")
    row("Failed attaches", lambda b: str(
        info[b["name"]].get("attach_failures", "-")))
    row("Frame check (changed frames)", lambda b: str(
        info[b["name"]].get("frame_check_changed")))

    def pblock_check(b):
        c = info[b["name"]].get("pblock_check")
        if not c:
            return info[b["name"]].get("pblock_error", "-")
        return (f"{c['outside_pblock']} of {c['inside_injections']} outside "
                f"the pblock, {c['inside_excluded']} of "
                f"{c['exclude_injections']} inside the excluded pblocks")

    row("Pblock check (wrong injections)", pblock_check)

    def pblocks(b):
        c = info[b["name"]].get("pblock_check")
        if not c:
            return "-"
        return f"{c['pblock']}; excluded: {', '.join(c['excluded'])}"

    row("Pblock; excluded pblocks", pblocks)

    lines += ["", "CRAM bits and essential bits are the counts of the server "
              "(all_bit_counts). Servers after 1.0.3 do not count the frames "
              "that the device database cannot map to a site (for example "
              "the IOB columns). These frames stay in the FAR list. Thus "
              "the counts of different server versions are not the same: "
              "on the ZUBoard 1CG, 1.0.3 counted 7,997 frames (23,799,072 "
              "CRAM bits, 67,609 essential), 1.0.12 counts 7,782 frames."]
    lines += ["", "## Time (ms, median)", "", head, sep]
    for key, label in TIMING_ROWS:
        if any(key in res[b["name"]] for b in boards):
            row(label, lambda b, k=key: fmt_ms(
                res[b["name"]].get(k, {}).get("median_ms")))
    row("readback_full, per frame", lambda b: fmt(
        res[b["name"]]["readback_full"]["median_ms"]
        / res[b["name"]]["readback_full"]["frames"], 3)
        if "readback_full" in res[b["name"]] else "-")
    lines.append("")
    lines.append("A dash: the test did not run on that board (see Error).")

    lines += ["", "## Python API overhead (ms, _api median - _raw median)",
              "", head, sep]
    for t in API_ROWS:
        if not any(f"{t}_api" in res[b["name"]] for b in boards):
            continue
        row(t, lambda b, t=t: fmt(
            res[b["name"]][f"{t}_api"]["median_ms"]
            - res[b["name"]][f"{t}_raw"]["median_ms"], 3)
            if f"{t}_api" in res[b["name"]] else "-")

    lines += ["", "## Memory of the server over idle", "",
              "The peak USS of the server during each step minus its USS "
              "before the script connected (Server USS idle).", "",
              head, sep]
    for t in IDLE_ROWS:
        if not any(t in res[b["name"]] for b in boards):
            continue
        row(t, lambda b, t=t: over_idle(
            b, res[b["name"]].get(t, {}).get("server_peak_mb")))

    lines += ["", "## Memory of each experiment", "",
              "Server: the peak USS of the SK-RAFT server during the "
              "experiment (the memory that only the server process uses, "
              "without the shared DLL pages), and in brackets the peak "
              "minus the value before it. Client: the same for the "
              "Python process. Python allocations: the peak of one call "
              "(tracemalloc).", "",
              head, sep]
    for t in MEMORY_ROWS:
        if not any(t in res[b["name"]] for b in boards):
            continue
        row(f"{t}: server MB", lambda b, t=t: "{} (+{})".format(
            fmt(res[b["name"]][t]["server_peak_mb"]),
            fmt(res[b["name"]][t]["server_delta_mb"]))
            if t in res[b["name"]] else "-")
        row(f"{t}: client MB", lambda b, t=t: "{} (+{})".format(
            fmt(res[b["name"]][t]["client_peak_mb"]),
            fmt(res[b["name"]][t]["client_delta_mb"]))
            if t in res[b["name"]] else "-")
        if any(res[b["name"]].get(t, {}).get("py_alloc_kb") is not None
               for b in boards):
            row(f"{t}: Python allocations kB", lambda b, t=t: fmt(
                res[b["name"]].get(t, {}).get("py_alloc_kb")))

    text = "\n".join(lines) + "\n"
    RESULTS_MD.write_text(text, encoding="utf-8")
    return text


# --------------------------------------------------------------------------- #
def main() -> None:
    global REPEATS, BATCH_REPEATS, FULL_REPEATS, ATTACH_REPEATS
    global SK_RAFT_SERVER_IP, SK_RAFT_SERVER_PORT
    global DESIGN, PBLOCK, EXCLUDED_PBLOCKS, RESULTS_JSON, RESULTS_MD
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--boards", help="comma list: "
                        + ",".join(b["name"] for b in BOARDS))
    parser.add_argument("--quick", action="store_true",
                        help="10 repeats, 3 batches, 1 full readback")
    parser.add_argument("--attach-repeats", type=int,
                        default=ATTACH_REPEATS,
                        help="attach + release pairs (default %(default)s)")
    parser.add_argument("--fresh", action="store_true",
                        help="start a new results file (by default the "
                        "boards of this run replace their own results "
                        "and the other boards are kept)")
    parser.add_argument("--design", choices=sorted(DESIGN_SETUPS),
                        default=DESIGN,
                        help="the design (default %(default)s). "
                        "targeted_top is the design of the speed test of "
                        "the manual; its results go to "
                        "results_boards_targeted_top.json and .md")
    parser.add_argument("--addr", default=f"{SK_RAFT_SERVER_IP}:"
                        f"{SK_RAFT_SERVER_PORT}",
                        help="the server, host:port (default %(default)s)")
    args = parser.parse_args()
    ATTACH_REPEATS = args.attach_repeats
    setup = DESIGN_SETUPS[args.design]
    DESIGN, PBLOCK = args.design, setup["pblock"]
    EXCLUDED_PBLOCKS = setup["excluded"]
    RESULTS_JSON = HERE / f"{setup['results']}.json"
    RESULTS_MD = HERE / f"{setup['results']}.md"
    SK_RAFT_SERVER_IP, port = args.addr.rsplit(":", 1)
    SK_RAFT_SERVER_PORT = int(port)
    if args.quick:
        REPEATS, BATCH_REPEATS, FULL_REPEATS, ATTACH_REPEATS = 10, 3, 1, 3

    wanted = args.boards.split(",") if args.boards else None
    server = find_server_process()
    print("SK-RAFT server process:",
          f"{server.name()} (pid {server.pid})" if server
          else "not found: no server memory")
    idle_mb, uptime_s = server_idle(server)
    if idle_mb is not None:
        print(f"Server idle: {idle_mb:.1f} MB (USS), started "
              f"{uptime_s:.0f} s ago")
        if uptime_s > FRESH_SERVER_S:
            print("  The server was not restarted just before this run: "
                  "the idle value includes the memory of the earlier "
                  "clients.")

    report = {
        "date": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
        "host": f"{platform.system()} {platform.release()}",
        "python": platform.python_version(),
        "boards": BOARDS,
        "results": {},
        "info": {},
    }
    run0 = Runner(server)
    try:
        client = run0.once("connect", lambda: SkraftFpga.connect(
            ip=SK_RAFT_SERVER_IP, port=SK_RAFT_SERVER_PORT))
    except SkraftError as e:
        print(f"Cannot connect: {e}")
        return
    with client:
        report["server_version"] = client.version()
        devices = run0.once("get_devices", client.get_devices)
        found = {d.part_number.upper(): d.serial_number for d in devices}
        print("Connected FPGAs:", ", ".join(
            f"{p} ({s})" for p, s in found.items()) or "none")
        for board in BOARDS:
            if wanted and board["name"] not in wanted:
                continue
            board["serial"] = board["serial"] or found.get(board["part"])
            if not board["serial"]:
                print(f"\n=== {board['label']}: no {board['part']} "
                      "connected, skipped")
                continue
            info = {}
            results = run_board(client, board, server, info)
            if not results:
                print(f"  {board['label']}: nothing measured")
                continue
            results["connect"] = run0.results["connect"]
            results["get_devices"] = run0.results["get_devices"]
            info["date"] = report["date"]
            info["server_idle_mb"] = idle_mb
            info["server_uptime_s"] = uptime_s
            info["server_version"] = report["server_version"]
            report["results"][board["name"]] = results
            report["info"][board["name"]] = info

    # Keep the boards of earlier runs, so the boards can be measured one
    # at a time.
    if not args.fresh and RESULTS_JSON.exists():
        try:
            old = json.loads(RESULTS_JSON.read_text())
        except (OSError, ValueError):
            old = {}
        for name, results in old.get("results", {}).items():
            if name not in report["results"]:
                report["results"][name] = results
                report["info"][name] = old.get("info", {}).get(name, {})

    RESULTS_JSON.write_text(json.dumps(report, indent=2))
    if report["results"]:
        print("\n" + write_report(report))
        print(f"Results: {RESULTS_JSON}\n         {RESULTS_MD}")
    else:
        print("No board was measured.")


if __name__ == "__main__":
    main()
