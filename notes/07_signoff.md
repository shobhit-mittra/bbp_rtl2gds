# 07 : signoff

| Check | v1.0 | v1.1 |
|---|---|---|
| Setup / hold, 9 corners | clean, +0.48 / +0.24 ns | clean, +0.45 / +0.24 ns |
| LVS | 0 | 0 |
| Detailed routing DRC | 0 | 0 |
| Antenna | 0 nets | 1 net |
| KLayout DRC | 9 | 3 |
| Magic DRC | 1,571 | 1,571 |
| Magic vs KLayout XOR | 8,020,445 | 8,020,755 |
| Max slew @ max_ss | 482 | 230 |
| Max cap | 33 | 34 |

![drc v1.0 vs v1.1](logs/07_drc_v10_v11.png)

I binned every DRC marker by where it sits relative to the SRAM (footprint [10, 10] to [699.9, 676.1]) with a small script.

## KLayout

| Rule | v1.0 | v1.1 | Where |
|---|---|---|---|
| via3.1, via3.1_a | 2, 4 | 0 | SRAM top right corner, one spot per power ring |
| m2.2, m3.2 | 1, 1 | 1, 1 | ~3.5 um left of the SRAM, y ~ 28 |
| m3.2 | 1 | 1 | ~4.4 um below the SRAM, x 96 to 700 |

The via3 ones were the corner vias from [04](04_pdn.md): pdngen's via3 landed on top of the SRAM's own corner via, slightly offset, and the two merged into one staircase shaped via. Removing the rule removed all six.

![via3 marker, v1.0](logs/07_klayout_via3_marker.png)

These via3 errors lie at the edge inside the sram macro where it's internal power rings meet. A zoomed out view is provided as under : 
![via3 marker, v1.0](logs/07_klayout_via3_marker_location_inside_macro_zoomed_out.png)

The router finished with 0 DRC in both runs because it only knows the tech LEF rules. pdngen vias and macro internals are not its business, KLayout runs the full deck on the merged GDS.

## Magic: 1,571, none inside the SRAM

| Rule | Count | Where |
|---|---|---|
| nwell.4 | 1,539 | every core row, regular strips |
| met4.4a | 32 | 0.38 x 0.38 um squares on the SRAM's bottom edge |

![magic drc binned](logs/07_magic_drc_bins.png)

`MAGIC_DRC_USE_GDS` was false, so Magic checked the DEF/LEF view, not the real layout. The 32 met4.4a match the 32 disconnected pins in the metrics: unused SRAM pins with no wire on them, too small on their own.

The XOR is a separate thing. Magic drops layers it does not know when it reads the OpenRAM bitcells, so Magic's GDS is missing SRAM layers that KLayout's keeps:

![magic unknown layers](logs/07_magic_unknown_layers.png)

<!--
WRITE:
- why the router can finish with 0 DRC and KLayout still finds errors
- why there is no signoff_fix_drc here: find the marker, find which step drew the shape, change that input, rerun
- the story of the Magic errors: what you assumed for months (SRAM), what binning by location showed
- nwell.4: what the rule means, why a DEF/LEF view can't see the taps
- the 3 open KLayout errors once you've looked at them
- the antenna net that showed up in v1.1, and why a small routing change can do that
- the 14 slew violations at every corner
-->
