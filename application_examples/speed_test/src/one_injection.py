# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.

"""Times one random injection into the essential bits and one into the
flip-flops, in microseconds.

Each kind is injected two times: the first injection builds the list of
candidate bits on the server, the second one uses the saved list.
"""

import time
from pathlib import Path

from skraft import Design, SkraftFpga, TargetMemory

SK_RAFT_SERVER_IP = "127.0.0.1"
SK_RAFT_SERVER_PORT = 3210

DESIGN_DIR = (Path(__file__).resolve().parents[3] / "get_started" / "hw"
              / "design_examples" / "basys3" / "targeted_top")
design = Design(
    bit=str(DESIGN_DIR / "targeted_top.bit"),
    ebd=str(DESIGN_DIR / "targeted_top.ebd"),
    ll=str(DESIGN_DIR / "targeted_top.ll"),
)


def timed_us(call) -> float:
    """Run call() once and return its time in microseconds."""
    start = time.perf_counter_ns()
    call()
    return (time.perf_counter_ns() - start) / 1000


with SkraftFpga.connect(ip=SK_RAFT_SERVER_IP,
                        port=SK_RAFT_SERVER_PORT) as client:
    # Attach to the first board that the server lists.
    serial_number = client.get_devices()[0].serial_number
    with client.attach(serial_number) as dev:
        dev.upload_design_to_server(design)
        dev.program_fpga(design)

        for name, memory in (("ebit", TargetMemory.ESSENTIAL_CRAM),
                             ("ff", TargetMemory.FF)):
            first = timed_us(lambda: dev.inject_random(memory))
            second = timed_us(lambda: dev.inject_random(memory))
            print(f"{name:>4}: first {first:>8,.0f} us (builds the list), "
                  f"second {second:>8,.0f} us (saved list)")

        # Correct the upsets.
        dev.program_fpga(design)
