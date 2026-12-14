# SK-RAFT application examples

Examples of SK-RAFT for specific use cases. Each folder has a README with the requirements and the steps to build and run it.

| Example | Use it to |
| --- | --- |
| [`readback_scrubbing`](readback_scrubbing/README.md) | Correct CRAM upsets from the test computer in radiation experiments, with no internal scrubber (for example the SEM IP or ICAP logic) in the design. The script logs the frame, word and bit of each upset, and classifies the upsets as SBU, MBU or MCU events. You can change it, for example to check only the frames of one pblock. |
| [`sem_design_test`](sem_design_test/README.md) | Check a design with the SEM IP before a radiation test: inject known upsets while the SEM is idle, and check that the SEM detects, corrects and reports each one, with the word and bit of the upset (Basys 3, TE0841). |
| [`speed_test`](speed_test/README.md) | Measure how long the main SK-RAFT calls take, as the client sees them: readback, frame write and bit-flip injection, through the `skraft` API and directly through the gRPC stub. `multi_board.py` runs the same calls on several boards (Basys 3, PYNQ-Z2, ZUBoard 1CG, TE0841) and compares them. |
| [`tls_program`](tls_program/README.md) | Use SK-RAFT when the server is on a network that other people also use, for example at a radiation facility. TLS encrypts the connection, and the server accepts only the clients whose public keys you gave it. |
| [`xadc_alarm`](xadc_alarm/README.md) | Set the temperature alarm of the FPGA from the test script and read its state, with no XADC in the design. For example, set an upper limit, and stop a campaign or a beam run when the alarm goes on. |
| [`xadc_monitor`](xadc_monitor/README.md) | Record the die temperature and the supply voltages of the FPGA during a campaign or a beam run, with no XADC in the design and no extra wiring. The minimum and maximum values show the extremes since power-up or the last XADC reset. |
