# flow

Everything LibreLane reads for this design, apart from the RTL. `config.json` expects the source files in `../rtl`, which is not published (see the [top README](../README.md#design)), so the flow does not run as is.

To run (sky130A through Ciel, LibreLane v3.0.1), from this directory:

```
python3 -m librelane config.json
```

| File | What it is |
|---|---|
| config.json | flow configuration |
| pdn_cfg.tcl | custom PDN, connects the SRAM power rings to the core grid |
| constraints/ | pnr.sdc and signoff.sdc, hand written (fanout, slew and cap limits, 5% OCV derate) |
| macros/ | SRAM LEF and liberty |
| blackbox/ | SRAM verilog stub so Yosys treats it as a black box |

Settings that mattered for this design:

| Variable | Value |
|---|---|
| CLOCK_PERIOD | 30 |
| SYNTH_STRATEGY | DELAY 1 |
| SYNTH_CORNER | nom_ss_100C_1v60 |
| RSZ_CORNERS | max_ss_100C_1v60, min_ff_n40C_1v95 |
| MAX_FANOUT_CONSTRAINT | 30 |
| FP_CORE_UTIL | 35 |
| PL_TARGET_DENSITY_PCT | 28 |
| PL/GRT_RESIZER_SETUP_SLACK_MARGIN | 6.0 |
| RUN_POST_GRT_DESIGN_REPAIR, RUN_POST_GRT_RESIZER_TIMING | true |
| GRT_DESIGN_REPAIR_MAX_SLEW/CAP_PCT | 30 |
| FP_MACRO_HORIZONTAL/VERTICAL_HALO | 10 |
| MAGIC_DRC_USE_GDS | false |
| SRAM placement | [10, 10], orientation S |

> [!NOTE]
> The SRAM GDS is not committed. Get `sky130_sram_4kbyte_1rw1r_32x1024_8.gds` from [VLSIDA/sky130_sram_macros](https://github.com/VLSIDA/sky130_sram_macros) and put it in `macros/gds/` before running.
