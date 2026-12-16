# 03 : floorplan

Die size came from the measured post synthesis area at `FP_CORE_UTIL 35`. Final die is 1618 x 1629 um.

I wrote [get_bottom_pins.tcl](../scripts/get_bottom_pins.tcl) to read the SRAM LEF instead of guessing from the datasheet. 74 signal pins sit on the bottom edge, all on met4, x = 80.92 to 622.58 um. At [10, 10] N the gap between those pins and the core edge was ~0.9 um.

So I sized a routing channel under the macro, `(1 layer x 74 pins x 2 detour) + 50 um approach ~ 200 um`, and moved it up:

| Macro at | Routability congestion |
|---|---|
| [10, 150] | 1.0347 |
| [10, 200] | 1.0505 |

It got slightly worse. The congestion map showed the hotspot in the upper middle of the core, over the Huffman logic. The channel under the macro was cold.

Final placement is [10, 10] S. `PL_TARGET_DENSITY_PCT` went from 35 to 28, close to what global placement itself suggested (0.2782).

![global placement, final run](logs/03_gpl_congestion.png)

<!--
WRITE:
- the via stack argument: why 74 met4 pins need vertical room to get down to met1
- why the channel idea was reasonable and still wrong, and what the map told you that the formula didn't
- why S orientation: which edges face where after the 180 degree flip
- add the congestion map screenshot if you still have it: ../results/images/congestion_map.png
-->
