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

#### B.1) Brief Background Knowledge
During this SRAM swap, I had a discussion session with Claude to review the changes and I discovered that just the instansiation change in the top level `top.sv` to call the SRAM's .v model is not enough. Due to the logical behaviour alteration (going from a flip-flop register to a SRAM macro), it neccesitated a change in the FSM state as well. This is because the SRAM has a one cycle read/write latency. 

When we present an address, the decoder has to assert exactly one wordline out of 1024. That wordline propagates through the decoder tree which built from NAND/NOR gates and several levels deep. Once the wordline is stable, the bitlines start to develop a differential voltage. A sense amplifier detects that differential and latches the output. That's the brief functionality of an SRAM. However it is important to note that all of this happens within one clock period, but the data is only valid at the end of that cycle, not in the beginning. So if an address is presented on cycle N, the valid data is read on cycle N+1. The decoder -> bitline -> sense amp chain sets how long after the clock edge dout becomes valid. The extra cycle is there because it's a synchronous SRAM as it latches addr/csb/web on the clock edge, and only then does the array access start.

#### B.2) FSM Change 
In comparison to a register, a flip-flop's output is combinationally available immediately after the rising edge. store_QAM_results[addr] in the lab's original `top.sv` RTL read instantly. This was the reason why the FSM could present an address and use the data in the same state. With the SRAM swap that is not possible.

Hence, with the sram the FSM change was required. The original TRAN_1 state in the `top.sv`:

```verilog
// present address -> read data -> give to UART TX, all in one state
data_byte_in <= store_QAM_results[send_data_counter_result];
send_now_tx <= 1'b1;
```
With SRAM this task was split into two states:

- `TRAN_READ_ISSUE`: put send_data_counter_result on the SRAM address bus, do nothing else
- `TRAN_READ_LATCH`: dout is now valid, latch it into data_byte_in, assert send_now_tx signal

#### B.3) Why bother going for SRAM 
During this swap I could feel that this is rather cumbersome in terms of finding the correct views for the SRAM from GitHub and doing these RTL changes to accomodate for the SRAM read latency while making sure the rest of the FSM behaves logically the same. I wondered if there are better reasons for utilising a SRAM macro beyond the benefit of scalability and realised why SRAM is so much better for physical implementation. Since, every flip-flop needs its own clock wire, we can think of each flop as a clock sink. CTS (Clock Tree Synthesis) must guarantee the clock arrives at every one of those 32,000 sinks within picoseconds of each other, that's the target of CTS - minimising clock skew. The tool builds a balanced clock tree of buffers to achieve this, which itself consumes significant routing resources and power. An SRAM macro handles its own internal clock distribution, which means from the outside it looks like a singular clock pin (one clock sink vs 32k sinks). This means the CTS problem shrinks dramatically.

In conclusion, RTL side: four 8 bit I/Q values are packed into one 32 bit word, and the top FSM got two states (`TRAN_READ_ISSUE`, `TRAN_READ_LATCH`) because the SRAM read takes a clock cycle where the register array read was combinational.

### C) Problems with the macro views:
- the LEF said `DATABASE MICRONS 2000`, sky130 expects 1000. The result was OpenROAD refused the LEF (ODB-0205, then ODB-0292 LEF data discarded), and step 11 then reported "No macros found. The LEF in flow/macros was edited (header changed to 1000).
- if the `.lib` is not loaded in OpenROAD, the macro input pins drop out of fanout counts
- only a TT 1.8V 25C liberty exists, so all 9 corners time the SRAM at TT
- the LEF has no antenna info for its pins (61 inputs, 64 outputs)

![sram lef warnings](logs/02_sram_lef_antenna.png)

These issues related to missing library corners, mismatch of DBU (database unit) in .LEF and missing antenna info can all be resolved by doing my own characterisation and utilising `OpenRAM` to create the SRAM macro instead of importing older/depreciated sram files from GitHub. This is a learning for future projects.
