# From the DES_lab3_teacher directory: do sim/run.do
onerror {pause}
# A root launcher supplies des_project_root. Direct use requires cd into this stage.
if {![info exists des_project_root] || [file tail $des_project_root] ne "02_registers"} {
    if {[file isdirectory [file join [pwd] rtl]]} {
        set des_project_root [file normalize [pwd]]
    } else {
        error "Use the package root launcher, or cd into 02_registers first."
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
vlog -sv rtl/avalon_mm_intf.sv generated/des_regs_pkg.sv generated/des_regs.sv rtl/des_regmap_wrapper.sv tb/tb_des_regs.sv
vsim -voptargs=+acc -onfinish stop work.tb_des_regs
view wave
catch {view transcript}
add wave sim:/tb_des_regs/clk sim:/tb_des_regs/rst
add wave -radix hexadecimal sim:/tb_des_regs/avalon_address sim:/tb_des_regs/avalon_writedata sim:/tb_des_regs/avalon_readdata sim:/tb_des_regs/avalon_byteenable
add wave sim:/tb_des_regs/avalon_read sim:/tb_des_regs/avalon_write sim:/tb_des_regs/avalon_waitrequest sim:/tb_des_regs/avalon_readdatavalid sim:/tb_des_regs/avalon_writeresponsevalid
add wave sim:/tb_des_regs/busy sim:/tb_des_regs/set_error
add wave -radix unsigned sim:/tb_des_regs/checks
add wave sim:/tb_des_regs/soft_reset sim:/tb_des_regs/start_req
add wave -radix hexadecimal sim:/tb_des_regs/key sim:/tb_des_regs/block_count sim:/tb_des_regs/error_flags
run 3 us
wave zoom full
