# 03 : floorplan

The Physical Implementation flow begins with the floorplan stage. For this design, the floorplan must settle the die size, manual macro placement, and the target placement density.  

## A) Die size
To size the width and height of the die, I utilsed the `FP_CORE_UTIL` parameter in the [config file](../flow/config.json). 
What the config sets: `FP_CORE_UTIL 35`. No aspect ratio and no die/core area given, so aspect ratio defaults to 1 and LibreLane works out the die size itself.

How it gets there (April run, 20 ns synthesis):

| | |
|---|---|
| Std cell area after synthesis | 450,213 um2 |
| SRAM (LEF `SIZE 689.9 BY 666.1`) | 459,542 um2 |
| (450,213 + 459,542) / 0.35 | ~2.60 mm2, sqrt ~1612 um |
| Core the tool produced | 1612 x 1610 um, 2,595,450 um2 |


Die = core + margin. Margins come out uneven (left 5.52, bottom 10.88 um) because the core snaps to the row/site grid (site 0.46 x 2.72 um).

Final run: die 1618 x 1629 um, core 1607 x 1605 um. Same method, just recomputed from the final synthesis area.


## B) First macro placement: [10, 10] N

- bottom left corner, orientation N
- `location` is in die coordinates: the macro bbox came out as (10, 10) to (699.9, 676.1), so its bottom edge sits 0.88 um *below* the core edge (y = 10.88)
- halo: `FP_MACRO_HORIZONTAL_HALO` / `FP_MACRO_VERTICAL_HALO = 10`. The older `PL_MACRO_HALO` was silently ignored ([01](01_fpga_to_asic.md))

## C) First suspicion: the bottom edge

After global placement the cells were packing in along the SRAM's bottom edge. Reading the LEF with [get_bottom_pins.tcl](../scripts/get_bottom_pins.tcl):

- 74 pins on the bottom edge, all met4, x = 80.92 to 622.58 um
- din0[31:0], dout0[31:0], wmask0[3:0], addr0[1:0], plus addr1[9:6] (port 1, tied off, so 4 of the 74 are dead)
- at [10, 10] N those pins point straight at the die edge, with no room to route

## D) Dead end: making a channel under the macro

I moved the macro up to make a routing channel. I picked the size with a rough guess, not an established rule: `74 nets x 2 (detours) + 50 um (via landing room) ~ 200 um`.

| Macro at | Routability congestion |
|---|---|
| [10, 10] N | <!-- fill if the run is still on my VM --> |
| [10, 150] N | 1.0347 |
| [10, 200] N | 1.0505 |
| [10, 10] S (final) | <!--fill if the run is still on my VM --> |

Congestion got slightly worse with the bigger channel. The congestion map put the hotspot in the upper middle of the core, over the Huffman logic. The channel under the macro was cold.

![global placement, final run](logs/03_gpl_congestion.png)

## E) The pin census, and why S

The bottom-edge script only covered one edge. Counting all four:

| Edge (as in LEF, orientation N) | Active, port 0 | Dead, port 1 (tied off) |
|---|---|---|
| bottom | 70 (din0, dout0, wmask0, addr0[1:0]) | 4 (addr1[9:6]) |
| left | 11 (addr0[9:2], clk0, csb0, web0) | 0 |
| top | 0 | 35 (dout1, addr1[1:0], clk1) |
| right | 0 | 5 (addr1, csb1) |

All 81 active pins are on two edges, and [10, 10] N pointed **both** of them at the die boundary, including `clk0`. Rotating 180 deg (S, with `SYMMETRY X Y R90` in the LEF allowing it) swaps them: the active edges now face open core and the dead port 1 edges face the wall.

Check: the 32 Magic `met4.4a` markers on the SRAM's bottom edge in [07](07_signoff.md) are `dout1[31:0]`, the unused port 1 outputs that R180 moved to the bottom.

## F) Placement density

`PL_TARGET_DENSITY_PCT` went from 35 to 28, close to what global placement itself reported (0.2782).
