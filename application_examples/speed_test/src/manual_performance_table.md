|  | Basys 3 | PYNQ-Z2 | ZUBoard 1CG | TE0841 |
| --- | --- | --- | --- | --- |
| Part | XC7A35T | XC7Z020 | XCZU1CG | XCKU040 |
| **The boards, the design, list and attach** | | | | |
| Measured | 18/11/2026, 12:22 UTC | 18/11/2026, 12:29 UTC | 03/12/2026, 14:46 UTC | 18/11/2026, 13:14 UTC |
| Server | 1.0.3 | 1.0.3 | 1.0.12 | 1.0.3 |
| LUTs / flip-flops of the design | 16 / 55 | 16 / 55 | 16 / 55 | 16 / 55 |
| Bitstream | 2.19 MB | 4.05 MB | 2.98 MB | 15.88 MB |
| CRAM frames × words | 5,568 × 101 | 10,262 × 101 | 7,997 × 93 | 32,592 × 123 |
| CRAM bits | 17,995,776 | 33,166,784 | 23,159,232 | 128,282,112 |
| Essential bits | 18,563 | 18,893 | 33,934 | 71,970 |
| Flip-flop bits | 55 | 55 | 55 | 55 |
| Memory of the server (RSS) after programming | 172.5 MB | 242.9 MB | 236.6 MB | 1,191.2 MB |
| List the boards, or attach: the first time (it makes the cache file) | 4,334 ms | 8,787 ms | 7,614 ms | 26,749 ms |
| List the boards, or attach: the next times | 112 ms | 153 ms | 125 ms | 458 ms |
| Size of the cache file | 38,817 bytes | 75,855 bytes | 57,234 bytes | 227,187 bytes |
| **The other operations (medians)** | | | | |
| Upload the design (bit, EBD, LL) | 107 ms | 202 ms | 141 ms (with the XDC file) | 715 ms (with the XDC file) |
| Program the FPGA | 6.35 s | 4.05 s | 2.03 s | 10.53 s |
| Read 1 frame (readback_range) | 1.16 ms | 1.29 ms | 1.22 ms | 1.44 ms |
| Read 100 frames, in one call | 26.3 ms | 26.4 ms | 24.7 ms | 34.7 ms |
| Write 1 frame (write_frame) | 0.86 ms | 0.94 ms | 0.96 ms | 0.95 ms |
| Full readback (readback) | 1.67 s | 3.15 s | 2.23 s | 12.67 s |
| Flip one CRAM bit (inject_at) | 1.69 ms | 1.91 ms | 1.88 ms | 1.94 ms |
| Random injection, essential bits | 1.70 ms | 1.88 ms | 1.94 ms | 1.81 ms |
| Flip one flip-flop bit (inject_at) | 3.60 ms | 3.83 ms | 8.05 ms | 8.73 ms |
| Random injection, flip-flops | 3.58 ms | 3.83 ms | 8.16 ms | 8.30 ms |
| Flip one BRAM bit (inject_at) | - | - | 6.16 ms (1) | - |
| Random injection, BRAM | - | - | 6.35 ms (1) | - |

(1) Design brams_top (one RAMB36, 95 LUTs, 235 flip-flops, 36,864 BRAM bits): targeted_top has no BRAM. Server 1.0.12, 03/12/2026.
