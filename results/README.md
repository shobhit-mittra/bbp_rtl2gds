# results

Latest run (v1.1): all 78 LibreLane steps, 30 ns clock, 9 PVT corners. The layout images are from v1.0, the only difference is the via3 at the SRAM corner. Summary numbers are in the [top README](../README.md#results).

## Layout

![layout](images/layout.png)

Final routed layout in the OpenROAD GUI. The SRAM is the block in the bottom left.

## Floorplan and PDN

![floorplan](images/floorplan_pdn.png)

Pre placement. SRAM is located at coordinates [10, 10] rotated (S), this is equivivalent to R180 rotation configuration in industrial EDA notation. Power mesh is created using [power script](flow/pdn_cfg.tcl) which was edited for this design. Notice that the power stripes terminate at the edge of the SRAM, except for the top most layer (met5 - horizontal cyan stripes).

## SRAM power connection

The image below shows the right edge of the SRAM and a portion of it's power ring geometries:  met4 (vertical red stripes), via4 (redish pink via cuts).
![via4 onto the sram ring](images/pdn_macro_via4.png)

The core met5 (vertical cyan) stripes cross the SRAM's vertical met4 rings and a via4 connects them. This is how the macro gets power. The solid fill over the macro is its LEF obstruction, not real metal.
![via4 onto the sram ring](images/pdn_macro_via4_met5_crossing.png)

Top right corner of the SRAM in v1.0, via3 only. These came from a met3/met4 connect rule that only landed on the SRAM's own ring corners, and caused 6 KLayout DRC errors. Removed in v1.1, see [notes/04_pdn.md](../notes/04_pdn.md).

![via3 at the sram ring corner](images/pdn_macro_corner_via3.png)

## Clock tree

![clock tree](images/clock_tree.png)

Clock nets only, after CTS and routing.

## Reports

- [sta_postpnr_summary.rpt](reports/sta_postpnr_summary.rpt) : setup, hold, slew and cap per corner after RC extraction
- [metrics.json](reports/metrics.json) : final LibreLane metrics
- [klayout_drc.lyrdb](reports/klayout_drc.lyrdb) : the 3 open KLayout DRC errors, opens in the KLayout marker browser
