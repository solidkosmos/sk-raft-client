# Support

Contact SolidKosmos at `info@solidkosmos.gr`. To report a bug in the client or the examples, you can also open an issue in this repository on GitHub.

## Report a problem

Before you report, check [Troubleshooting](troubleshooting.md) and [Known issues](../KNOWN_ISSUES.md). Many unexpected injection results come from a design that does not follow the [Design rules](design-rules.md).

Send:

- the `Server` line of the server [header](server.md#header): version, build and build time,
- the log, `skraft.log` ([Server](server.md#files-of-the-server)),
- for an installation problem: on Windows, the installer log `%TEMP%\Setup Log <date> #<number>.txt`; on Linux, the text of the terminal,
- the steps or the script that cause the problem, and the design files if you can share them.

## Versions and compatibility

The server and the client have the same version number, `MAJOR.MINOR.PATCH`, for example `1.0.13-beta.2`. Use a client and a server of the same version. A client and a server with the same `MAJOR.MINOR` also work together; the patch number and pre-release labels such as `-beta.2` do not matter.

| Version of | How to check |
| --- | --- |
| Client | `pip show skraft`, or `skraft.__version__` in a script |
| Server | `sk-raft -v`, `client.version()` in a script, or the [header](server.md#header) |

When the client connects, it prints both versions and warns if their `MAJOR.MINOR` differ. The installer always copies the client of its own version, and the GitHub repository has a tag for each version.

A newer client that calls a function the server does not have gets the gRPC status `UNIMPLEMENTED`.

The changes of each version are in [`CHANGELOG.md`](../CHANGELOG.md). To install a newer version, refer to [Installation](installation.md#update-or-install-another-version).

## Licences

The licences of the client, the server and the third-party files are listed in the [README](../README.md#license).
