# Installation

SolidKosmos sends you a link to the installer for your operating system. The installer installs the server, activates your licence and copies this repository, with a ready Python environment, to your computer. Check the [Requirements](requirements.md) first.

## Installation packages

There are two installers for each operating system:

- **The full installer** contains SK-RAFT and its device databases (1.5 GB). Use it for the first installation on a computer, and when the device databases of a new version change. It replaces the device databases on the computer.
- **The update installer** contains SK-RAFT without the device databases (about 100 MB). It installs only on a computer that already has the device databases of its version, and it does not change them.

| System | File | Content |
| --- | --- | --- |
| Windows | `SK-RAFT-<version>-windows-x64.zip` | Full installer `SK-RAFT-<version>-Setup.exe` and `SK-RAFT_Manual.pdf` |
| Windows | `SK-RAFT-<version>-windows-x64-update.zip` | Update installer `SK-RAFT-<version>-Update-Setup.exe` and `SK-RAFT_Manual.pdf` |
| Linux | `SK-RAFT-<version>-linux-<arch>.tar.gz` | Full installer: `install.sh`, the files of SK-RAFT and `SK-RAFT_Manual.pdf` |
| Linux | `SK-RAFT-<version>-linux-<arch>-update.tar.gz` | Update installer, without the device databases |

`<arch>` is `x86_64` or `aarch64`.

## What the installer installs

- The server, its libraries, the Dinkey licence manager and `SK-RAFT_Manual.pdf`, in a folder for the version.
- The device databases, shared by all installed versions (full installer only).
- The GUI of SK-RAFT, which opens in your web browser.
- A copy of this repository (the SK-RAFT Client) in your Documents folder, or in a folder that you choose. It contains `.venv` with Python 3.13, the `skraft` client, JupyterLab and matplotlib, and the Python API reference, `sk-raft-api-reference.html` (the same as <https://solidkosmos.github.io/>). No internet is needed for this.
- Shortcuts in the Start menu (Linux: the applications menu): **sk-raft server**, **sk-raft jupyter** and **sk-raft gui**. They start the newest installed version.
- On Linux, the group `solidkosmos` and the udev rules that let its members open the FTDI JTAG cables.
- The licence agreement and a record of your acceptance.

The installer does not change the `PATH`. There is no `sk-raft` command in a terminal; use the shortcuts, or the full path of the program ([Server](server.md#start-the-server)).

Each version installs into its own folder, next to the other versions.

## Before you install

- You need administrator rights on Windows and `sudo` on Linux.
- Free disk space: about 1.6 GB for the full installer (Linux on x86-64: 1.7 GB) plus the same again for the extracted download, or about 200 MB for the update installer (Linux: 280 MB). The copy of the client needs about 360 MB (Linux: 450 MB). The installer shows the space required and available, and stops if there is not enough.
- Have your licence ready: an internet connection for the online trial key, or the USB dongle.
- Stop the SK-RAFT server if it runs. The installer asks you to.

## Install on Windows

1. Extract the zip file (right-click, **Extract All**).
2. Run `SK-RAFT-<version>-Setup.exe` and allow it to make changes.
3. On **Welcome**, click **Next**. Accept the licence agreement.
4. **Select Destination Location** shows the folder of this version, `C:\Program Files\SolidKosmos\sk-raft\bin\v<version>`. Keep it, or click **Browse...** to use another SK-RAFT folder. If SK-RAFT 1.0.3 or older is on the computer, the page also has the tick **Uninstall the older SK-RAFT <versions>**, selected by default. If the folder cannot be used, for example for lack of space, the page shows a red message.
5. Keep the Start menu folder, `SolidKosmos\SK-RAFT <version>`. Select **Create a desktop shortcut** if you want one.
6. Choose the folder for the copy of the client (default: your Documents folder). The installer does not overwrite your own files in it.
7. Check the summary and click **Install**. This takes about 1 minute.
8. Activate SK-RAFT ([Activate SK-RAFT](#activate-sk-raft)).
9. Click **Finish**. Keep the ticks to open the examples folder and the Python API reference. The manual is in the Start menu: **SK-RAFT Manual**.

If this version is already installed, the installer first asks whether to uninstall or reinstall it ([Update or install another version](#update-or-install-another-version)).

## Install on Linux

In a terminal in the folder of the download:

```bash
tar -xzf SK-RAFT-<version>-linux-x86_64.tar.gz
cd SK-RAFT-<version>-linux-x86_64
sudo ./install.sh
```

On an ARM computer, the file and the folder end in `aarch64` instead of `x86_64`.

The installer asks four questions:

1. **Licence agreement.** Press `Enter` to read it (`Space` for the next page), then type `yes`.
2. **Activation.** `1` for **Online activation** (the default), `2` for **Offline activation (needs USB dongle)** ([Activate SK-RAFT](#activate-sk-raft)).
3. **Folder for the copy of the client.** Press `Enter` for `~/SolidKosmos/sk-raft/v<version>/sk-raft-client`, or type another full path.
4. **Confirmation.** The installer shows a summary. Press `Enter` to install.

The installer also gives SK-RAFT access to the FTDI JTAG cables: it creates the group `solidkosmos`, adds you to it, and writes the udev rules `/etc/udev/rules.d/60-sk-raft-ftdi.rules`. **Log out and log in again** before you start the server, so that your membership of the group takes effect. To let another user use SK-RAFT, type `sudo usermod -aG solidkosmos <user>`.

```
Step 4 of 4: Install
--------------------
SK-RAFT <version> is ready to install:
  Folder:             /opt/SolidKosmos/sk-raft/bin/v<version>
  Space required:     1.7 GB
  Space available:    101.2 GB
  Device databases:   the ones of SK-RAFT <version>, in /opt/SolidKosmos/sk-raft/db
  Applications menu:  sk-raft server, sk-raft jupyter, sk-raft gui
  SK-RAFT Client:     /home/<user>/SolidKosmos/sk-raft/v<version>/sk-raft-client
  Python client:      Python 3.13.18, the client and JupyterLab in .venv
  Users of SK-RAFT:   the group solidkosmos (with <user>): it opens the FTDI boards
  Activation:         online (a trial key of this computer)

Press ENTER to install, or type no to stop:
```

At the end, the installer prints where everything is: the server, the manual, the client, the group, the udev rules and the uninstaller. You can start the server from any folder: it writes its files in your user folder ([Server](server.md#files-of-the-server)).

## Activate SK-RAFT

The server starts only with a licence on the computer ([Requirements](requirements.md#licence)). You activate SK-RAFT once per computer. If you installed SK-RAFT before and downloaded the trial key, you do not need a new one. When you update SK-RAFT or install another version, select **Offline activation (needs USB dongle)** (Linux: `2`): the existing activation stays.

| Activation | Windows | Linux | Internet | Data sent |
| --- | --- | --- | --- | --- |
| Online trial key | Keep **Online activation** (the default) and click **Next**. The installer downloads the key, and the last page confirms "The trial key is on this computer". If you see an error, click **Next** to try again. | Choose `1` (the default). After the installation, `DinkeyChange64` downloads the key. Check that it prints "The trial key is on this computer". | At activation and each time the server starts | The machine ID of the computer, to Microcosm Ltd (UK) |
| USB dongle | Select **Offline activation (needs USB dongle)**, then plug in the dongle. No driver is needed. | Choose `2`. The installer runs the Dinkey `inst` script, which adds the udev rules of the dongle. Then plug in the dongle (unplug and replug it if it was already in). | No | None |

To use the online trial key after the installation, for example when you chose offline activation and have no dongle yet, start **Activate SK-RAFT (DinkeyChange)** in the Start menu. On Linux, type the `DinkeyChange64` command that the installer prints at the end.

The page explains that online activation sends the machine ID of the computer to Microcosm, with a link to the privacy notice of SolidKosmos (<https://solidkosmos.gr/privacy-policy/>). To get a USB dongle that activates SK-RAFT offline, email `info@solidkosmos.gr`.

In an unattended installation, the default is offline activation (the USB dongle) on both systems; add `/LICENCE=trial` (Linux: `--licence trial`) for the online trial key ([Unattended installation](#unattended-installation)).

**From trial to full licence.** Plug the purchased dongle into the same computer and restart the server. You do not reinstall SK-RAFT.

## Installed files

| Item | Windows | Linux |
| --- | --- | --- |
| SK-RAFT, all versions | `C:\Program Files\SolidKosmos\sk-raft` | `/opt/SolidKosmos/sk-raft` |
| One version | `<SK-RAFT folder>\bin\v<version>` | `<SK-RAFT folder>/bin/v<version>` |
| Device databases, all versions | `<SK-RAFT folder>\db` | `<SK-RAFT folder>/db` |
| Copy of the client (default) | `Documents\SolidKosmos\sk-raft\v<version>\sk-raft-client` | `~/SolidKosmos/sk-raft/v<version>/sk-raft-client` |
| Python environment of the client | `.venv` in the copy of the client | `.venv` in the copy of the client |
| Python of the client (not on the `PATH`) | `<SK-RAFT folder>\bin\v<version>\python` | `<SK-RAFT folder>/bin/v<version>/python` |
| Log, cache, uploaded designs and temporary files of the server | [Server](server.md#files-of-the-server) | [Server](server.md#files-of-the-server) |
| Data of the GUI | `%LOCALAPPDATA%\SolidKosmos\sk-raft-gui` | `~/.local/share/sk-raft-gui` |

The folder of a version contains:

```
SolidKosmos\sk-raft\
├── db\                      device databases of all versions, and sk-raft-db.json
└── bin\
    └── v<version>\
        ├── sk-raft.exe      the server (Linux: sk-raft)
        ├── sk-raft-gui.exe  the GUI (Linux: sk-raft-gui)
        ├── libusb-1.0.dll, ftd2xx.dll, DinkeyChange.exe
        │                    libraries and the Dinkey tool (Linux: DinkeyChange64, inst, uninst)
        ├── SK-RAFT_Manual.pdf
        ├── <agreement>.rtf  the licence agreement (Linux: .txt)
        ├── python\          Python 3.13 of the client
        └── uninstall.exe    the uninstaller of this version (Linux: uninstall)
```

The folder also has files that the installer and uninstaller need, such as `install.ini`, `eula-acceptance.json` and the shortcut icons. Only the installer writes in the SK-RAFT folder.

**Start menu (Windows),** folder `SolidKosmos\SK-RAFT <version>` (the version that the shortcuts start): **sk-raft server**, **sk-raft jupyter** (the server and JupyterLab), **sk-raft gui** (the server and the GUI), **SK-RAFT Folder**, **SK-RAFT Manual**, **Licence Agreement** and **Activate SK-RAFT (DinkeyChange)**.
**Applications menu (Linux):** **sk-raft server**, **sk-raft jupyter**, **sk-raft gui**, the folder of the version, the manual and **Uninstall SK-RAFT <version>**.

## The Python environment

The installer creates a `.venv` in your client copy, with the `skraft` client, JupyterLab and matplotlib. To use it in a terminal, double-click `scripts\open_terminal.bat` (Linux: `sh scripts/open_terminal.sh` in the root folder of the client).

If you cloned the repository from GitHub, or if the installer could not create `.venv`, create it yourself. You need the internet and Python 3.9 or later:

| Script (in `scripts/`) | What it does |
| --- | --- |
| `create_environment.bat`, `.sh` | Creates `.venv` in the root folder and installs the client from `api/python` |
| `install_jupyter.bat`, `.sh` | Installs JupyterLab into `.venv` |
| `open_terminal.bat`, `.sh` | Opens a terminal with `.venv` active |

Without the scripts, in the root folder of the client:

```bash
python -m venv .venv
.venv\Scripts\python -m pip install api\python      # Linux: .venv/bin/python -m pip install api/python
.venv\Scripts\python -m pip install jupyterlab      # only for the notebooks
```

Notes:

- On Ubuntu and Debian, `create_environment.sh` needs the `python3-venv` package (`sudo apt install python3-venv`).
- If PowerShell refuses to run `.venv\Scripts\Activate.ps1` ("running scripts is disabled on this system"), run `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned` once. It needs no administrator rights. If a group policy blocks it, use Command Prompt, or call `.venv\Scripts\python` directly without activating.
- To work on the client itself without reinstalling after each change, install it with `pip install -e api/python`.
- For a computer without internet, see [`api/python/offline_bundle`](../api/python/offline_bundle/README.md).

## Update or install another version

Run the installer of the new version as above. Each version goes into its own folder, and all versions use the device databases in `<SK-RAFT folder>\db`. Your licence stays; select **Offline activation (needs USB dongle)** on the activation page (Linux: `2`).

- **Shortcuts.** The shortcuts start the newest installed version. Their Start menu folder, `SolidKosmos\SK-RAFT <version>`, shows which version that is. Installing an older version does not change them. To start another version, run its program by full path ([Server](server.md#start-the-server)).
- **Update installer.** It installs only if the computer has the device databases of its version. If not, use the full installer of that version.
- **Full installer.** It replaces the device databases with those of its version. It first writes the new databases next to the old ones, so the old ones stay if the installation stops. If the computer has databases of a newer version, the installer asks first. **No** keeps them; **Yes** replaces them, and the newer version may then fail until you reinstall it with its full installer. On Linux, type `no` at the last question to keep them.
- **Same version again.** The installer offers **Uninstall SK-RAFT <version>** (default) or **Reinstall SK-RAFT <version>** (update installer: **Update**). Reinstalling removes and rewrites the version files. Your copy of the client stays. On Linux, type `1` to uninstall or `2` to reinstall.

## Uninstall

Stop the server first ([Server](server.md#stop-the-server)). If the server of that version runs, the uninstaller asks you to stop it.

**Windows.** In **Settings > Apps > Installed apps**, select **SK-RAFT <version>** and **Uninstall**, or run the installer of that version and select **Uninstall**. The uninstaller shows the folder that it removes and two ticks, both off by default:

- **Remove the SK-RAFT Client of this version, with your files in it.** Shown only for a folder that the installer created. It removes the whole folder, including the files you added or changed.
- **Remove the device databases.** Shown only when other versions of SK-RAFT stay on the computer. The warning names them: without the device databases they do not work.

Select the ticks you want and click **Uninstall**.

**Linux.**

```
sudo /opt/SolidKosmos/sk-raft/bin/v<version>/uninstall
Uninstall SK-RAFT <version> from /opt/SolidKosmos/sk-raft/bin/v<version>?
Type yes to uninstall it, or press ENTER to stop: yes
...
Do you also want to remove the SK-RAFT Client (the examples) in:
  /home/<user>/SolidKosmos/sk-raft/v<version>/sk-raft-client
This REMOVES ALL THE FILES IN THIS FOLDER, also the files that you added
or changed.
Type yes to remove them, or press ENTER to keep them:
```

The uninstaller removes only that version: its folder, its shortcuts and its entry in the list of apps. Other versions and the licence stay. When you uninstall the newest version, the shortcuts start the newest version that remains. Uninstalling the last version also removes the device databases and the SK-RAFT folder. On Windows, it also removes the log, the cache and the temporary files of the server for your user; your uploaded designs stay. On Linux, the log, the cache and the designs stay in your user folder; delete them yourself if you no longer need them ([Server](server.md#files-of-the-server)).

## Unattended installation

With these options the installer asks no questions. By using them you accept the licence agreement (in the installer, and in `files/eula` of the Linux package). With the online trial key, you also accept that the installer sends the computer's machine ID to Microcosm.

**Windows** (terminal with administrator rights):

| Task | Command or option |
| --- | --- |
| Install | `SK-RAFT-<version>-Setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART` |
| Update | `SK-RAFT-<version>-Update-Setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART` |
| Online trial key | add `/LICENCE=trial` |
| Client in another folder | add `/EXAMPLESDIR="<folder>"` |
| SK-RAFT in another folder | add `/DIR="<folder>"` |
| Log of the installation | add `/LOG="<file>"` |
| Uninstall a version (the client stays) | `"<SK-RAFT folder>\bin\v<version>\uninstall.exe" /VERYSILENT /SUPPRESSMSGBOXES` |

**Linux** (in the extracted folder):

| Task | Command or option |
| --- | --- |
| Install | `sudo ./install.sh -y --accept-licence` |
| USB dongle (the default) | `--licence dongle`, or nothing |
| Online trial key | add `--licence trial` |
| Client in another folder | add `--examples-dir <folder>` |
| SK-RAFT in another folder | add `--dir <folder>` |
| No applications menu entries | add `--no-menu` |
| Uninstall a version | `sudo "<SK-RAFT folder>/bin/v<version>/uninstall" -y`, add `--remove-examples` to remove the client too |

**Exit codes:**

| Code | Meaning |
| --- | --- |
| `0` | Installed (uninstaller: removed). |
| `1` | Not installed: an error, or the answer was no (Linux). |
| `3` | Uninstaller: not removed completely (Linux). |
| `7` | Not installed, for example because of disk space. The log gives the reason. |
| `10` | Installed, but the online trial key was not downloaded. |
| `12` | Installed, but the device databases were not replaced. Stop the server and install again. |

Installation problems and their fixes are in [Troubleshooting](troubleshooting.md#installation-and-activation).

<!-- These pages describe the installer of sk-raft-installer branch installer-changes, commit 77d5a35 or later (Linux activation as on Windows, 31-day trial). -->
