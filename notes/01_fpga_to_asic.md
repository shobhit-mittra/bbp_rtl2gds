# 01 : fpga to asic

The lab design ran on an FPGA with `NUM_DATA=128`, `CHAR_SPACE=32`. The first full parameter synthesis never finished: killed by system suspend at ~25 min, then at ~43 min twice more, on an 8.9 GB VM.

The reason was one result buffer in the top level: (128 x 31) + 4 = 3972 entries of 8 bit, so 31,776 flip flops. On the FPGA that is a BRAM.

A reduced run (`NUM_DATA=16`, `CHAR_SPACE=8`) finished in under a minute: 11,148 cells, 143,095 um2. Scaling that up gave ~33k flops and ~790k um2 at full size. That is what pushed the SRAM swap in [02](02_sram_macro.md).

Other things the FPGA version got for free:
- the FIFO was Xilinx IP, replaced by a plain synchronous FIFO I wrote for this (`generic_fifo.sv`, 1024 x 1 bit)
- the UART baud count was hardcoded for 100 MHz, now derived from `CLK_FREQ`
- Synopsys style SDC lines (`group_path`) that OpenSTA rejects

And LibreLane v3 renamed config variables from OpenLane 2 (`SDC_FILE -> FALLBACK_SDC`, `SYNTH_MAX_FANOUT -> MAX_FANOUT_CONSTRAINT`, `PL_TARGET_DENSITY -> PL_TARGET_DENSITY_PCT`). Two old keys, `PL_MACRO_HALO` and `DESIGN_IS_CORE`, were silently ignored: no error, they just never show up in `resolved.json`.

<!--
WRITE:
- why an FPGA hides this: what BRAM inference is, and why the same RTL becomes flops in an ASIC flow
- why the reduced-parameter run was a valid way to estimate the full design
- how you found the dead config keys (resolved.json), and why "no error" is the dangerous part
- if you port another FPGA design: first 3 things you'd grep the RTL for
-->
