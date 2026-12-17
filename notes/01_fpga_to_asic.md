# 01 : fpga to asic

## Brief Context

The ideation and conception of this project started with taking the RTL files developed by me during my first semester's lab : `HDL Chip Design Laboratory` at TUM. The goal was to get hands-on experience on Physical Design without the hassle of licensed tools. However, it was soon evident that transferring the RTL files, which were designed for FPGA implementation, to an ASIC flow wasn't as straightforward as it initially looked.

## Parametrization and Scaling issue

Before even implementing the changes to the RTL files to adapt them for the ASIC flow, choosing the design parameters came first to me. Some context for the two key design parameters : 

- `NUM_DATA` : a positive integer that denotes the number of 'symbols' the baseband processor can process at once.
- `CHAR_SPACE` : a positive integer (greater than 2) that represents the possible range of values a 'symbol' can take. Example : `CHAR_SPACE = 5` implies a symbol may take the values : 0,1,2,3,4 (5 unique values).

Rest of the parameters are derived using these two parameters. The lab design ran on FPGA with `NUM_DATA=15`, `CHAR_SPACE=5` which are small values. For the ASIC flow, I initially tried : `NUM_DATA=128` `CHAR_SPACE=32` which didn't converge as the first full parameter synthesis never finished: killed by system suspend at ~25 min, then at ~43 min twice more, on an 8.9 GB VM.

I realised the issue could be a scaling issue, in the sense that there existed a register declaration somewhere in the top level RTL that blows out of proportion due to the new parameter values of `NUM_SPACE` and `CHAR_SPACE`. The eventual reason was a result buffer in the top level that stored the QAM results before providing it to the transmitter (TX) module. The size of the reg declaration relied on the following paramterised value calculation: `[NUM_SPACE*(CHAR_SPACE-1) + 4:0][7:0]reg store_QAM_results` which equates to (128 x 31) + 4 = 3972 entries of 8 bit, so 31,776 flip flops. On the FPGA this is handled by inferring the register file to BRAM (block RAMs). However, in ASIC these are realsied in the form of synthesied memory or synthesized flip flops which was the main cause for the synthesis failure.

A reduced run (`NUM_DATA=16`, `CHAR_SPACE=8`) finished in under a minute: 11,148 cells, 143,095 um2. However, scaling that up gave ~33k flops and ~790k um2 at full size. This sclaing issue gave the motivation to utilse an SRAM macro and hence this is what pushed the SRAM swap in [02](02_sram_macro.md).

Other things the FPGA version got for free:
- the FIFO was Xilinx IP, replaced by a plain synchronous FIFO I wrote for this (`generic_fifo.sv`, 1024 x 1 bit)
- the UART baud count was hardcoded for 100 MHz, now derived from `CLK_FREQ`
- Synopsys style SDC lines (`group_path`) that OpenSTA rejects

And LibreLane v3 renamed config variables from OpenLane 2 (`SDC_FILE -> FALLBACK_SDC`, `SYNTH_MAX_FANOUT -> MAX_FANOUT_CONSTRAINT`, `PL_TARGET_DENSITY -> PL_TARGET_DENSITY_PCT`). Two old keys, `PL_MACRO_HALO` and `DESIGN_IS_CORE`, were silently ignored: no error, they just never show up in `resolved.json`.

