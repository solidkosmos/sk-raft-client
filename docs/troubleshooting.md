# Troubleshooting

The server prints the reason of each problem on its console and in `skraft.log` ([Server](server.md#runtime-messages)). The client gets the same message. Find the message in the tables below. Problems that SolidKosmos knows about and has not fixed yet are in [Known issues](../KNOWN_ISSUES.md).

## Installation and activation

The Windows setup writes a log into the temporary folder of the user: `%TEMP%\Setup Log <date> #<number>.txt`. On Linux, the installer prints its messages in the terminal; copy them. Send the log or the text with your report ([Support](support.md#report-a-problem)).

| Message | Cause | What to do |
| --- | --- | --- |
| Windows: "Windows protected your PC" | The setup is not signed, and Windows does not know it. | Download the setup again from the link of SolidKosmos, or contact SolidKosmos (`info@solidkosmos.gr`). |
| `There is not enough space on the drive of this folder: SK-RAFT needs <size>, and the drive has <size>.` (Linux: `there is not enough space on the drive of <folder>: ...`) | The drive of the folder of SK-RAFT does not have sufficient space. The full setup also needs space for the new device databases until it replaces the old ones. | Select a folder on a different drive, or free up space. |
| `This folder has no device databases of SK-RAFT. This update setup does not contain them: ...` (Linux: `there are no device databases of SK-RAFT in <folder>. ...`) | The update setup installs only over the device databases of its version. The folder has none: SK-RAFT is not on the computer, it is in a different folder, or only SK-RAFT 1.0.3 or before is on the computer. | Select the folder of SK-RAFT (Linux: `--dir <folder>`), or use the full setup of that version ([Installation](installation.md#update-or-install-another-version)). |
| `The device databases in this folder are the ones of SK-RAFT <version>. SK-RAFT <version> needs different device databases: ...` | The new version needs different device databases. | Use the full setup of that version. It replaces the device databases. |
| `The folder <folder>\db is not a folder of SK-RAFT.` (Linux: `the folder <folder>/db is not a folder of SK-RAFT.`) | The folder that you selected has a folder `db` that SK-RAFT did not make. The setup does not change it. | Select a different folder for SK-RAFT (Linux: `--dir <folder>`). |
| `SK-RAFT <version> is running: ...` | The server of that version runs, or a script of the Python client (the Python of that version), and the setup or the uninstaller must change its files. | Stop the server ([Server](server.md#stop-the-server)) or the script, then click **Retry** (Linux: push `Enter`). |
| `Setup could not copy the SK-RAFT Client to <folder> (robocopy <number>). Run the setup again, and select a different folder.` | Setup could not write to the folder that you selected for the copy of the client, for example a folder of the system or a full drive. | Run the setup again and select a folder that you can write to, for example in your Documents folder. |
| `During the installation, Setup could not use the account of the user who started it. After that, Setup used the account that approved the setup.` | Windows asked another account (an administrator) to approve the setup, and Setup could no longer act as you. The copy of the client may then be in the folders of that account. | Nothing, if the message names a folder that suits you. Else run the setup again, signed in as the user who will use SK-RAFT. |
| `Setup could not install the SK-RAFT Python client and JupyterLab into ...` (Linux: `The installer could not ...`) | The SK-RAFT Python environment could not write to your client copy, or pip stopped. Its message is in the log of the setup (Linux: above). | Run the setup again, and select **Reinstall** (the update setup: **Update**). Or run `scripts/create_environment` and `scripts/install_jupyter` in your copy of the client ([Installation](installation.md#the-python-environment)). |
| `Setup renamed <folder>\.venv, which was there before and was not the one of SK-RAFT <version>, to .venv.old, and made a new one.` (or `... and did not work, ...`; Linux: `The installer renamed ...`) | Your examples folder had a `.venv` of a different Python, or a `.venv` that did not work (for example, without pip). | Nothing: the new `.venv` has the client and JupyterLab. Your old `.venv` is in `.venv.old` (or `.venv.old-2`, ...), with all its files. Delete it when you do not need it. |
| `Setup could not rename <folder>\.venv, which was there before, ...` (Linux: `The installer could not rename ...`) | A program uses a file of that `.venv`, for example a terminal or JupyterLab. | Close the programs that use it. Then run the setup again, and select **Reinstall** (the update setup: **Update**). |
| Windows: `The path of the examples folder has <number> characters. The Python client and JupyterLab in its folder .venv need a shorter path on this computer, ...` | Long paths are not enabled on the computer, and some files of `.venv` would have a path that is longer than Windows permits. | Select a shorter folder, for example `C:\SK-RAFT\sk-raft-client`. |
| Windows: the page **Preparing to Install** lists `sk-raft.exe` or a different program | The program uses a file that the setup must replace, for example a device database. | Keep **Automatically close the applications**, and click **Next**. Or stop the server ([Server](server.md#stop-the-server)) and close the other program yourself. |
| `Setup cannot replace the device databases in <folder>: a program uses them.` (Linux: `The installer cannot replace the device databases in <folder>.`) Exit code `12`. | A program, for example a server of a different version, or a file manager, uses the folder of the device databases. SK-RAFT is installed, and the device databases that are there stay. | Stop all the SK-RAFT servers, and close the programs that use the folder. Click **Retry**, or install the full setup again. |
| `Setup cannot uninstall SK-RAFT <version> of the folders of SK-RAFT 1.0.3 and before` (Linux: `SK-RAFT <version> stays: uninstall it with its uninstaller.`) | The older version runs, or its uninstaller failed. | Stop it, and uninstall it in **Installed apps** of the Windows Settings (Linux: with its uninstaller). Then run the setup again. |
| `DinkeyChange stopped with an error. ... (Dinkey error <number>)` | The setup cannot download the online trial key. Usually the computer is not connected to the internet. | Connect the computer to the internet, then click **Next** again. If the error stays, send the number to SolidKosmos. |
| `No more online trial keys are available.`, `The trial of SK-RAFT on this computer has ended.` | This computer used its online trial key, or the trial period is over. | Ask SolidKosmos for a USB trial dongle. |
| `There is no trial key of SK-RAFT to download.`, `The online trial key is not available now.` | The online trial is not available. | Ask SolidKosmos for a USB trial dongle. |
| Linux: `DinkeyChange64 did not download the trial key (exit code <number>)` | The installer cannot download the online trial key. The message of `DinkeyChange64` is above this message. | Connect the computer to the internet, then type the command that the message shows. If the error stays, send the two messages to SolidKosmos. |
| Linux: `Dinkey's inst could not set up the dongle` | The computer has no `udev` rules. | Install the package `udev`, then type the command that the message shows. |
| Linux: `this SK-RAFT is for <arch> computers; this one is <type>` | The setup is for a different type of computer. | Use the setup for your type of computer: `x86_64` or `aarch64`. Or ask SolidKosmos for it. |
| Linux: `SK-RAFT needs the GNU C Library (glibc) <version> or newer` | The Linux distribution is too old. | Use a newer Linux, for example Ubuntu 24.04. |
| Linux: `SK-RAFT needs shared libraries that this Linux does not have: libcrypto.so.3. ...` | OpenSSL 3 is not installed. The installer did not install anything. | Install it, for example `sudo apt install libssl3t64` on Ubuntu 24.04. Then run the installer again. |
| Linux: the server stops at once with `error while loading shared libraries: libcrypto.so.3` | OpenSSL 3 is not installed (for example, it was removed after the installation). | Install it, for example `sudo apt install libssl3t64` on Ubuntu 24.04. |
| Linux: `an unattended installation ... needs --accept-licence` | `-y`, or no terminal, without `--accept-licence`. | Read the licence agreement, then add `--accept-licence`. |
| Linux: `<file> is missing: unpack the whole ... again`, `... is not the one of this release` | The `.tar.gz` file was not extracted completely, or a file changed. | Extract the `.tar.gz` file again into an empty folder. |
| The terminal does not find `sk-raft`. | There is no command `sk-raft`: the setups do not change the `PATH`. | Start the server with **sk-raft server** in the Start menu (Linux: the applications menu), or type the full name of the program of the version ([Server](server.md#start-the-server)). |
| pip: `could not create 'build\lib\skraft': Access is denied` | You install the client from a folder that you cannot write to, for example a copy in a folder of the system. | Run `scripts/create_environment` in your copy of the client ([Installation](installation.md#the-python-environment)). |
| pip: `Invalid requirement: 'api\\python'` and `File 'api\python' does not exist` | The terminal is not in your copy of the client. For example, it is in the subfolder `get_started`. | Go to your copy of the client (the folder that contains `api`) and run the command again. Or run `scripts/create_environment` there ([Installation](installation.md#the-python-environment)). |

## The server does not start

| Message | Cause | What to do |
| --- | --- | --- |
| No message: the server stops at once. In a terminal, the exit code is `-2147483644` (`0x80000004`). | The computer is a virtual machine. SK-RAFT does not run in a virtual machine ([Requirements](requirements.md)). | Install SK-RAFT on a physical computer. |
| `no SK-RAFT licence found: attach the SK-RAFT dongle or install the trial` | No dongle and no trial key on this computer. | Connect the dongle, or install the trial key. Start the server again. |
| `the dongle is not an SK-RAFT dongle` | The dongle belongs to another product. | Connect the SK-RAFT dongle. |
| `the dongle has no SK-RAFT licence` | The dongle holds no SK-RAFT licence. | Contact SolidKosmos. |
| `the computer clock was changed` | The date or time of the computer is wrong. | Set the correct date and time. If the error stays, contact SolidKosmos. |
| `the trial has expired` | The trial period is over. | Contact SolidKosmos. |
| `the trial key belongs to another computer`, `the dongle is locked to another computer` | The licence is bound to another computer. | Use the computer of the licence, or contact SolidKosmos. |
| `the dongle is shared over the network` | The dongle is connected to another computer. | Connect the dongle to the server computer. |
| `the licence check timed out, which may be a connectivity problem: ...` | The server checks the licence when a client attaches a board. The check of an online trial key needs the internet, and it did not end in time. | Check the internet connection of the server computer, then attach the board again. If the error stays, contact SolidKosmos (`info@solidkosmos.gr`). |
| `the SK-RAFT server is already running on this computer` (exit code `3`) | Another SK-RAFT server runs on this computer, for example the one that **sk-raft jupyter** started. Only one SK-RAFT server can run on a computer. | Use that server, or stop it first ([Server](server.md#stop-the-server)). |
| `an SK-RAFT server is already running at <address>` (exit code `3`) | An SK-RAFT server answers at that address, on a port from 3210 to 3249 of this computer. | Use that server, or stop it first. |
| `another SK-RAFT server is running at <address>: this server stopped.` (exit code `4`) | Another SK-RAFT server started on this computer while this server was running. | Use one server only: use the other server, or stop it and start this one again. |
| `the port <number> is not in the range of the SK-RAFT server: give -port from 3210 to 3249 (default 3210)` (exit code `2`) | The value of `-port` is not from 3210 to 3249. | Give a port from 3210 to 3249. |
| `failed to listen: ...` | Another program uses the port. | Stop the other program, or start the server with another port from 3210 to 3249: `-port <number>`. |
| `panic: logger: failed to initialize logger` | The server cannot write its log `skraft.log` in your user folder, `%LOCALAPPDATA%\SolidKosmos\sk-raft\logs` (Linux: `~/.local/share/SolidKosmos/sk-raft/logs`), for example because the folder or the log belongs to another user, or the drive is full ([Server](server.md#files-of-the-server)). | Make the folder writable for you (or remove the `skraft.log` of the other user), free space on the drive, then start the server again. |
| `TLS needs both -tls-cert and -tls-key` | Only one of the two options is given. | Give both options. |
| `failed to load TLS files: ...` | The server cannot read a TLS file. | Give the full path of each file ([Connection](connection.md#tls)). |

## A client cannot connect

| Message | Cause | What to do |
| --- | --- | --- |
| `failed to connect to all addresses ... Connection refused` (client) | The server does not run, or the address or port is wrong, or a firewall blocks the port. | Check the `Listening` line of the server header. The client must use the same port (in the examples: `SK_RAFT_SERVER_PORT`, [Connection](connection.md#network)). Open the port in the firewall. |
| `rejected client <address>, the server serves only one client and another client is connected` | Another client is connected. | Close the other client, then connect again. |
| The TLS handshake fails (client) | The client does not trust the server certificate, or the address is not in its `subjectAltName`, or the server does not accept the key of the client. | Make the TLS files again ([Connection](connection.md#tls)). Copy `server.crt` to the client and `client_public.pem` to the server. |

## The client cannot attach a board

| Message | Cause | What to do |
| --- | --- | --- |
| `no FPGA device with serial number <serial> found. Connected devices: ...` | The serial number is wrong. | Use a serial number from the list in the message. |
| `no active USB devices found`, `No devices available` | The server sees no JTAG cable. | Connect and power the board. Close the Vivado Hardware Manager and `hw_server`. On Linux, check that you are in the group `solidkosmos` (type `groups`); if not, log out and log in again, or ask an administrator to add you ([Requirements](requirements.md#jtag-cable)). |
| `failed to fetch the available USB devices` | The server could not list the JTAG cables, also after it closed its USB connection and tried again. Usually another program uses the FTDI chip of the board, for example the Vivado Hardware Manager or `hw_server`, or the USB connection of the board failed. | Close the other program, disconnect and connect the board, then list the devices again. If the error stays, restart the server. |
| `no active FPGA device. Please invoke FpgaConnect and FpgaSelectDevice, before further actions.` | The client sent a request before it attached a board. | Attach a board first. |

## Design files and programming

| Message | Cause | What to do |
| --- | --- | --- |
| `program: file <file> is not on the server. Upload the design first.` | The design was not uploaded to this server. | Upload the design, then program. |
| `program: file <file> on the server is different from the file of the design.` | The local file changed after the upload. | Upload the design again. |
| `program: the design has no bitstream` | The design has no `.bit` file. | Add the bitstream to the design. |
| `upload file: sha256 mismatch for <file>` | The file changed during the upload. | Upload the file again. |
| `failed to extract Frame Addresses from partial bitstream ... PERFRAMECRC` | The partial bitstream has no CRC per frame. | Add `set_property BITSTREAM.GENERAL.PERFRAMECRC YES [current_design]` to the XDC file and generate the partial bitstream again. |

## Injection

| Message | Cause | What to do |
| --- | --- | --- |
| `no bits of the requested memory to inject` | The design files that the injection needs (EBD or LL) were not loaded when the FPGA was programmed. | Upload the design with the EBD and LL files, and program the FPGA again. |
| `no flip-flops inside the components <names>` | No flip-flop net of the LL file is inside these components. | Check the component names against the net paths of the LL file. |
| `components select flip-flops only` | Components were given with a memory other than the flip-flops. | Inject into the flip-flops only. |
| `failed to parse PBLOCKs` | The design has no XDC file. | Upload the design with its XDC file. |
| `no mask frames available. Ensure that the MSD is loaded.` | The design has no MSD file. | Upload the design with its MSD file. |

## Licence limits

| Message | Cause | What to do |
| --- | --- | --- |
| `the SK-RAFT licence ends in <n> days` (warning) | The licence has an end date. | Renew the licence before the end date. |
| `this function is not in your SK-RAFT licence: contact info@solidkosmos.gr` | The licence does not include this function. The injection into the application memory (flip-flops, LUTRAM, BRAM) and the injection into pblocks are options of the full licence. The trial includes all functions. | Contact SolidKosmos to add the option to your licence. |

## Unexpected results

| Symptom | Cause | What to do |
| --- | --- | --- |
| The design fails right after programming, without an injection. | The design starts on an unstable clock. | Use a safe-startup clock ([Design rules](design-rules.md#use-a-safe-startup-clock-source)). |
| Flip-flop or LUTRAM values are wrong after an injection, also in other bits. | The clock ran during the injection. | Stop the clock during the injection ([Design rules](design-rules.md#stop-the-clock-during-application-memory-injection)). |
| A BRAM output is wrong after the clock starts again. | A readback, injection or revert of its frame left the `DO` port changed. | Add the BRAM hold register ([Design rules](design-rules.md#bram-injection-changes-the-bram-output)). |
| The failure rate grows during a campaign. | Faults of earlier injections stay in the FPGA. | Program the FPGA again between experiments. |

## Notebooks

| Message or symptom | Cause | What to do |
| --- | --- | --- |
| `the server serves only one client and another client is connected` | Another notebook or script holds the connection. | Run the last cell of that notebook, or select **Kernel > Shut Down Kernel** in it. Then run the cell again. |
| The server lists no board. | The board is off, its cable is not connected, or the Vivado Hardware Manager holds the cable. | Power the board, connect the cable, close the Hardware Manager, and run the cell again. |
| A design file is not found. | The prebuilt designs are not extracted. | Run `00_start_here` again. Its step 3 extracts them. |
| A cell runs too long. | | Click the stop button (**Interrupt the kernel**). Then run the last cell of the notebook to release the board. |

## Still not solved

Report the problem to SolidKosmos with the information listed in [Support](support.md#report-a-problem), by email to `info@solidkosmos.gr`.
