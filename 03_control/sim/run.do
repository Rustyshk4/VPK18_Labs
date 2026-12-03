# From DES_lab4_control: do sim/run.do
onerror {pause}
# A root launcher supplies des_project_root. Direct use requires cd into this stage.
if {![info exists des_project_root] || [file tail $des_project_root] ne "03_control"} {
    if {[file isdirectory [file join [pwd] rtl]]} {
        set des_project_root [file normalize [pwd]]
    } else {
        error "Use the package root launcher, or cd into 03_control first."
    }
}
cd $des_project_root
file mkdir [file join $des_project_root sim]
set des_work_dir [file join $des_project_root sim work]
puts "Project: $des_project_root"
puts "Library: $des_work_dir"
if {![file isdirectory $des_work_dir]} {vlib $des_work_dir}
vmap work $des_work_dir
transcript file ""
transcript on
vlog -sv -f rtl/files.f tb/tb_des_packet_ctrl.sv
vsim -voptargs=+acc -onfinish stop work.tb_des_packet_ctrl
view wave
catch {view transcript}
add wave -divider {Control and packet settings}
add wave -radix ascii -label STATE sim:/tb_des_packet_ctrl/state_name
foreach signal {clk rst start_req ready busy done irq start_accept input_enable key_load key_ready} {
    add wave -label $signal sim:/tb_des_packet_ctrl/$signal
}
add wave -radix hexadecimal sim:/tb_des_packet_ctrl/key_config sim:/tb_des_packet_ctrl/packet_key
add wave -radix unsigned sim:/tb_des_packet_ctrl/count_config sim:/tb_des_packet_ctrl/packet_count sim:/tb_des_packet_ctrl/input_count sim:/tb_des_packet_ctrl/output_count
add wave -divider {Source and receiver handshakes}
foreach signal {in_valid core_ready input_accept core_valid out_ready output_accept force_stall} {
    add wave -label $signal sim:/tb_des_packet_ctrl/$signal
}
add wave -radix hexadecimal sim:/tb_des_packet_ctrl/in_data sim:/tb_des_packet_ctrl/out_data
add wave -divider {Restart conditions and errors}
add wave sim:/tb_des_packet_ctrl/fifo_empty sim:/tb_des_packet_ctrl/result_hi_pending
add wave -radix binary sim:/tb_des_packet_ctrl/error_set
add wave -radix unsigned sim:/tb_des_packet_ctrl/checks
add wave sim:/tb_des_packet_ctrl/all_done
catch {configure wave -namecolwidth 240}
catch {configure wave -valuecolwidth 180}
run 4 us
wave zoom full
