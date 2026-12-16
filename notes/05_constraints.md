# 05 : constraints

The first setup used one hand written `constraints.sdc` as `FALLBACK_SDC` for everything. It had no `set_max_fanout`, `set_max_transition` or `set_max_capacitance`. `MAX_FANOUT_CONSTRAINT = 10` was in the config, but the resizer only enforces what the SDC defines, so `design__max_fanout_violation__count` was 0 while the warning log listed nets with 1,170 and 1,030 loads. After rewriting the SDCs ([pnr.sdc](../flow/constraints/pnr.sdc), [signoff.sdc](../flow/constraints/signoff.sdc)) the same design showed 665 fanout violations.

Reset was the second hidden one. `rst_n = ~rst` came straight from an input port with no input delay, so OpenSTA never timed the reset network. Adding a 2 flop synchroniser made it a reg to reg path, and it showed up at -88 ns: one flop driving 3,657 loads, with a 102 ns transition on its output net. The first synchroniser was also wrong (sync assert, with flops that had no reset). Final version is async assert, sync deassert, with `set_false_path -from [get_ports rst]` and a `set_max_delay` on the `rst_sync[0] -> rst_sync[1]` hop. The UART input `uart_rx_i` got the same 2 flop synchroniser, since it comes from outside the clock domain.

Both SDCs carry a 5% OCV derate.

<!--
WRITE:
- why a zero metric can mean "no rule", and how you'd catch that next time
- why adding the synchroniser didn't break anything, it made an old defect visible
- why NOT false path rst_n: recovery/removal on reset release
- corners vs derate: global variation vs local variation, and why derate still matters on 130 nm
- the -waveform {0 5.0} bug in the first SDC (25% duty cycle)
-->
