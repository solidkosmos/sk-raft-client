"""Reproduce the server panic when attaching with two or more boards on JTAG.

Server 1.0.0.alpha.34-11 (e4d3e6f) panics with a nil pointer in
(*Bus).DisconnectDevice, called from FpgaSelectDevice, at the first attach
when more than one FPGA is connected. Commit ef71872 is the fix.

With at least two boards connected and the server running:
    python repro_multi_board_attach.py

The script lists the boards, then attaches and releases each one in turn,
and checks after each step that the server still answers.
"""

import time

from skraft import RegisterAddress, SkraftError, SkraftFpga

SK_RAFT_SERVER_IP = "127.0.0.1"
SK_RAFT_SERVER_PORT = 3210


def server_alive() -> bool:
    try:
        with SkraftFpga.connect(ip=SK_RAFT_SERVER_IP,
                                  port=SK_RAFT_SERVER_PORT) as probe:
            probe.version()
        return True
    except SkraftError:
        return False


def main() -> None:
    with SkraftFpga.connect(ip=SK_RAFT_SERVER_IP,
                              port=SK_RAFT_SERVER_PORT) as client:
        print("server", client.version())
        t = time.perf_counter()
        devices = client.get_devices()
        print(f"get_devices: {time.perf_counter() - t:.1f} s")
        for d in devices:
            print(f"  {d.part_number} ({d.serial_number})")
        if len(devices) < 2:
            raise SystemExit("connect at least two boards to reproduce the bug")

        for d in devices:
            print(f"\nattach {d.part_number} ({d.serial_number})")
            t = time.perf_counter()
            try:
                dev = client.attach(d.serial_number)
            except SkraftError as e:
                print(f"  attach failed after {time.perf_counter() - t:.1f} s: {e}")
            else:
                print(f"  attached in {time.perf_counter() - t:.1f} s, "
                      f"IDCODE register 0x{dev.read_register(RegisterAddress.IDCODE):08X}")
                dev.release()
                print("  released")
            if not server_alive():
                print("\nBUG REPRODUCED: the server stopped answering "
                      "(check its console for the DisconnectDevice panic)")
                return
            print("  server still answers")

    print("\nNo crash: every board attached and released, the server is up.")


if __name__ == "__main__":
    main()
