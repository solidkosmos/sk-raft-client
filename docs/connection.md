# Connection

SK-RAFT has two links: the JTAG link between the server and the FPGA, and the network link between your script and the server.

## JTAG

The server accesses the FPGA through a USB JTAG interface with an FTDI chip and the FTDI D2XX driver ([Requirements](requirements.md#jtag-cable)).

**One program per cable.** Only one program can use a JTAG cable at a time. Close the Vivado Hardware Manager and `hw_server` before you attach a board. While SK-RAFT holds the board, Vivado cannot use it, until the client releases the board or the server stops.

**Several boards.** The server can see several boards at once. `client.get_devices()` lists the serial number and part number of each, and `client.attach(serial_number)` reserves one. The examples attach to the first board in the list, so connect only the target board when you run them.

**JTAG clock (TCK).** The default is 15 MHz. You can set it from 15 MHz down to 500 kHz after you attach the board:

```python
from skraft import JTAG_10_MHZ

dev.configure_jtag_frequency(JTAG_10_MHZ)
```

The FTDI can generate only 30 MHz / n, for an integer n. Any other value is rounded up to the next of these frequencies; for example, 7 MHz gives 7.5 MHz. The client has a constant for each, from `JTAG_15_MHZ` to `JTAG_500_KHZ`. Lower the frequency if the connection is not reliable, for example with a long cable. All JTAG operations then take longer.

**Latency timer.** `dev.configure_latency(ms)` sets the FTDI latency timer, from 0 to 255 ms. The FTDI sends the data it holds to the computer when the timer expires. The driver can refuse low values.

## Network

Your script connects to the address of the server computer and the port of the server, by default `127.0.0.1:3210` on the same computer. The examples set them at the top of each `main.py` in `SK_RAFT_SERVER_IP` and `SK_RAFT_SERVER_PORT`.

```python
from skraft import SkraftFpga

with SkraftFpga.connect(ip="127.0.0.1", port=3210) as client:
    print(client.version())
```

On connection, the client prints its own version and the version of the server, and warns if they are not compatible ([Support](support.md#versions-and-compatibility)).

- **One client at a time.** The server serves one client. Another client that connects in the meantime gets `the server serves only one client and another client is connected`. In JupyterLab, run the last cell of a notebook, or shut down its kernel, before you open the next one.
- **Attach and release.** A client reserves a board with `client.attach()`. The board stays reserved until the client releases it (the end of the `with` block) or disconnects.
- **Disconnect.** When the client disconnects, the server releases the board and ends the session. The next client can then connect.
- **Remote clients.** Open the port of the server in the firewall of the server computer, and use TLS.

## TLS

Without TLS options, client and server communicate in plain text. Use TLS whenever the connection crosses a network that other people use, for example at a radiation facility.

| Server options | Connection | Accepted clients |
| --- | --- | --- |
| none | Plain TCP | Any client |
| `-tls-cert`, `-tls-key` | TLS 1.2 or later | Any client that trusts the server certificate |
| `-tls-cert`, `-tls-key`, `-tls-public-key` | TLS 1.2 or later, with a client certificate | Only clients that hold the private key of the given public key |

Start the server with the full path of each file (Windows command prompt; on Linux, end the lines with `\` instead of `^`):

```
sk-raft -tls-cert C:\certs\server.crt ^
        -tls-key C:\certs\server.key ^
        -tls-public-key C:\certs\client_public.pem
```

Connect from the client:

```python
client = SkraftFpga.connect(ip="192.168.1.50", port=3210,
                            tls_server_cert="server.crt",                  # verify the server
                            tls_cert="client.crt", tls_key="client.key")  # only with -tls-public-key
```

The address that the client uses must be in the `subjectAltName` of the server certificate.

### Create the TLS files

Create each private key on the computer that uses it, and copy only the public files: `server.crt` to the client computer, `client_public.pem` to the server computer. Example with OpenSSL 1.1.1 or later and EC P-256 keys:

```bash
# On the server computer. Put the address that clients use in subjectAltName.
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out server.key
openssl req -new -x509 -key server.key -out server.crt -days 365 \
    -subj "/CN=sk-raft-server" -addext "subjectAltName=IP:192.168.1.50"

# On the client computer.
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out client.key
openssl req -new -x509 -key client.key -out client.crt -days 365 \
    -subj "/CN=sk-raft-client"
openssl pkey -in client.key -pubout -out client_public.pem
```

If the server cannot read a file, it stops with `failed to load TLS files`. If only one of `-tls-cert` and `-tls-key` is given, it stops with `TLS needs both -tls-cert and -tls-key`.

The example [`application_examples/tls_program`](../application_examples/tls_program/README.md) shows the complete procedure.
