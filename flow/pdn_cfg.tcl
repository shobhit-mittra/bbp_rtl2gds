# BBP Custom PDN Configuration (v1.2)
# Based on LibreLane default pdn_cfg.tcl (Apache 2.0)

# Changes applied are as under : 
#   a. add_global_connection for SRAM is placed before set_global_connections, so the SRAM pins are on VPWR/VGND when set_global_connections calls global_connect internally. This ensures pdngen sees the SRAM on VPWR/VGND when it generates physical vias, earlier the absence of this meant the sram power/gnd pins were flaoting...
#
#   b. -defer_connection removed (deprecated in this OpenROAD version).. Due to an encountered warning I removed this
#
#   c. add_pdn_connect -grid macro -layers "met3 met4" added to the macro grid. Reason is that The SRAM's vccd1/vssd1 met4 vertical rings (width 1.74µm) sit at 
#      x = 11.36-13.1 µm and x = 696.8-698.54 µm. The core's met4 stripes land at 14, 70, 126 ... µm -> they physically miss the narrow met4 rings by ~0.1 µm... However, the SRAM also has met3 HORIZONTAL rings at y = 11.36 and y = 673 µm, each spanning the FULL WIDTH of the SRAM (687 µm)... Every met4 vertical stripe that passes through the SRAM area will geometrically cross these met3 strips.... Adding met3-met4 connectivity tells pdngen to insert via3 at those crossings, stitching the isolated SRAM power ring into the core VPWR/VGND mesh.

# Change from v1.1 : 
# Assumption c) is incorrect as met4(vertical) stripes stop at macro edge and not cross over the macro.. met4 is partially blocked by sram macro.. and the "fix" c) is a cause of some of the klayout drcs at the macro edge, power rings of SRAM tapped via met4-met5 crossings: via4 geometries

source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
source $::env(SCRIPTS_DIR)/openroad/common/set_global_connections.tcl

# A) BBP: SRAM power pin mapping
add_global_connection \
    -net  VPWR \
    -inst_pattern {sram_inst} \
    -pin_pattern  {vccd1}

add_global_connection \
    -net  VGND \
    -inst_pattern {sram_inst} \
    -pin_pattern  {vssd1}

# from default pdn tcl script
set_global_connections


set secondary []
foreach vdd $::env(VDD_NETS) gnd $::env(GND_NETS) {
    if { $vdd != $::env(VDD_NET) } {
        lappend secondary $vdd
        set db_net [[ord::get_db_block] findNet $vdd]
        if {$db_net == "NULL"} {
            set net [odb::dbNet_create [ord::get_db_block] $vdd]
            $net setSpecial
            $net setSigType "POWER"
        }
    }
    if { $gnd != $::env(GND_NET) } {
        lappend secondary $gnd
        set db_net [[ord::get_db_block] findNet $gnd]
        if {$db_net == "NULL"} {
            set net [odb::dbNet_create [ord::get_db_block] $gnd]
            $net setSpecial
            $net setSigType "GROUND"
        }
    }
}

set_voltage_domain \
    -name CORE \
    -power  $::env(VDD_NET) \
    -ground $::env(GND_NET) \
    -secondary_power $secondary


if { $::env(PDN_MULTILAYER) == 1 } {

    set arg_list [list]
    if { $::env(PDN_ENABLE_PINS) } {
        lappend arg_list -pins "$::env(PDN_VERTICAL_LAYER) $::env(PDN_HORIZONTAL_LAYER)"
    }

    define_pdn_grid \
        -name stdcell_grid \
        -starts_with POWER \
        -voltage_domain CORE \
        {*}$arg_list

    set arg_list [list]
    append_if_equals arg_list PDN_EXTEND_TO "core_ring" -extend_to_core_ring
    append_if_equals arg_list PDN_EXTEND_TO "boundary"  -extend_to_boundary

    add_pdn_stripe \
        -grid stdcell_grid \
        -layer   $::env(PDN_VERTICAL_LAYER) \
        -width   $::env(PDN_VWIDTH) \
        -pitch   $::env(PDN_VPITCH) \
        -offset  $::env(PDN_VOFFSET) \
        -spacing $::env(PDN_VSPACING) \
        -starts_with POWER \
        {*}$arg_list

    add_pdn_stripe \
        -grid stdcell_grid \
        -layer   $::env(PDN_HORIZONTAL_LAYER) \
        -width   $::env(PDN_HWIDTH) \
        -pitch   $::env(PDN_HPITCH) \
        -offset  $::env(PDN_HOFFSET) \
        -spacing $::env(PDN_HSPACING) \
        -starts_with POWER \
        {*}$arg_list

    add_pdn_connect \
        -grid stdcell_grid \
        -layers "$::env(PDN_VERTICAL_LAYER) $::env(PDN_HORIZONTAL_LAYER)"

} else {

    set arg_list [list]
    if { $::env(PDN_ENABLE_PINS) } {
        lappend arg_list -pins "$::env(PDN_VERTICAL_LAYER)"
    }

    define_pdn_grid \
        -name stdcell_grid \
        -starts_with POWER \
        -voltage_domain CORE \
        {*}$arg_list

    set arg_list [list]
    append_if_equals arg_list PDN_EXTEND_TO "core_ring" -extend_to_core_ring
    append_if_equals arg_list PDN_EXTEND_TO "boundary"  -extend_to_boundary

    add_pdn_stripe \
        -grid stdcell_grid \
        -layer   $::env(PDN_VERTICAL_LAYER) \
        -width   $::env(PDN_VWIDTH) \
        -pitch   $::env(PDN_VPITCH) \
        -offset  $::env(PDN_VOFFSET) \
        -spacing $::env(PDN_VSPACING) \
        -starts_with POWER \
        {*}$arg_list
}

if { $::env(PDN_ENABLE_RAILS) == 1 } {
    add_pdn_stripe \
        -grid stdcell_grid \
        -layer $::env(PDN_RAIL_LAYER) \
        -width $::env(PDN_RAIL_WIDTH) \
        -followpins

    add_pdn_connect \
        -grid stdcell_grid \
        -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"
}

if { $::env(PDN_CORE_RING) == 1 } {
    if { $::env(PDN_MULTILAYER) == 1 } {
        set arg_list [list]
        append_if_flag   arg_list PDN_CORE_RING_ALLOW_OUT_OF_DIE -allow_out_of_die
        append_if_flag   arg_list PDN_CORE_RING_CONNECT_TO_PADS  -connect_to_pads
        append_if_equals arg_list PDN_EXTEND_TO "boundary" -extend_to_boundary

        set pdn_core_vertical_layer   $::env(PDN_VERTICAL_LAYER)
        set pdn_core_horizontal_layer $::env(PDN_HORIZONTAL_LAYER)
        if { [info exists ::env(PDN_CORE_VERTICAL_LAYER)] }   { set pdn_core_vertical_layer   $::env(PDN_CORE_VERTICAL_LAYER) }
        if { [info exists ::env(PDN_CORE_HORIZONTAL_LAYER)] } { set pdn_core_horizontal_layer $::env(PDN_CORE_HORIZONTAL_LAYER) }

        add_pdn_ring \
            -grid stdcell_grid \
            -layers  "$pdn_core_vertical_layer $pdn_core_horizontal_layer" \
            -widths  "$::env(PDN_CORE_RING_VWIDTH) $::env(PDN_CORE_RING_HWIDTH)" \
            -spacings "$::env(PDN_CORE_RING_VSPACING) $::env(PDN_CORE_RING_HSPACING)" \
            -core_offset "$::env(PDN_CORE_RING_VOFFSET) $::env(PDN_CORE_RING_HOFFSET)" \
            {*}$arg_list

        if { [info exists ::env(PDN_CORE_VERTICAL_LAYER)] } {
            add_pdn_connect -grid stdcell_grid \
                -layers "$::env(PDN_CORE_VERTICAL_LAYER) $::env(PDN_HORIZONTAL_LAYER)"
        }
        if { [info exists ::env(PDN_CORE_HORIZONTAL_LAYER)] } {
            add_pdn_connect -grid stdcell_grid \
                -layers "$::env(PDN_CORE_HORIZONTAL_LAYER) $::env(PDN_VERTICAL_LAYER)"
        }
        if { [info exists ::env(PDN_CORE_VERTICAL_LAYER)] && [info exists ::env(PDN_CORE_HORIZONTAL_LAYER)] } {
            add_pdn_connect -grid stdcell_grid \
                -layers "$::env(PDN_CORE_VERTICAL_LAYER) $::env(PDN_CORE_HORIZONTAL_LAYER)"
        }
    } else {
        throw APPLICATION "PDN_CORE_RING cannot be used when PDN_MULTILAYER is set to false."
    }
}

# C) Macro power grid definition

define_pdn_grid \
    -macro \
    -default \
    -name macro \
    -starts_with POWER \
    -halo "$::env(PDN_HORIZONTAL_HALO) $::env(PDN_VERTICAL_HALO)"

# Caused some DRCs due to irregular via3 shapes in gds merge (commented out in re-run)
#add_pdn_connect \
#    -grid macro \
#    -layers "met3 met4"

add_pdn_connect \
    -grid macro \
    -layers "$::env(PDN_VERTICAL_LAYER) $::env(PDN_HORIZONTAL_LAYER)"
