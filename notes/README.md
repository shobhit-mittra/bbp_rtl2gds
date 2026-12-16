# notes

Stage by stage notes on the implementation: what I ran into at each stage, what it turned out to be, and what I took away from it. Numbers are from the final run unless a note says otherwise.

| Note | Stage |
|---|---|
| [01_fpga_to_asic.md](01_fpga_to_asic.md) | porting the lab design, first synthesis |
| [02_sram_macro.md](02_sram_macro.md) | swapping the register array for an SRAM macro |
| [03_floorplan.md](03_floorplan.md) | die size, macro placement, congestion |
| [04_pdn.md](04_pdn.md) | getting the macro onto the power grid |
| [05_constraints.md](05_constraints.md) | SDCs, reset synchroniser, derate |
| [06_timing_closure.md](06_timing_closure.md) | from -17.7 ns to closing at 30 ns |
| [07_signoff.md](07_signoff.md) | LVS, DRC, antenna, what is still open |

## Timeline

| When | Where the design was |
|---|---|
| Apr 2026 | synthesis, SRAM swap, floorplan, PDN, placement |
| Aug 2026 | stepped back, re-read every report, found the constraint and fanout problems |
| Sep 2026 | rewrote the SDCs, CTS through signoff, 5 full runs, closed at 30 ns (v1.0) |
| Dec 2026 | located every DRC marker, removed my own PDN rule that caused 6 of them (v1.1) |

<!--
WRITE (your words, 4-6 lines): "if I did it again"
- what would you check at step 12 (pre-PnR STA) that you only checked months later?
- what would the day-one SDC have contained?
- one thing about reading logs/reports you do differently now
-->
