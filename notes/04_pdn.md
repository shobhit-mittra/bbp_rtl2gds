# 04 : pdn

The first PDN run failed with `PDN-0231: sram_inst not connected to any power/ground nets`. Three fixes in [pdn_cfg.tcl](../flow/pdn_cfg.tcl) made it go away:

1. net names: the macro pins are `vccd1` / `vssd1`, the core nets are `VPWR` / `VGND`
2. order: the macro's `add_global_connection` calls have to come before `set_global_connections`, otherwise the database looks connected but pdngen never drops the vias
3. `-defer_connection` is deprecated in this OpenROAD version

How the SRAM is actually powered: the core met5 straps run horizontally over the macro, and pdngen drops a via4 where they cross the SRAM's vertical met4 rings at its left and right edges. That rule was in the default script all along, it just needed 1 to 3 to work.

![via4 onto the sram ring](../results/images/pdn_macro_via4.png)

In v1.0 I also had `add_pdn_connect -layers "met3 met4"`, thinking the core met4 stripes cross the SRAM's met3 ring. They don't. pdngen stops them at the 10 um PDN halo above the macro. All that rule did was put via3 arrays at the corners of the SRAM's own ring, where its met4 ring meets its met3 ring, which are already connected inside the SRAM. I only found this by zooming into the layout months later.

![via3 at the sram ring corner, v1.0](../results/images/pdn_macro_corner_via3.png)

Those corner vias turned out to be 6 of the 9 KLayout DRC errors ([07](07_signoff.md)). v1.1 drops the rule. The grid is still fully connected and LVS still passes:

![pdngen and psm, v1.1](logs/04_pdn_psm.png)

Worst IR drop at tt is 0.26 mV (0.01%).

<!--
WRITE:
- logical connection vs physical via: why the database "looked right" in fix 2
- why the macro looks like solid met3/met4 in the GUI (LEF obstructions), and why that plus the halo cuts the core stripes
- the met3/met4 story in your words: what you assumed, how the zoom showed otherwise, what you'd check first next time
- what PSM-0040 proves and what it doesn't (connectivity vs LVS vs IR)
-->
