# SPDX-License-Identifier: Apache-2.0
# Copyright (C) 2026 SOLIDKOSMOS S.A.

"""Attach test: the time of the JTAG scan and of the attach of each board.

For each connected board of multi_board.BOARDS it measures connect,
get_devices, the 1st attach, the 2nd attach (after the release of the 1st)
and the median of ATTACH_REPEATS attach + release pairs, with the memory of
the server. It does not upload or program a design.

The server keeps a cache of the device data of each part (the skraft_cache
folder of the server). To measure an attach without the cache, stop the
server, delete the folder, and start the server again. The script reports,
for each board, whether the cache file of its part was there before the
1st attach (--cache).

The results go to results_attach.json and results_attach.md. A run keeps
the boards of the earlier runs (unless --fresh), as multi_board.py does.

Usage, from src/:
  python attach_test.py
  python attach_test.py --boards te0841 --repeats 10
  python attach_test.py --cache C:/path/to/skraft_cache --label "no cache"
"""

import argparse
import json
import platform
import time
from datetime import datetime, timezone
from pathlib import Path

from skraft import SkraftError, SkraftFpga

import multi_board as mb

RESULTS_JSON = mb.HERE / "results_attach.json"
RESULTS_MD = mb.HERE / "results_attach.md"


def cache_file(cache: "Path | None", part: str) -> "dict | None":
    """The cache file of a part: whether it exists, and its size."""
    if cache is None:
        return None
    f = cache / part
    return {"exists": f.exists(), "bytes": f.stat().st_size if f.exists() else 0}


def attach_board(client, board, server, repeats, cache) -> dict:
    serial = board["serial"]
    print(f"\n=== {board['label']} ({board['part']}, {serial})")
    run = mb.Runner(server)
    info = {"serial": serial, "cache_before": cache_file(cache, board["part"])}
    dev = run.once("attach_first", lambda: client.attach(serial))
    run.once("release", dev.release)
    info["cache_after"] = cache_file(cache, board["part"])
    times, failures = [], []
    with mb.MemorySampler(server) as mem:
        for _ in range(repeats):
            start = time.perf_counter_ns()
            try:
                dev = client.attach(serial)
            except SkraftError as e:
                failures.append(str(e))
                print(f"  attach failed: {e}")
                continue
            times.append((time.perf_counter_ns() - start) / 1e6)
            dev.release()
    info["attach_failures"] = len(failures)
    info["attach_errors"] = failures
    res = run.results
    if times:
        res["attach_second"] = mb.stats(times[:1])
        res["attach"] = {**mb.stats(times), **mem.result(), "times_ms": times}
        print(f"  {'attach_second':<24} {times[0]:9.3f} ms")
        print(f"  {'attach':<24} median {res['attach']['median_ms']:9.3f} ms "
              f"({len(times)} attach + release, {len(failures)} failed)")
    for when in ("cache_before", "cache_after"):
        c = info[when]
        if c is not None:
            print(f"  cache file {board['part']} {when.split('_')[1]} the 1st "
                  f"attach: {'yes, %d bytes' % c['bytes'] if c['exists'] else 'no'}")
    return {"results": res, "info": info}


def fmt_cache(c):
    if c is None:
        return "-"
    return f"yes ({c['bytes']:,} bytes)" if c["exists"] else "no"


def write_report(report: dict) -> str:
    boards = [b for b in mb.BOARDS if b["name"] in report["boards"]]
    head = "| | " + " | ".join(b["label"] for b in boards) + " |"
    sep = "| --- |" + " --- |" * len(boards)
    lines = ["# Attach test", "",
             "Time in ms. connect, get_devices and the 1st and 2nd attach are "
             "single measurements; the last row is the median of the "
             "repeats.", "", head, sep]

    def row(label, f):
        lines.append(f"| {label} | " + " | ".join(
            f(report["boards"][b["name"]]) for b in boards) + " |")

    def ms(key, stat="median_ms"):
        return lambda r: mb.fmt_ms(r["results"].get(key, {}).get(stat))

    row("Measured", lambda r: r["date"])
    row("Run", lambda r: r.get("label") or "-")
    row("Server", lambda r: r["server_version"])
    row("Serial", lambda r: f"`{r['info']['serial']}`")
    row("Cache file of the part before the 1st attach",
        lambda r: fmt_cache(r["info"]["cache_before"]))
    row("Cache file after the 1st attach",
        lambda r: fmt_cache(r["info"]["cache_after"]))
    row("connect", ms("connect"))
    row("get_devices (JTAG scan)", ms("get_devices"))
    row("attach, 1st", ms("attach_first"))
    row("attach, 2nd", ms("attach_second"))
    row("attach, median of the repeats", ms("attach"))
    row("Repeats (failed)", lambda r: "{} ({})".format(
        r["results"].get("attach", {}).get("n", 0),
        r["info"]["attach_failures"]))
    row("Server, 1st attach (peak - before)", lambda r: "+{} MB".format(
        mb.fmt(r["results"]["attach_first"]["server_delta_mb"])))
    text = "\n".join(lines) + "\n"
    RESULTS_MD.write_text(text, encoding="utf-8")
    return text


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--boards", help="comma list: "
                        + ",".join(b["name"] for b in mb.BOARDS))
    parser.add_argument("--repeats", type=int, default=mb.ATTACH_REPEATS,
                        help="attach + release pairs after the 1st attach "
                        "(default %(default)s)")
    parser.add_argument("--cache", type=Path,
                        help="the skraft_cache folder of the server, to "
                        "report whether the cache file of each part exists")
    parser.add_argument("--label", help="a name for this run in the table, "
                        "for example 'no cache'")
    parser.add_argument("--fresh", action="store_true",
                        help="start a new results file")
    parser.add_argument("--no-scan", action="store_true",
                        help="attach without get_devices before (the JTAG "
                        "scan fills the cache): the serial numbers come from "
                        "results_boards.json. Needs --boards")
    parser.add_argument("--addr", default=f"{mb.SK_RAFT_SERVER_IP}:"
                        f"{mb.SK_RAFT_SERVER_PORT}",
                        help="the server, host:port (default %(default)s)")
    args = parser.parse_args()
    ip, port = args.addr.rsplit(":", 1)
    mb.SK_RAFT_SERVER_PORT = int(port)
    wanted = args.boards.split(",") if args.boards else None

    server = mb.find_server_process()
    print("SK-RAFT server process:",
          f"{server.name()} (pid {server.pid})" if server
          else "not found: no server memory")
    date = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    run0 = mb.Runner(server)
    measured = {}
    try:
        client = run0.once("connect", lambda: SkraftFpga.connect(
            ip=ip, port=int(port)))
    except SkraftError as e:
        print(f"Cannot connect: {e}")
        return
    with client:
        version = client.version()
        if args.no_scan:
            known = json.loads(mb.RESULTS_JSON.read_text())["info"]
            found = {b["part"]: known[b["name"]]["serial"] for b in mb.BOARDS
                     if b["name"] in (wanted or []) and b["name"] in known}
            print("No JTAG scan; serial numbers from results_boards.json:",
                  found)
        else:
            devices = run0.once("get_devices", client.get_devices)
            found = {d.part_number.upper(): d.serial_number for d in devices}
            print("Connected FPGAs:", ", ".join(
                f"{p} ({s})" for p, s in found.items()) or "none")
        for board in mb.BOARDS:
            if wanted and board["name"] not in wanted:
                continue
            board["serial"] = board["serial"] or found.get(board["part"])
            if not board["serial"]:
                continue
            try:
                r = attach_board(client, board, server, args.repeats,
                                 args.cache)
            except SkraftError as e:
                print(f"  {board['label']} stopped: {e}")
                continue
            for key in ("connect", "get_devices"):
                if key in run0.results:
                    r["results"][key] = run0.results[key]
            r.update(date=date, server_version=version, label=args.label)
            measured[board["name"]] = r

    report = {"host": f"{platform.system()} {platform.release()}",
              "python": platform.python_version(), "boards": {}}
    if not args.fresh and RESULTS_JSON.exists():
        try:
            report["boards"] = json.loads(RESULTS_JSON.read_text())["boards"]
        except (OSError, ValueError, KeyError):
            pass
    report["boards"].update(measured)
    RESULTS_JSON.write_text(json.dumps(report, indent=2))
    if report["boards"]:
        print("\n" + write_report(report))
        print(f"Results: {RESULTS_JSON}\n         {RESULTS_MD}")
    else:
        print("No board was measured.")


if __name__ == "__main__":
    main()
