# 02 : sram macro

## Switch to SRAM 
The top level RTL was provided by the `HDL Chip Design` lab itself in the form of : `top.sv`. It essentially instantiated all the leaf modules and had the necessary glue logic for it to properly integrate the leaf modules. `top.sv` had this quirk where it instantiated a `reg` declaration that stored QAM results before providing it to the `UART TX` module. The issue came due to the scaling being terrible for ASIC (as discussed in [01](01_fpga_to_asic.md) notes).

The size was chosen in accordance to the approximate synthesized flops that would have formed due to : `reg [3972][8] store_QAM_results` which equated to round about 4 KB. Hence, `store_QAM_results` became `sky130_sram_4kbyte_1rw1r_32x1024_8` from the OpenRAM sky130 macros: 1024 words x 32 bit, one read/write port and one read port. After the swap the whole design has 6,826 flops.

## Nuances and Challenges 

### A) Macro views
I realised that to instantiate a macro in an ASIC flow, there are several views that one must be aware of. These are typically : 

- Timing View : Liberty or .lib that contains the timing arcs and characteristics (logic, power) of the macro
  
-  Abstract View : Library Exchange Format (LEF) or .lef that provides an abstraction of the macro; abstracts away internal cell details, showing only boundaries, pin locations, and metal blockages for Place & Route tool.

-  Design/Layout View : Graphic Data System (GDS) or .gds contains the complete and detailed geometric polygon data across all layers needed for DRC/LVS signoff and foundry tape-out.

- Verilog Model : .v file which provides an abstracted black box for the synthesis tool to use without actually synthesising the internals as transistors.

Interestingly, each of these files map to a tool in the design flow as each tool needs its own view of the macro:

| View | Used by | Gives |
|---|---|---|
| blackbox `.v` | Yosys | ports only, so it is not synthesised |
| `.lib` | OpenSTA / OpenROAD | timing arcs |
| `.lef` | OpenROAD | outline, pins, obstructions |
| `.gds` | Magic / KLayout | the real layout, merged at streamout |

### B) Changes in read/write latency 
RTL side: four 8 bit I/Q values are packed into one 32 bit word, and the top FSM got two states (`TRAN_READ_ISSUE`, `TRAN_READ_LATCH`) because the SRAM read takes a clock cycle where the register array read was combinational.

### C) Problems with the macro views:
- the LEF said `DATABASE MICRONS 2000`, sky130 expects 1000, which silently scales placement by 2x
- if the `.lib` is not loaded in OpenROAD, the macro input pins drop out of fanout counts
- only a TT 1.8V 25C liberty exists, so all 9 corners time the SRAM at TT
- the LEF has no antenna info for its pins (61 inputs, 64 outputs)

![sram lef warnings](logs/02_sram_lef_antenna.png)
