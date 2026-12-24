# Recreate the integration project without modifying the original source files.
# Run with Vivado 2020.2: vivado -mode batch -source scripts/create_project.tcl
if {[llength [info commands create_project]] == 0} {
    error "Use the Vivado Tcl interpreter (Vivado 2020.2), not plain tclsh."
}
if {![string match "2020.2*" [version -short]]} {
    error "This integration was exported for Vivado 2020.2. Use that release first."
}

set root [file dirname [file dirname [file normalize [info script]]]]
set ext [file join $root external]
set project_name fpga_audio
set project_dir [file join $root build $project_name]
set part xc7a35tcpg236-1
set board digilentinc.com:basys3:part0:1.1

set design_script [file join $ext bd design_1_bd.tcl]
set constraints [file join $ext constraints Basys3_Constraints.xdc]
set ip_root [file join $ext ip_repo]
set ip_dirs [list \
    [file join $ip_root AXI4-Stream_UART] \
    [file join $ip_root axi4-stream-spi-master] \
    [file join $ip_root axi4-stream-dual-i2s]]
set external_rtl [list \
    [file join $ext rtl axis_fifo.vhd] \
    [file join $ext rtl edge_detector_trigger.vhd] \
    [file join $ext rtl delay.vhd]]
set team_rtl [concat \
    [glob -nocomplain -types f [file join $root rtl acquisition *.vhd]] \
    [glob -nocomplain -types f [file join $root rtl processing *.vhd]]]
set testbenches [glob -nocomplain -types f [file join $root sim *.vhd]]

set required [concat [list $design_script $constraints] $external_rtl]
foreach dir $ip_dirs { lappend required [file join $dir component.xml] }
foreach f $required {
    if {![file isfile $f]} { error "Missing local dependency: $f (see external/README.md)" }
}
if {[llength $team_rtl] != 13} { error "Expected all 13 team RTL sources." }
if {[llength $testbenches] != 13} { error "Expected all 13 testbench sources." }
if {[file exists $project_dir]} {
    error "Build directory already exists: $project_dir. Move it aside before recreating."
}
if {[llength [get_projects -quiet]] > 0} {
    error "Close the currently open Vivado project before recreating."
}
if {[llength [get_board_parts -quiet $board]] == 0} {
    error "Install Basys 3 board files version 1.1 before continuing."
}

file mkdir [file dirname $project_dir]
create_project $project_name $project_dir -part $part
set_property board_part $board [current_project]
set_property target_language VHDL [current_project]
set_property simulator_language Mixed [current_project]
set_property ip_repo_paths $ip_dirs [get_filesets sources_1]
update_ip_catalog -rebuild
add_files -norecurse -fileset sources_1 [concat $team_rtl $external_rtl]
set_property file_type {VHDL 2008} [get_files $team_rtl]
update_compile_order -fileset sources_1

# Apply the checked interface mapping to a generated local copy.
source [file join $root scripts adapt_integration.tcl]
set adapted_script [file join $project_dir design_1_adapted.tcl]
adapt_integration $design_script $adapted_script
source $adapted_script
set bd [get_files -quiet design_1.bd]
if {[llength $bd] != 1} { error "Block design design_1.bd was not created." }
validate_bd_design
generate_target all $bd
set wrapper [make_wrapper -files $bd -top]
add_files -norecurse -fileset sources_1 $wrapper
set_property top design_1_wrapper [get_filesets sources_1]
add_files -norecurse -fileset constrs_1 $constraints
add_files -norecurse -fileset sim_1 $testbenches
set_property file_type {VHDL 2008} [get_files $testbenches]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Project created: [file join $project_dir $project_name.xpr]"
puts "Next: validate the block design and run synthesis/implementation in Vivado."
