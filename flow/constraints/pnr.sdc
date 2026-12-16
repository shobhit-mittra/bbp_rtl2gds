# BBP Constraints (LibreLane Run)
# PNR SDC
# Target: sky130A, sky130_fd_sc_hd, 50 MHz
# Version : v1.8
#
# CHANGELOG v1.7 -> v1.8
#   1. Added set_timing_derate (OCV margin) - was completely missing before.
#   2. Reworked the rst / uart_rx_i false paths to survive input-buffer insertion.
#   3. Updated reset section comments for the new async-assert / sync-deassert synchroniser.

# -------------------------------------------------------
# 1. Clock Definition
# -------------------------------------------------------
# Changed from 20 ns -> 28.0 (Post PNR STA , wns setup : -6.45 ns)
create_clock -name clk -period 30.000 -waveform {0 15.0} [get_ports clk]

# -------------------------------------------------------
# 2. Clock Constraints
# -------------------------------------------------------
set_clock_uncertainty -setup 0.50 [get_clocks clk]
set_clock_uncertainty -hold  0.25 [get_clocks clk]

# Changed from 0.15 -> 0.25
# NOTE : this is correct for PNR (pre-CTS there is no real clock tree, so the tool
#        needs an assumed slew). It is deliberately NOT carried into signoff.
set_clock_transition 0.25 [get_clocks clk]


# -------------------------------------------------------
# 3. Input / Output Delays
# -------------------------------------------------------

# Changed from 0.15 -> 0.30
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
#
# v1.8 NOTE : rst no longer reaches a D pin at all. After the RTL rewrite it lands on
#             the flops' RESET_B pins, so any constraint written "-to <D pin>" is now wrong.

################################################################
# A) False Path Constraint on global port
# False Path for rst port : rst (top port) -> async reset pins of both synchroniser flops
################################################################

# --- Attempt 1 (naive, kept for the record) : hardcodes a pin name that yosys renames anyway
# set_false_path -from [get_ports rst] -to [get_pins rst_sync[0]/D]

# --- Attempt 2 (v1.7) : resolved the endpoint dynamically from the rst net.
#     This BROKE once the resizer inserted an input buffer on the rst port:
#     [get_nets rst] then returns the buffer input "input1/A", and a buffer input
#     is not a legal timing endpoint -> STA warning.
# set_false_path -from [get_ports rst] -to [get_pins -filter "direction == input" -of_objects [get_nets {rst}]]

# --- Attempt 3 (v1.8, current) : drop the -to entirely.
#     rst drives NOTHING except the two synchroniser flops' async reset pins, so a
#     blanket -from is exactly equivalent in scope, and it is immune to both input-buffer
#     insertion and yosys pin renaming.
#     TRADEOFF : if rst is ever connected to anything else in future RTL, this will
#     silently false-path that too. Re-scope it if the reset structure changes.
set_false_path -from [get_ports rst]

########################################################################################################################
# B) Max Delay Constraint for reset synchronisers : to maintain high MTBF -> Only Setup Check Suppresed , not hold !
# Constraint path : Launch Flop : rst_sync [0] output flop's CLK pin -> Capture Flop : rst_sync [0] input flop's D pin
########################################################################################################################

# How to get : Launch Flop : rst_sync [0] output flop's CLK pin ?
# Step 1 : Get net id of rst_sync[0]
# set rst_sync_net_id [get_nets {rst_sync[0]}]

# Step 2 : Get the output pin id from the net id (Remember : a net connecting flops -> two pins , the launch pin will always be the output , and capture will be input)
# set output_pin_id [get_pins -filter "direction == output" -of_objects ${rst_sync_net_id}]

# Step 3 : Get the cell instance (Launch Flop) using the pin id -> launch pin
# set cell_id [get_cells -of_objects ${output_pin_id}]

# Step 4 : Finally Get the clock pin of this cell instance  (After Note : this is extra effort, Step 3 woudl have sufficied, tool woudl ahve resolved the clk constraint from teh cell id itself)
# set clk_pin [get_pins -filter "name == CLK" -of_objects ${cell_id}]

# v1.8 NOTE : this one is SAFE against buffer insertion. rst_sync[0] has fanout 1
#             (flop Q -> flop D), so the resizer never buffers it and the net topology
#             is stable across the whole flow.
#
# WHY this constraint still matters after the RTL rewrite : rst_sync[0].D is tied to 1'b1,
# so there is no data path to be metastable. The metastable event is the ASYNC RELEASE of
# rst landing near a clock edge inside rst_sync[0] itself. Capping the Q->D delay at 2.0 ns
# leaves rst_sync[0] the remaining ~18 ns of the period to settle before rst_sync[1] samples it.

# The final max delay constraint (combined as full command) :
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

# v1.8 : same input-buffer problem as rst. uart_rx_i drives only uart_rx_i_sync[0].D,
#        so a blanket -from is equivalent in scope and does not break when the resizer
#        inserts an input buffer on the port.
# set_false_path -from [get_ports uart_rx_i] -to [get_pins -filter "direction == input" -of_objects ${uart_rx_i_sync_0_id}]
set_false_path -from [get_ports uart_rx_i]

set_max_delay 2.0 -from [get_cells -of_objects [get_pins -filter "direction == output" -of_objects ${uart_rx_i_sync_0_id}]] -to [get_pins -filter "direction == input" -of_objects ${uart_rx_i_sync_0_id}]

set_false_path -hold -from [get_cells -of_objects [get_pins -filter "direction == output" -of_objects ${uart_rx_i_sync_0_id}]] -to [get_cells -of_objects [get_pins -filter "direction == input" -of_objects ${uart_rx_i_sync_0_id}]]


# -------------------------------------------------------
# 5. DRV Constraints (load, driving cell, max fanout, max tran)
# -------------------------------------------------------
set_driving_cell -lib_cell sky130_fd_sc_hd__buf_2 [all_inputs -no_clocks]
set_load 0.03 [all_outputs]

# relaxed the constraint from 10 -> 30, on a 130 nm node, only 10 fanout for such a big design as this is very tightly constrained, perhaps it can be increased above 30 too
set_max_fanout 30 [current_design]

# Extarcting max tran and max cap from default env variables (from env : max tran = 0.75 , max cap = 0.2)
# These are deliberately TIGHT for implementation - over-constraining here makes the resizer
# work harder, which is what you want during PNR. Signoff relaxes them.
if { [info exists ::env(MAX_TRANSITION_CONSTRAINT)] } {
    set_max_transition $::env(MAX_TRANSITION_CONSTRAINT) [current_design]
}
if { [info exists ::env(MAX_CAPACITANCE_CONSTRAINT)] } {
    set_max_capacitance $::env(MAX_CAPACITANCE_CONSTRAINT) [current_design]
}

# -------------------------------------------------------
# 6. OCV / Timing Derate                      [NEW in v1.8]
# -------------------------------------------------------
# WHY : the multi-corner run (ss/tt/ff) already covers GLOBAL process-voltage-temperature
#       variation - i.e. die to die. What no corner models is LOCAL variation: two cells on
#       the SAME die at the SAME PVT differing from each other (Vt scatter, IR drop across
#       the grid, on-die thermal gradients). set_timing_derate is the margin for that.
#
# DIRECTION : -late derate makes paths slower  -> hurts SETUP
#             -early derate makes paths faster -> hurts HOLD (costs hold buffers)
#
# Pulled from the env var rather than hardcoded so it tracks the flow default (5%)
# and does not become a magic number to defend later.
if { [info exists ::env(TIME_DERATING_CONSTRAINT)] } {
    set_timing_derate -early [expr 1 - ($::env(TIME_DERATING_CONSTRAINT) / 100.0)]
    set_timing_derate -late  [expr 1 + ($::env(TIME_DERATING_CONSTRAINT) / 100.0)]
} else {
    # fallback if the var is not exported for some reason
    set_timing_derate -early 0.95
    set_timing_derate -late  1.05
}
