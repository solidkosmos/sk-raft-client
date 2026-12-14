# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.

"""Speed test: the time of the main SK-RAFT calls, seen from the client.

The script measures each call many times and prints the minimum, median,
mean, 95th percentile and maximum, in milliseconds:

  rpc_version          Version RPC. No hardware access: the time of one
                       round trip between the client and the server.
  read_register        FpgaReadRegister of the IDCODE register: the
                       shortest call with a JTAG access.
  read_1, read_100     FpgaReadBackRange of 1 frame and of 100 frames.
  write_1              FpgaWriteFrame of 1 frame.
  write_100_seq        100 FpgaWriteFrame calls, one after the other.
  write_100_pipelined  100 FpgaWriteFrame calls sent together (only if
                       PIPELINED is True, see below).
  inject_at            FpgaBitFlip of one CRAM bit.
  inject_random_ess    FpgaRandomBitFlip into the essential bits.
  inject_random_ff     FpgaRandomBitFlip into the flip-flops.
  inject_at_ff         FpgaBitFlip of one flip-flop bit.

inject_random_* and inject_at* do the same bit flip. A random injection
also chooses the bit: the server builds the list of the candidate bits at
the first random injection after the programming, and keeps it.

Each test runs two times: through the skraft API (_api) and directly
through the gRPC stub with a request built in advance (_raw). The
difference is the cost of the Python API layer. rpc_version gives the
cost of the gRPC round trip itself. What remains of a call is the server
and the hardware.

The writes write back the same frames that the script read, so the CRAM
does not change. Each inject_at* flip is flipped back by the next call.
After these tests, the script reads the frames again to check them. The
random upsets are not corrected: the script programs the FPGA again
before the flip-flop tests and at the end.

The results go to results_python.json.
"""

import json
import statistics
import time
from concurrent.futures import wait
from pathlib import Path

from google.protobuf import empty_pb2
from skraft import Design, SkraftError, SkraftFpga, TargetMemory
from skraft import skraft_client_pb2 as pb

# --------------------------------------------------------------------------- #
# Configuration. Set these values for your setup.
# --------------------------------------------------------------------------- #
SK_RAFT_SERVER_IP = "127.0.0.1"
SK_RAFT_SERVER_PORT = 3210

# The design: targeted_top of the getting-started examples (bitstream, EBD
# file and LL file). BOARD is "basys3" or "zedboard".
BOARD = "basys3"
DESIGN_DIR = (Path(__file__).resolve().parents[3] / "get_started" / "hw"
              / "design_examples" / BOARD / "targeted_top")
design = Design(
    bit=str(DESIGN_DIR / "targeted_top.bit"),
    ebd=str(DESIGN_DIR / "targeted_top.ebd"),
    ll=str(DESIGN_DIR / "targeted_top.ll"),
)

# The number of measurements of each single call, and of each 100-frame
# batch.
REPEATS = 50
BATCH_REPEATS = 10
# The calls before each test that are not measured (connection set-up).
WARMUP = 3
# The number of frames of the batch tests.
BATCH_FRAMES = 100
# The index of the first frame of the tests in the FAR list of the server.
FIRST_FRAME_INDEX = 100
# The bit that inject_at flips (and flips back): word and bit in the first
# frame of the tests.
INJECT_WORD = 50
INJECT_BIT = 0
# The configuration register that read_register reads: IDCODE.
REGISTER_ADDR = 0x0C

# Send the 100 writes of write_100_pipelined together, without waiting for
# each reply. Only use it if the server serializes the hardware access of
# concurrent calls. Otherwise, the JTAG sequences can mix, and the frames
# that the device receives can be wrong. The script checks the frames
# after the test, and programs the FPGA again at the end.
PIPELINED = False

RESULTS_FILE = Path(__file__).resolve().parent / "results_python.json"


def measure(call, repeats: int, frames: int = 1) -> dict:
    """Run call() WARMUP + repeats times and return the statistics."""
    for _ in range(WARMUP):
        call()
    times = []
    for _ in range(repeats):
        start = time.perf_counter_ns()
        call()
        times.append((time.perf_counter_ns() - start) / 1e6)
    times.sort()
    return {
        "n": repeats,
        "frames": frames,
        "min_ms": times[0],
        "median_ms": statistics.median(times),
        "mean_ms": statistics.fmean(times),
        "p95_ms": times[min(len(times) - 1, int(0.95 * len(times)))],
        "max_ms": times[-1],
    }


def print_table(results: dict) -> None:
    print(f"\n{'TEST':<28} {'N':>4} {'MIN':>8} {'MEDIAN':>8} {'MEAN':>8} "
          f"{'P95':>8} {'MAX':>8} {'/FRAME':>8}   (ms)")
    for name, r in results.items():
        per_frame = r["median_ms"] / r["frames"]
        print(f"{name:<28} {r['n']:>4} {r['min_ms']:>8.3f} "
              f"{r['median_ms']:>8.3f} {r['mean_ms']:>8.3f} "
              f"{r['p95_ms']:>8.3f} {r['max_ms']:>8.3f} {per_frame:>8.3f}")


def main() -> None:
    results = {}
    try:
        with SkraftFpga.connect(ip=SK_RAFT_SERVER_IP,
                                port=SK_RAFT_SERVER_PORT) as client:
            server_version = client.version()
            # Attach to the first board that the server lists.
            serial_number = client.get_devices()[0].serial_number
            with client.attach(serial_number) as dev:
                stub = client._stub  # the gRPC stub, for the _raw tests

                dev.upload_design_to_server(design)
                dev.program_fpga(design)
                dev.configure_seed(0)
                print(f"Programmed {serial_number} with {design.bit}.")

                fars = dev.far_list()
                first = min(FIRST_FRAME_INDEX, len(fars) - BATCH_FRAMES)
                far0, far_last = fars[first], fars[first + BATCH_FRAMES - 1]
                golden_1 = dev.readback_range(far0, far0)
                golden = dev.readback_range(far0, far_last)
                print(f"Test frames: {len(golden)} frames from FAR "
                      f"{far0:#010x} to {far_last:#010x}.")

                # Requests built in advance for the _raw tests.
                req_version = empty_pb2.Empty()
                req_read_1 = pb.FpgaReadbackTarget(
                    start_frame_address=far0, end_frame_address=far0)
                req_read_n = pb.FpgaReadbackTarget(
                    start_frame_address=far0, end_frame_address=far_last)
                req_writes = [
                    pb.FpgaWriteFrameRequest(frame=pb.FpgaFrame(
                        frame_address=f.far,
                        words=[w.value for w in f.words]))
                    for f in golden
                ]
                req_flip = pb.FpgaInjectionTarget(
                    frame_address=far0, word_index=INJECT_WORD,
                    bit_index=INJECT_BIT, kind=pb.FPGA_TARGET_KIND_CRAM)

                req_register = pb.FpgaReadRegisterRequest(addr=REGISTER_ADDR)

                results["rpc_version"] = measure(
                    lambda: stub.Version(req_version), REPEATS)
                results["read_register_api"] = measure(
                    lambda: dev.read_register(REGISTER_ADDR), REPEATS)
                results["read_register_raw"] = measure(
                    lambda: stub.FpgaReadRegister(req_register), REPEATS)

                results["read_1_api"] = measure(
                    lambda: dev.readback_range(far0, far0), REPEATS)
                results["read_1_raw"] = measure(
                    lambda: stub.FpgaReadBackRange(req_read_1), REPEATS)
                results["read_100_api"] = measure(
                    lambda: dev.readback_range(far0, far_last),
                    BATCH_REPEATS, len(golden))
                results["read_100_raw"] = measure(
                    lambda: stub.FpgaReadBackRange(req_read_n),
                    BATCH_REPEATS, len(golden))

                results["write_1_api"] = measure(
                    lambda: dev.write_frame(golden_1[0]), REPEATS)
                results["write_1_raw"] = measure(
                    lambda: stub.FpgaWriteFrame(req_writes[0]), REPEATS)

                def write_seq_api():
                    for frame in golden:
                        dev.write_frame(frame)

                def write_seq_raw():
                    for request in req_writes:
                        stub.FpgaWriteFrame(request)

                results["write_100_seq_api"] = measure(
                    write_seq_api, BATCH_REPEATS, len(golden))
                results["write_100_seq_raw"] = measure(
                    write_seq_raw, BATCH_REPEATS, len(golden))

                if PIPELINED:
                    def write_pipelined_raw():
                        calls = [stub.FpgaWriteFrame.future(r)
                                 for r in req_writes]
                        wait(calls)
                        for c in calls:
                            c.result()

                    results["write_100_pipelined_raw"] = measure(
                        write_pipelined_raw, BATCH_REPEATS, len(golden))

                # An even number of flips in each test (WARMUP + flips), so
                # the bit ends as it started.
                flips = REPEATS + (WARMUP + REPEATS) % 2
                results["inject_at_api"] = measure(
                    lambda: dev.inject_at(far0, INJECT_WORD, INJECT_BIT,
                                          TargetMemory.CRAM), flips)
                results["inject_at_raw"] = measure(
                    lambda: stub.FpgaBitFlip(req_flip), flips)

                # Check that the test frames did not change.
                after = dev.readback_range(far0, far_last)
                changed = sum(a.far != g.far or
                              [w.value for w in a.words]
                              != [w.value for w in g.words]
                              for a, g in zip(after, golden))
                print(f"Frame check: {changed} of {len(golden)} test frames "
                      f"changed.")

                # Random upsets. They are not corrected: the FPGA is
                # programmed again after each test.
                req_random_ess = pb.FpgaInjectionOptions(essentials=True)
                req_random_ff = pb.FpgaInjectionOptions(
                    include_flip_flops=True)

                results["inject_random_ess_api"] = measure(
                    lambda: dev.inject_random(TargetMemory.ESSENTIAL_CRAM),
                    REPEATS)
                results["inject_random_ess_raw"] = measure(
                    lambda: stub.FpgaRandomBitFlip(req_random_ess), REPEATS)
                dev.program_fpga(design)

                results["inject_random_ff_api"] = measure(
                    lambda: dev.inject_random(TargetMemory.FF), REPEATS)
                results["inject_random_ff_raw"] = measure(
                    lambda: stub.FpgaRandomBitFlip(req_random_ff), REPEATS)
                dev.program_fpga(design)

                # One flip-flop bit, flipped and flipped back, at the location
                # of a random flip-flop upset.
                ff = stub.FpgaRandomBitFlip(req_random_ff).target
                req_flip_ff = pb.FpgaInjectionTarget(
                    frame_address=ff.frame_address, word_index=ff.word_index,
                    bit_index=ff.bit_index, kind=pb.FPGA_TARGET_KIND_FLIP_FLOP)
                results["inject_at_ff_api"] = measure(
                    lambda: dev.inject_at(ff.frame_address, ff.word_index,
                                          ff.bit_index, TargetMemory.FF),
                    flips)
                results["inject_at_ff_raw"] = measure(
                    lambda: stub.FpgaBitFlip(req_flip_ff), flips)

                dev.program_fpga(design)
                print("Programmed again.")
    except SkraftError as e:
        print(f"Speed test failed: {e}")
        return

    print_table(results)
    RESULTS_FILE.write_text(json.dumps({
        "client": "python",
        "server_version": server_version,
        "results": results,
    }, indent=2))
    print(f"\nResults written to {RESULTS_FILE}")


if __name__ == "__main__":
    main()
