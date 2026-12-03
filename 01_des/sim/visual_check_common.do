onerror {pause}
# A root launcher supplies des_project_root. Direct use requires cd into this stage.
if {![info exists des_project_root] || [file tail $des_project_root] ne "01_des"} {
    if {[file isdirectory [file join [pwd] rtl]]} {
        set des_project_root [file normalize [pwd]]
    } else {
        error "Use the package root launcher, or cd into 01_des first."
    }
}
cd $des_project_root
file mkdir [file join $des_project_root sim]
set des_work_dir [file join $des_project_root sim work]
puts "Project: $des_project_root"
puts "Library: $des_work_dir"
transcript file ""
transcript on
if {![file isdirectory $des_work_dir]} {vlib $des_work_dir}
vmap work $des_work_dir
vlog -sv -f rtl/files.f tb/$selected_test.sv
vsim -voptargs=+acc -onfinish stop work.$selected_test
view wave
catch {view transcript}
add wave -r sim:/$selected_test/*
run $run_ns ns
wave zoom full
puts "Test completed. ModelSim and Wave remain open; no text log is written."
