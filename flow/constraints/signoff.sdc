# BBP Constraints (LibreLane Run)
# Signoff SDC (Inhereted from PNR SDC v1.8)
# Changes : Constraints are relaxed compared to pnr sdc
# Target: sky130A, sky130_fd_sc_hd, 50 MHz
# Version : v1.1
#
# CHANGELOG v1.0 -> v1.1
#   1. REMOVED set_clock_transition entirely (was relaxed 0.25 -> 0.35). Post-CTS the
#      clock tree is real; forcing a slew throws away the measurement. See section 2.
#   2. Added set_propagated_clock.
#   3. Added set_timing_derate (OCV margin) - was missing.
#   4. Relaxed uncertainty instead of keeping the PNR values. See section 2.
#   5. Put max_transition / max_capacitance BACK (relaxed, not removed). See section 5.
#   6. Reworked rst / uart_rx_i false paths to survive input-buffer insertion.

# -------------------------------------------------------
# 1. Clock Definition
# -------------------------------------------------------
# Changed from 20 ns -> 28.0 (Post PNR STA , wns setup : -6.45 ns)
create_clock -name clk -period 30.000 -waveform {0 15.0} [get_ports clk]

# Signoff runs on a real clock tree, so latency must be PROPAGATED, not ideal.
# OpenROAD auto-propagates and logs "No information on clock propagation in input SDC
# file -- propagating all clocks", so this changes nothing functionally. It is here so
# the intent is explicit in the file rather than implied by a tool default.
set_propagated_clock [all_clocks]

# -------------------------------------------------------
# 2. Clock Constraints
# -------------------------------------------------------
# PNR values were 0.50 / 0.25. Pre-CTS, uncertainty is a placeholder for skew that
# cannot be computed yet. Post-CTS, real skew IS computed on every path, so keeping
# 0.50 means charging real skew plus another 0.50 ns on top - double counting.
# What is left to cover at signoff is jitter + a small margin.
#
# The hold number matters more than the setup number here: hold uncertainty does not
# just consume margin, it CREATES work. Every extra 0.1 ns makes the resizer insert
# more hold buffers, which costs area and adds congestion.
#
# To revert to the conservative PNR values, restore 0.50 / 0.25.
set_clock_uncertainty -setup 0.20 [get_clocks clk]
set_clock_uncertainty -hold  0.10 [get_clocks clk]

# v1.1 : set_clock_transition DELETED, not relaxed.
#
# set_clock_transition OVERRIDES the computed slew on clock-network pins with a fixed
# number. Pre-CTS that is necessary - there is no clock tree, so the tool must assume
# something. Post-CTS the tree is real: actual clkbuf cells, actual RC, actual computed
# transitions. Forcing a value here discards the measurement and hides clock-tree DRV
# problems. LibreLane's own reference impl.sdc sets it; its signoff.sdc does not, and
# that asymmetry is the whole point.
#
# set_clock_transition 0.35 [get_clocks clk]   <-- do not re-enable at signoff


# -------------------------------------------------------
# 3. Input / Output Delays
# -------------------------------------------------------

# KEPT at signoff. Unlike set_clock_transition, this is not a stand-in for something the
# tool will later compute - it is the off-chip driver slew arriving at the clock port,
# a board-level property that CTS never touches.
set_input_transition 0.30 [get_ports clk]

# No sync input in the design (besides clock), no use of input delay constraint
# set_input_delay -max 2.0 -clock clk [remove_from_collection [all_inputs -no_clocks] [get_ports uart_rx_i]]
# set_input_delay -min 0.2 -clock clk [all_inputs -no_clocks]

set_output_delay -max 2.0 -clock clk [all_outputs]
set_output_delay -min 0.2 -clock clk [all_outputs]

# ------------------------------------------------------------------
# 4. Path Constraints (False Path/ Multi-Cycle Path) for Async ports
# ------------------------------------------------------------------

####################################################################################################################################################################
# RESET CONSTRAINTS
####################################################################################################################################################################

# Reset synchroniser in top.sv (async assert, sync de-assert):
#   rst (top port) -> async RESET pin of rst_sync[0] AND rst_sync[1]
#   rst_sync[0].D is tied to 1'b1 ; rst_sync[0].Q -> rst_sync[1].D
#   rst_n = rst_sync[1]

################################################################
# A) False Path Constraint on global port
# False Path for rst port : rst (top port) -> async reset pins of both synchroniser flops
################################################################

# --- Attempt 1 (naive, kept for the record)
# set_false_path -from [get_ports rst] -to [get_pins rst_sync[0]/D]

# --- Attempt 2 (v1.0) : resolved the endpoint dynamically from the rst net. BROKE once
#     the resizer inserted an input buffer on the rst port - [get_nets rst] then returns
#     "input1/A", and a buffer input is not a legal timing endpoint.
# set_false_path -from [get_ports rst] -to [get_pins -filter "direction == input" -of_objects [get_nets {rst}]]

# --- Attempt 3 (v1.1, current) : drop the -to. rst drives nothing except the two
#     synchroniser flops' async reset pins, so -from alone has identical scope and is
#     immune to buffer insertion and pin renaming.
#     This suppresses recovery/removal on the synchroniser flops, which is correct BY
#     DESIGN for an asynchronous assert - accepting metastability on the first flop is
#     exactly why the second flop exists.
set_false_path -from [get_ports rst]

########################################################################################################################
# B) Max Delay Constraint for reset synchronisers : to maintain high MTBF -> Only Setup Check Suppresed , not hold !
# Constraint path : Launch Flop : rst_sync [0] output flop's CLK pin -> Capture Flop : rst_sync [0] input flop's D pin
########################################################################################################################

# Safe against buffer insertion: rst_sync[0] has fanout 1 (flop Q -> flop D), so the
# resizer never touches it and the net topology is stable across the whole flow.
#
# Still required after the RTL rewrite: rst_sync[0].D is tied to 1'b1, so there is no
# data path to be metastable. The metastable event is the ASYNC RELEASE of rst landing
# near a clock edge inside rst_sync[0]. Capping Q->D at 2.0 ns leaves that flop the
# remaining ~18 ns of the period to settle before rst_sync[1] samples it.

set_max_delay 2.0 -from [get_pins -filter "name == CLK" -of_objects [get_cells -of_objects [get_pins -filter "direction == output" -of_objects [get_nets {rst_sync[0]}]]]] -to [get_pins -filter "direction == input" -of_objects [get_nets {rst_sync[0]}]]

##################################################################################################################################################
# C) False Path Constraint on the set_max_delay path to suppress hold checks explicitly, to forbid the tool to insert hold buffers and ruin MTBF
# Constraint Path :  Launch Flop (rst_sync[0] net's output pin flop) -> Capture Flop (rst_sync[0] net's output pin flop)
###################################################################################################################################################

set_false_path -hold -from [get_cells -of_objects [get_pins -filter "direction == output" -of_objects [get_nets {rst_sync[0]}]]] -to [get_cells -of_objects [get_pins -filter "direction == input" -of_objects [get_nets {rst_sync[0]}]]]


####################################################################################################################################################################
# UART_RX_I CONSTRAINTS
####################################################################################################################################################################

set uart_rx_i_sync_0_id [get_nets {uart_rx_i_sync[0]}]

# v1.1 : same input-buffer problem as rst. uart_rx_i drives only uart_rx_i_sync[0].D.
# set_false_path -from [get_ports uart_rx_i] -to [get_pins -filter "direction == input" -of_objects ${uart_rx_i_sync_0_id}]
set_false_path -from [get_ports uart_rx_i]

set_max_delay 2.0 -from [get_cells -of_objects [get_pins -filter "direction == output" -of_objects ${uart_rx_i_sync_0_id}]] -to [get_pins -filter "direction == input" -of_objects ${uart_rx_i_sync_0_id}]

set_false_path -hold -from [get_cells -of_objects [get_pins -filter "direction == output" -of_objects ${uart_rx_i_sync_0_id}]] -to [get_cells -of_objects [get_pins -filter "direction == input" -of_objects ${uart_rx_i_sync_0_id}]]


# -------------------------------------------------------
# 5. DRV Constraints (load, driving cell, max fanout, max tran)
# -------------------------------------------------------
set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 [all_inputs -no_clocks]
set_load 0.03 [all_outputs]

# KEPT at signoff. This is the constraint whose absence produced a false clean earlier -
# with no set_max_fanout, the fanout violation count reported 0 while real fanout was 3657.
set_max_fanout 30 [current_design]

# v1.1 : max_transition / max_capacitance are RELAXED, not removed.
#
# v1.0 commented these out, following LibreLane's reference signoff.sdc. The problem:
# Checker.MaxSlewViolations and Checker.MaxCapViolations read signoff STA metrics. With
# no SDC limit, OpenSTA falls back to the per-pin limits in the sky130 liberty, which are
# looser than what you think you are checking. Same class of bug as the max_fanout one.
#
# PNR values are 0.75 / 0.20 (intentionally over-constrained to drive optimisation).
# Signoff relaxes to a realistic sign-off limit so the checkers still have something real
# to check against and the numbers appear in the metrics.
set_max_transition  1.00 [current_design]
set_max_capacitance 0.25 [current_design]

# -------------------------------------------------------
# 6. OCV / Timing Derate                      [NEW in v1.1]
# -------------------------------------------------------
# The multi-corner run (ss/tt/ff) covers GLOBAL PVT variation - die to die. It does not
# cover LOCAL variation: two cells on the SAME die at the SAME PVT behaving differently
# (Vt scatter, IR drop across the grid, on-die thermal gradients). Corners and derate are
# complementary, not redundant - which is why a mature 130 nm node still needs this.
#
# DIRECTION : -late  makes paths slower -> hurts SETUP
#             -early makes paths faster -> hurts HOLD (costs hold buffers)
#
# Pulled from the env var (flow default 5%) rather than hardcoded.
if { [info exists ::env(TIME_DERATING_CONSTRAINT)] } {
    set_timing_derate -early [expr 1 - ($::env(TIME_DERATING_CONSTRAINT) / 100.0)]
    set_timing_derate -late  [expr 1 + ($::env(TIME_DERATING_CONSTRAINT) / 100.0)]
} else {
    set_timing_derate -early 0.95
    set_timing_derate -late  1.05
}
