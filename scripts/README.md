# scripts

A small TCL script I wrote while working out the SRAM placement. It is not part of the flow.

- `get_bottom_pins.tcl` : parses the SRAM LEF and reports the pins on its bottom edge (name, direction, layer, x range), with a per layer count and the pin span.

The PDN config is also mine but it lives in [flow/pdn_cfg.tcl](../flow/pdn_cfg.tcl) since the flow reads it.
