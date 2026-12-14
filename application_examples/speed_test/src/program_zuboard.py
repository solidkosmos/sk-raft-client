"""Program the ZUBoard 1CG (XCZU1CG) with brams_top through SK-RAFT.

Usage (from this folder, with the SK-RAFT server running):
    python program_zuboard.py
"""

import time
from pathlib import Path

from skraft import Design, SkraftFpga

SK_RAFT_SERVER_IP = "127.0.0.1"
SK_RAFT_SERVER_PORT = 3210
PART = "XCZU1CG"

DESIGN = Path(__file__).resolve().parent.parent / "hw" / "designs" / "zuboard" / "brams_top"


def main() -> None:
    design = Design(bit=str(DESIGN / "brams_top.bit"),
                    ebd=str(DESIGN / "brams_top.ebd"),
                    ll=str(DESIGN / "brams_top.ll"))

    with SkraftFpga.connect(ip=SK_RAFT_SERVER_IP,
                              port=SK_RAFT_SERVER_PORT) as client:
        t = time.perf_counter()
        devices = client.get_devices()
        print(f"get_devices: {time.perf_counter() - t:.1f} s")
        for d in devices:
            print(f"  {d.part_number} ({d.serial_number})")

        serial = next((d.serial_number for d in devices
                       if d.part_number.upper() == PART), None)
        if serial is None:
            raise SystemExit(f"no {PART} connected")

        t = time.perf_counter()
        dev = client.attach(serial)
        print(f"attach {serial}: {time.perf_counter() - t:.1f} s")
        try:
            t = time.perf_counter()
            dev.upload_design_to_server(design)
            print(f"upload: {time.perf_counter() - t:.2f} s")

            t = time.perf_counter()
            dev.program_fpga(design)
            print(f"program: {time.perf_counter() - t:.2f} s")
        finally:
            dev.release()
    print("done")


if __name__ == "__main__":
    main()
