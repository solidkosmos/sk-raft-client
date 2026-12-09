# Server

## Start the server

Start the server with one of the shortcuts in the Start menu (Linux: the applications menu). Each shortcut starts the newest installed version on port 3210, in one of three modes:

| Shortcut | Mode | What starts |
| --- | --- | --- |
| **sk-raft server** | `server` | The server only. Use it for your scripts and the examples. |
| **sk-raft jupyter** | `jupyter` | The server and JupyterLab, on the notebooks in [`jupyter_lab`](../jupyter_lab/README.md), usually at port 8888 (another port: `-jupyter-port`). |
| **sk-raft gui** | `gui` | The server and the SK-RAFT GUI, at <http://127.0.0.1:8080> in your web browser (another port: `-gui-port`). The GUI keeps its data (uploaded designs, alarms) in `%LOCALAPPDATA%\SolidKosmos\sk-raft-gui` (Linux: `~/.local/share/sk-raft-gui`). |

The server runs in one mode at a time. To change mode, stop it and start it again.

To start the server from a terminal, for example with [options](#command-line-options) or to run another version, type the full path of its program:

```
"C:\Program Files\SolidKosmos\sk-raft\bin\v<version>\sk-raft.exe"
/opt/SolidKosmos/sk-raft/bin/v<version>/sk-raft
```

On this page, `sk-raft` stands for this full path. `sk-raft -v` prints the version. Start the server as a normal user, not as an administrator.

At start-up, the server prints its [header](#header), checks the licence (without a valid licence it prints the reason and stops), opens its TCP port and prints:

```
10:41:07  INFO  grpcServer: ready on [::]:3210, waiting for a client (Ctrl+C to stop)
```

`[::]` means that the server accepts connections on all network interfaces. Keep the server running while you work. How clients connect to it is described in [Connection](connection.md#network).

## Command-line options

```
sk-raft [options] [folder, notebook or GUI arguments]
```

| Option | Description |
| --- | --- |
| `-mode <mode>` | What to start, one mode at a time: `server` (the server only, the default), `jupyter` (the server and JupyterLab) or `gui` (the server and the GUI). Also written `-mode=jupyter`. |
| `-port <number>` | The TCP port of the server, from 3210 to 3249. Default: 3210. |
| `-jupyter-port <number>` | The port of JupyterLab, with `-mode=jupyter`. Default: the port that JupyterLab selects, 8888 or the next free one. |
| `-gui-port <number>` | The port of the GUI, with `-mode=gui`. Default: the port in `config.yml` of the GUI, 8080. |
| `-inject-all-frames` | Also inject into the frames that SK-RAFT leaves out by default: the I/O blocks (IOB) and the hard blocks (for example PCIe). An upset there can change the behaviour of the I/O pins ([Device support](device-support.md#limitations-on-all-families)). |
| `-tls-cert <file>` | The TLS certificate of the server (PEM). Use together with `-tls-key`. |
| `-tls-key <file>` | The TLS private key of the server (PEM). With `-tls-cert`, the server accepts only TLS connections. |
| `-tls-public-key <file>` | The public key or certificate (PEM) of the clients that the server accepts. Needs `-tls-cert` and `-tls-key`. |
| `-v` | Prints the version and stops. |
| `-h` | Prints the options and stops. |

**Arguments after the options.** With `-mode=jupyter`, give a folder or a notebook for JupyterLab to open; the default is `jupyter_lab` of your copy of the client. With `-mode=gui`, the arguments go to the GUI (`sk-raft-gui` in the folder of the version). For example:

```
sk-raft -mode=jupyter -jupyter-port 8890 C:\work\my_notebooks
```

**Placement file for the GUI.** To show the modules of your design on the floorplan and to inject into one module, the GUI needs the placement file of the design, `<top>_placement.json`. Refer to [`auxiliary_components/export_placement`](../auxiliary_components/export_placement/README.md).

Only one instance of the SK-RAFT server is allowed per computer. If another program uses port 3210, the server stops with `failed to listen`. Start it with `-port`, and set the same port in `SK_RAFT_SERVER_PORT` at the top of the `main.py` of each example. TLS is described in [Connection](connection.md#tls).

## Files of the server

The server keeps its files in the default per-user folders of the operating system:

| File | Windows | Linux |
| --- | --- | --- |
| Log, `skraft.log` | `%LOCALAPPDATA%\SolidKosmos\sk-raft\logs` | `~/.local/share/SolidKosmos/sk-raft/logs` |
| Uploaded designs, one folder per design | `%LOCALAPPDATA%\SolidKosmos\sk-raft\designs` | `~/.local/share/SolidKosmos/sk-raft/designs` |
| Cache: frame addresses of each part, one file per part | `%LOCALAPPDATA%\SolidKosmos\sk-raft\cache` | `~/.local/share/SolidKosmos/sk-raft/cache` |

The [header](#header) shows the full paths to the log and the designs folder. The server appends to the log at each run, and keeps uploaded designs after the client disconnects, so a client can program a design again without uploading it. The first list or attach of a part creates its cache file ([Performance](#performance)).

The server also keeps temporary files there. The log and the designs grow over time; delete old ones while the server is stopped. When you uninstall the last version on Windows, the uninstaller removes the log, the cache and the temporary files, and keeps your designs. On Linux, it removes none of them.

## Header

At start-up, the server prints:

```
================================================================
 SK-RAFT - Reliability Assessment Fault-emulation Toolkit
 Server <version> (build 1a2b3c4, 2026-11-26T10:41:07Z)
 Copyright (c) 2026 SolidKosmos. All rights reserved.
 Use is subject to the SK-RAFT End User License Agreement.
----------------------------------------------------------------
 SK-RAFT licence: FULL (Dinkey dongle 1234567890)
----------------------------------------------------------------
 Host       windows/amd64, go1.27.3, PID 7524
 Log file   C:\Users\user\AppData\Local\SolidKosmos\sk-raft\logs\skraft.log
 Designs    C:\Users\user\AppData\Local\SolidKosmos\sk-raft\designs
 Listening  [::]:3210, TLS false, client key false
================================================================
```

| Line | Content |
| --- | --- |
| Server | Version, build and build time. Include them when you report a problem. |
| Licence | `FULL` (dongle or temporary key) or `TRIAL`, and the days left for a licence with an end date. |
| Host | Operating system, Go runtime and process ID. |
| Log file | Full path of the log. |
| Designs | Full path of the uploaded designs. |
| Listening | Address and port, and whether TLS and client keys are on. |

## Runtime messages

After the header, the server prints one line per event, with the time, the level (`INFO`, `WARN` or `ERROR`) and the message. It writes the same lines to the log.

```
19:34:45  INFO  grpcServer: client 127.0.0.1:53598 connected
19:34:45  INFO  grpcServer: attach started
19:34:54  INFO  grpcServer: attached to device 210183BFD452A (XC7A35T)
19:34:56  INFO  grpcServer: Programmed Artix7 (XC7A35T) in 1.5 s with top.bit, top.ebd, top.ll
19:35:10  INFO  grpcServer: client 127.0.0.1:53598 disconnected, its device and session are closed
```

| Level | Message | Meaning |
| --- | --- | --- |
| INFO | `ready on <address>, ...` | The server accepts clients. |
| INFO | `client <address> connected` | A client connected. |
| INFO | `attach started` / `attached to device <serial> (<part>)` | A client reserved a board. The time between the two is the attach time. |
| INFO | `Programmed <family> (<part>) in <s> s with <files>` | The FPGA is programmed with these files. |
| INFO | `TCK frequency configured at <f> <unit>` | The client changed the JTAG clock. |
| WARN | `the SK-RAFT licence ends in <n> days (<date>)` | At each attach, for a licence with an end date. |
| WARN | `rejected client <address>, ...` | A second client tried to connect. |
| ERROR | the reason of a failed request | See [Troubleshooting](troubleshooting.md). |
| INFO | `client <address> disconnected, ...` | The client left and the server released its board. |
| INFO | `stopping`, `stopped` | The server is stopping (`Ctrl+C`). |

## Stop the server

Press `Ctrl+C` in the server window. The server stops accepting requests, lets the running request finish (for example, a full readback still reaches the client), releases the board and prints `stopped`. A second `Ctrl+C`, or closing the window, stops it at once.

A script that is still connected gets an error at its next call, for example `UNAVAILABLE` or "connection refused". The FPGA keeps its design and the injected upsets. Program the FPGA again to remove them.

## Performance

Measured with SK-RAFT 1.0.3 in November 2026, with the design `targeted_top` of the getting-started examples (16 LUTs, 55 flip-flops), and with the server and the Python client on one computer: AMD Ryzen 7 5825U, 16 GB RAM, Windows 11, JTAG clock 15 MHz. The values are medians. Your times depend on your computer, board and SK-RAFT version: measure them with [`get_started/speed_test`](../get_started/speed_test/README.md).

| | Basys 3 | PYNQ-Z2 | ZUBoard 1CG | TE0841 |
| --- | --- | --- | --- | --- |
| Part | XC7A35T | XC7Z020 | XCZU1CG | XCKU040 |
| Bitstream | 2.19 MB | 4.05 MB | 2.98 MB | 15.88 MB |
| CRAM frames × words | 5,568 × 101 | 10,262 × 101 | 7,997 × 93 | 32,592 × 123 |
| CRAM bits | 17,995,776 | 33,166,784 | 23,799,072 | 128,282,112 |
| Essential bits | 18,563 | 18,893 | 67,609 | 71,970 |
| Server memory after programming | 172.5 MB | 242.9 MB | 213.9 MB | 1,191.2 MB |
| List or attach, first time (creates the cache) | 4,334 ms | 8,787 ms | 7,595 ms | 26,749 ms |
| List or attach, next times | 112 ms | 153 ms | 136 ms | 458 ms |
| Upload the design (bit, EBD, LL) | 107 ms | 202 ms | 157 ms | 715 ms (with XDC) |
| Program the FPGA | 6.35 s | 4.05 s | 3.41 s | 10.53 s |
| Read 1 frame (`readback_range`) | 1.16 ms | 1.29 ms | 1.30 ms | 1.44 ms |
| Read 100 frames in one call | 26.3 ms | 26.4 ms | 24.4 ms | 34.7 ms |
| Write 1 frame (`write_frame`) | 0.86 ms | 0.94 ms | 1.07 ms | 0.95 ms |
| Full readback (`readback`) | 1.67 s | 3.15 s | 2.24 s | 12.67 s |
| Flip one CRAM bit (`inject_at`) | 1.69 ms | 1.91 ms | 2.09 ms | 1.94 ms |
| Random injection, essential bits | 1.70 ms | 1.88 ms | 2.16 ms | 1.81 ms |
| Flip one flip-flop bit (`inject_at`) | 3.60 ms | 3.83 ms | 9.22 ms | 8.73 ms |
| Random injection, flip-flops | 3.58 ms | 3.83 ms | 9.21 ms | 8.30 ms |

What this means in practice:

- **Attach once per campaign.** The first list or attach of a part reads all its frame addresses through JTAG and caches them. The larger the device, the larger the attach time.
- **JTAG dominates.** A call on one frame takes 1 to 2.2 ms, of which 0.2 to 0.3 ms is outside JTAG.
- **Full readback** takes about 0.3 to 0.4 ms per frame, so it grows with the size of the device.
- **Flip-flop injection** takes about 2.5 times longer on UltraScale and UltraScale+ than on 7 series.

