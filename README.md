# BBP : RTL to GDS on sky130

This repository is my RTL to GDS implementation of a small baseband processor (BBP) on the SkyWater sky130A PDK, using the open source LibreLane flow. The design comes from the HDL Chip Design Lab at TUM, where it ran on an FPGA. I ported it to ASIC and took it through the full flow on my own, to get hands on with physical design end to end on an open PDK.

![layout](results/images/layout.png)

## Design

`UART RX -> Huffman encoder -> FIFO -> convolutional encoder -> 16-QAM -> SRAM -> UART TX`

Characters come in over UART (9600 baud), get Huffman compressed, convolutionally encoded (rate 1/2, K=3), mapped to 16-QAM I/Q values and stored in a 4 KB SRAM macro before being sent back out over UART.

The RTL is from the lab. The assignment solutions are my own, but the lab still uses the same assignments each semester, so on my lab supervisor's request the RTL is not published here, neither templates nor solutions. What I changed in it for ASIC (SRAM swap, a generic FIFO in place of the Xilinx IP, the baud divider, reset and UART input synchronisers) is described in [notes](notes).

## Results (v1.1)

| | |
|---|---|
| Clock | 30 ns (33.3 MHz) |
| Worst setup slack, 9 corners | +0.45 ns (max_ss_100C_1v60) |
| Worst hold slack, 9 corners | +0.24 ns |
| LVS | clean |
| Detailed routing DRC | 0 |
| KLayout DRC | 3 (was 9 in v1.0) |
| Antenna | 1 net |
| Die | 1618 x 1629 um (2.64 mm2) |
| Logic cells | 34,235 (+ 20,215 repair buffers, 1,662 clock buffers/inverters, 29,891 taps, 1,056 antenna diodes) |
| Macro | 1 x 4 KB SRAM |
| Routed wirelength | 3.33 m |
| Power | 22.5 mW (nom tt, no activity file) |
| Worst IR drop (tt) | 0.26 mV |

Images and reports are in [results](results). The final GDS of each version is attached to its release.

## Repository structure

- [flow](flow) : LibreLane config, SDCs, PDN config and SRAM views, i.e. everything the flow reads
- [scripts](scripts) : Scripts that served as utilities to improve efficiency and improve design decision making 
- [results](results) : final reports and layout images
- [notes](notes) : stage by stage notes, the problems I hit and what I learned from them

## Brief overview of key activities

- Replaced a 3972 x 8 bit register array (~32k flops on ASIC, a BRAM on the FPGA) with the sky130 OpenRAM 4 KB SRAM macro.
- Placed the SRAM from its pin census, and wrote the PDN config that connects it to the core grid.
- Wrote my own implementation and signoff SDCs, including a reset synchroniser that exposed a 3,657 fanout reset net the old constraints never timed.
- Closed timing at all 9 corners at 30 ns. 20 ns did not close at ss: once the fanout problems were fixed, the limit was a ~70 stage comparator chain in the Huffman sorter, almost all cell delay. Pipelining the sorter is the proper fix, see [notes/06_timing_closure.md](notes/06_timing_closure.md).
- Located all DRC markers and fixed 6 of the 9 KLayout errors, which came from an unneeded PDN rule of my own ([notes/07_signoff.md](notes/07_signoff.md)).

## Open items

> [!IMPORTANT]
> - 3 KLayout DRC errors (1x m2.2, 2x m3.2), just outside the SRAM's bottom left edges.
> - 1 antenna net, appeared in v1.1 after the PDN change moved routing slightly.
> - 230 max slew violations at max_ss (14 at the other corners), 34 max cap.
> - The SRAM only comes with a TT 1.8V 25C liberty, so that file is used for all 9 corners and the SRAM paths are not corner accurate.
> - Magic DRC (1,571) and the Magic vs KLayout XOR. The Magic errors are not real layout problems as far as I can tell: 1,539 nwell.4 across every core row and 32 met4.4a on unconnected SRAM pins, both from running Magic on the DEF/LEF view. I treat KLayout DRC as signoff.

## Tools

sky130A PDK (via Ciel), LibreLane v3.0.1 (OpenROAD, Yosys, OpenSTA, Magic, KLayout, Netgen). SRAM macro from [VLSIDA/sky130_sram_macros](https://github.com/VLSIDA/sky130_sram_macros).

> [!NOTE]
> The FPGA to ASIC changes in the RTL and parts of the TCL were written with LLM assistance under my direction. The physical design decisions, constraints and debugging are my own.
