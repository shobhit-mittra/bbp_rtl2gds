# 02 : sram macro

`store_QAM_results` became `sky130_sram_4kbyte_1rw1r_32x1024_8` from the OpenRAM sky130 macros: 1024 words x 32 bit, one read/write port and one read port. After the swap the whole design has 6,826 flops.

Each tool needs its own view of the macro:

| View | Used by | Gives |
|---|---|---|
| blackbox `.v` | Yosys | ports only, so it is not synthesised |
| `.lib` | OpenSTA / OpenROAD | timing arcs |
| `.lef` | OpenROAD | outline, pins, obstructions |
| `.gds` | Magic / KLayout | the real layout, merged at streamout |

RTL side: four 8 bit I/Q values are packed into one 32 bit word, and the top FSM got two states (`TRAN_READ_ISSUE`, `TRAN_READ_LATCH`) because the SRAM read takes a clock cycle where the register array read was combinational.

Problems with the macro views:
- the LEF said `DATABASE MICRONS 2000`, sky130 expects 1000, which silently scales placement by 2x
- if the `.lib` is not loaded in OpenROAD, the macro input pins drop out of fanout counts
- only a TT 1.8V 25C liberty exists, so all 9 corners time the SRAM at TT
- the LEF has no antenna info for its pins (61 inputs, 64 outputs)

![sram lef warnings](logs/02_sram_lef_antenna.png)

<!--
WRITE:
- why 32x1024 and not 4096x8 (the first plan)
- the read latency: draw the old vs new read timing in 2-3 lines
- how you caught the DATABASE MICRONS bug (what looked wrong)
- what TT-only timing means for the ss/ff results, and what you'd do about it (OpenRAM characterisation?)
-->
