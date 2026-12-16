# results

Final run (v1.1): all 78 LibreLane steps, 30 ns clock, 9 PVT corners. The layout images are from v1.0, the only difference is the via3 at the SRAM corner. Summary numbers are in the [top README](../README.md#results).

## Layout

![layout](images/layout.png)

Final routed layout in the OpenROAD GUI. The SRAM is the block in the bottom left.

## Floorplan and PDN

![floorplan](images/floorplan_pdn.png)

Before placement. SRAM at [10, 10] rotated (S), rows cut around it, PDN over the core.

## SRAM power connection

![via4 onto the sram ring](images/pdn_macro_via4.png)

Right edge of the SRAM, met4, via4 and met5. The core met5 straps cross the SRAM's vertical met4 rings and a via4 connects them. This is how the macro gets power. The solid fill over the macro is its LEF obstruction, not real metal.

![via3 at the sram ring corner](images/pdn_macro_corner_via3.png)

Top right corner of the SRAM in v1.0, via3 only. These came from a met3/met4 connect rule that only landed on the SRAM's own ring corners, and caused 6 KLayout DRC errors. Removed in v1.1, see [notes/04_pdn.md](../notes/04_pdn.md).

## Clock tree

![clock tree](images/clock_tree.png)

Clock nets only, after CTS and routing.

## Reports

- [sta_postpnr_summary.rpt](reports/sta_postpnr_summary.rpt) : setup, hold, slew and cap per corner after RC extraction
- [metrics.json](reports/metrics.json) : final LibreLane metrics
- [klayout_drc.lyrdb](reports/klayout_drc.lyrdb) : the 3 open KLayout DRC errors, opens in the KLayout marker browser
