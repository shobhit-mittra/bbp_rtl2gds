#!/usr/bin/env tclsh
# =============================================================================
# sram_bottom_pins.tcl
# Parses a sky130 SRAM LEF file and reports all pins located on the bottom
# edge of the macro (y1 < 1.0 um), with per-pin attributes and summary stats.
#
# Usage:
#   tclsh sram_bottom_pins.tcl <path_to_lef> [y_threshold]
#
# Arguments:
#   path_to_lef  : path to the SRAM .lef file
#   y_threshold  : optional, pins with y1 < this value are "bottom edge"
#                  default = 1.0 (catches y=0.0 and any sub-micron offsets)
#
# Output:
#   bottom_pins_report.txt in current directory
# =============================================================================

# ── Argument handling ─────────────────────────────────────────────────────────
if {$argc < 1} {
    puts "Usage: tclsh get_bottom_pins.tcl <lef_file> \[y_threshold\]"
    exit 1
}

set lef_file    [lindex $argv 0]
set y_threshold [expr {$argc >= 2 ? double([lindex $argv 1]) : 1.0}]
set report_file "sram_bottom_pins_report.txt"

if {![file exists $lef_file]} {
    puts "ERROR: LEF file not found: $lef_file"
    exit 1
}

# ── Data structures ───────────────────────────────────────────────────────────
# bottom_pins: list of dicts, one per (pin_name, layer) combination at bottom
# Each dict: {name direction layer x1 y1 x2 y2}
set bottom_pins {}

# ── LEF parser ────────────────────────────────────────────────────────────────
# State machine: tracks current pin context
set in_pin       0
set in_port      0
set current_name ""
set current_dir  "UNKNOWN"
set current_layer ""

set fh [open $lef_file r]

while {[gets $fh line] >= 0} {
    # Trim leading/trailing whitespace
    set line [string trim $line]

    # ── PIN <name> ────────────────────────────────────────────────────────────
    if {[regexp {^PIN\s+(\S+)$} $line -> pname]} {
        set in_pin       1
        set current_name $pname
        set current_dir  "UNKNOWN"
        set current_layer ""
        continue
    }

    # ── END <name> (closes the current PIN block) ─────────────────────────────
    if {$in_pin && [regexp {^END\s+(\S+)$} $line -> ename]} {
        if {$ename eq $current_name} {
            set in_pin    0
            set in_port   0
            set current_name  ""
            set current_layer ""
        }
        continue
    }

    # ── DIRECTION inside a PIN block ──────────────────────────────────────────
    if {$in_pin && [regexp {^DIRECTION\s+(\w+)} $line -> dir]} {
        set current_dir $dir
        continue
    }

    # ── PORT (marks start of geometry section) ────────────────────────────────
    if {$in_pin && [regexp {^PORT} $line]} {
        set in_port 1
        continue
    }

    # ── END PORT ──────────────────────────────────────────────────────────────
    if {$in_port && [regexp {^END\s+PORT} $line]} {
        set in_port   0
        set current_layer ""
        continue
    }

    # ── LAYER inside a PORT ───────────────────────────────────────────────────
    if {$in_port && [regexp {^LAYER\s+(\S+)} $line -> layer]} {
        set current_layer $layer
        continue
    }

    # ── RECT inside a PORT ───────────────────────────────────────────────────
    # Format: RECT x1 y1 x2 y2 ;
    if {$in_port && $current_layer ne "" &&
        [regexp {^RECT\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)} \
                $line -> x1 y1 x2 y2]} {

        # Bottom-edge filter: y1 must be below threshold
        if {double($y1) < $y_threshold} {
            lappend bottom_pins [dict create \
                name      $current_name  \
                direction $current_dir   \
                layer     $current_layer \
                x1        $x1           \
                y1        $y1           \
                x2        $x2           \
                y2        $y2           \
            ]
        }
        continue
    }
}

close $fh

# ── De-duplicate: one entry per (pin_name, layer) ─────────────────────────────
# A pin can appear multiple times on the same layer with different RECT coords.
# We keep the first occurrence for the report; the name+layer combo is what
# matters for counting.
set seen {}
set deduped {}
foreach entry $bottom_pins {
    set key "[dict get $entry name]|[dict get $entry layer]"
    if {$key ni $seen} {
        lappend seen $key
        lappend deduped $entry
    }
}
set bottom_pins $deduped

# ── Compute summary statistics ────────────────────────────────────────────────
set total_count [llength $bottom_pins]

# Per-layer counts
set layer_counts {}
foreach entry $bottom_pins {
    set layer [dict get $entry layer]
    if {![dict exists $layer_counts $layer]} {
        dict set layer_counts $layer 0
    }
    dict set layer_counts $layer [expr {[dict get $layer_counts $layer] + 1}]
}

# x-range of bottom pins (leftmost x1 to rightmost x2)
set all_x1 {}
set all_x2 {}
foreach entry $bottom_pins {
    lappend all_x1 [dict get $entry x1]
    lappend all_x2 [dict get $entry x2]
}
set min_x [tcl::mathfunc::min {*}$all_x1]
set max_x [tcl::mathfunc::max {*}$all_x2]

# Group pins by direction for the table
set inputs  {}
set outputs {}
set inouts  {}
set others  {}
foreach entry $bottom_pins {
    switch [dict get $entry direction] {
        INPUT   { lappend inputs  $entry }
        OUTPUT  { lappend outputs $entry }
        INOUT   { lappend inouts  $entry }
        default { lappend others  $entry }
    }
}

# ── Write report ──────────────────────────────────────────────────────────────
set out [open $report_file w]

puts $out "=============================================================="
puts $out "  SRAM Bottom-Edge Pin Report"
puts $out "  Source LEF : $lef_file"
puts $out "  Y threshold: pins with y1 < ${y_threshold} um"
puts $out "=============================================================="
puts $out ""

# ── Table header ──────────────────────────────────────────────────────────────
set col_w_name  22
set col_w_dir    9
set col_w_layer  6
set col_w_x     22

set header [format "%-${col_w_name}s %-${col_w_dir}s %-${col_w_layer}s %-${col_w_x}s" \
            "PIN NAME" "DIR" "LAYER" "X RANGE (um)"]
set divider [string repeat "-" [string length $header]]

puts $out $header
puts $out $divider

# Print grouped: inputs first, then outputs, then inout, then other
foreach group_label {"INPUTS" "OUTPUTS" "INOUT / POWER" "OTHER"} \
        group_list  [list $inputs $outputs $inouts $others] {

    if {[llength $group_list] == 0} continue

    puts $out ""
    puts $out "  -- $group_label --"

    foreach entry $group_list {
        set name_str  [dict get $entry name]
        set dir_str   [dict get $entry direction]
        set layer_str [dict get $entry layer]
        set xrange    "[dict get $entry x1] → [dict get $entry x2]"

        puts $out [format "%-${col_w_name}s %-${col_w_dir}s %-${col_w_layer}s %-${col_w_x}s" \
                    $name_str $dir_str $layer_str $xrange]
    }
}

# ── Summary statistics ────────────────────────────────────────────────────────
puts $out ""
puts $out $divider
puts $out "SUMMARY"
puts $out $divider
puts $out [format "  %-35s %d" "Total bottom-edge pins:" $total_count]
puts $out [format "  %-35s %d" "  of which inputs:"  [llength $inputs]]
puts $out [format "  %-35s %d" "  of which outputs:" [llength $outputs]]
puts $out [format "  %-35s %d" "  of which inout/power:" [llength $inouts]]
puts $out ""
puts $out "  Layer breakdown:"
dict for {layer cnt} $layer_counts {
    set pct [format "%.1f" [expr {100.0 * $cnt / $total_count}]]
    puts $out [format "    %-10s %3d pins  (%s%%)" $layer $cnt $pct]
}
puts $out ""
puts $out [format "  %-35s %.2f um" "Leftmost pin x1:"  $min_x]
puts $out [format "  %-35s %.2f um" "Rightmost pin x2:" $max_x]
puts $out [format "  %-35s %.2f um" "Pin span across macro width:" \
            [expr {$max_x - $min_x}]]
puts $out ""
puts $out "  Routing channel sizing reference:"
puts $out "    Formula: 1 x N_crossing_nets x 2 (detour margin) + 50 um (approach)"
puts $out [format "    N = %d nets  ->  min channel = %d + 50 = %d um" \
            $total_count \
            [expr {$total_count * 2}] \
            [expr {$total_count * 2 + 50}]]
puts $out "    Recommended SRAM y-offset: [expr {$total_count * 2 + 50}] um"
puts $out "    (place macro at location \[10, [expr {$total_count * 2 + 50}]\])"
puts $out ""
puts $out $divider
puts $out "  Report written to: $report_file"
puts $out "=============================================================="

close $out

# Also echo summary to terminal
puts "\nDone. $total_count bottom-edge pins found."
puts "Report written to: $report_file"
