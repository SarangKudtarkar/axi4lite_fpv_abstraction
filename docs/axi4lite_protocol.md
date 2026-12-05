# AXI4-Lite protocol, as verified here

| Channel | Master drives | Slave drives | Fire |
|---|---|---|---|
| AW | AWVALID, AWADDR | AWREADY | `aw_fire` |
| W | WVALID, WDATA, WSTRB | WREADY | `w_fire` |
| B | BREADY | BVALID, BRESP | `b_fire` |
| AR | ARVALID, ARADDR | ARREADY | `ar_fire` |
| R | RREADY | RVALID, RDATA, RRESP | `r_fire` |

Rules checked:
1. Once VALID is high it stays high, with stable payload, until the handshake.
2. A source must not wait for READY before raising VALID; READY may wait for VALID.
3. AW and W are independent: any order, or the same cycle.
4. BVALID only after both the AW and W handshakes; RVALID only after the AR handshake.
5. VALIDs are low during reset.
6. AXI4-Lite has no bursts, no IDs, and no EXOKAY. Responses: OKAY 00, SLVERR 10, DECERR 11.

```mermaid
sequenceDiagram
  participant M as Master
  participant S as Slave
  M->>S: W (data first is legal)
  M->>S: AW
  S-->>M: B (held until BREADY)
  M->>S: AR
  S-->>M: R (held until RREADY)
```

Design contract of this slave, stricter than AXI: single outstanding per direction; READY low in reset; response VALID one cycle after the last request handshake; SLVERR for word index >= NUM_REGS.
Not implemented: AWPROT/ARPROT.
