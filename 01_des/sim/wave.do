# Interactive entry point from the ModelSim console: do sim/run.do
# No quit commands and no finish in interactive mode: signals remain loaded.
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
vlog -sv -f rtl/files.f tb/tb_des_demo.sv
vsim -voptargs=+acc -onfinish stop -wlf sim/des_demo.wlf work.tb_des_demo +trace_keys
view wave
catch {view transcript}
log -r sim:/tb_des_demo/*
add wave -divider {Control 100 MHz}
add wave -label CLK sim:/tb_des_demo/clk
add wave -label RESET sim:/tb_des_demo/rst
add wave -label START sim:/tb_des_demo/start
add wave -label READY sim:/tb_des_demo/ready
add wave -label BUSY sim:/tb_des_demo/busy
add wave -label DONE sim:/tb_des_demo/done
add wave -radix unsigned -label CASE sim:/tb_des_demo/test_number
add wave -divider {DES calculator inputs and output HEX}
add wave -radix hexadecimal -label KEY sim:/tb_des_demo/key
add wave -radix hexadecimal -label PLAINTEXT sim:/tb_des_demo/plaintext
add wave -radix hexadecimal -label ACCEPTED_KEY sim:/tb_des_demo/accepted_key
add wave -radix hexadecimal -label ACCEPTED_PLAINTEXT sim:/tb_des_demo/accepted_plaintext
add wave -radix hexadecimal -label EXPECTED sim:/tb_des_demo/expected_ciphertext
add wave -radix hexadecimal -label CIPHERTEXT sim:/tb_des_demo/ciphertext
add wave -label COMPARISON_VALID sim:/tb_des_demo/comparison_valid
add wave -label MATCH sim:/tb_des_demo/comparison_match
add wave -label ALL_DONE sim:/tb_des_demo/all_done
add wave -radix unsigned -label ELAPSED_CYCLES sim:/tb_des_demo/elapsed_cycles
add wave -divider {Initial permutation IP}
add wave -radix hexadecimal -label IP_L0_R0 sim:/tb_des_demo/ip_state
add wave -label IP_SEEN sim:/tb_des_demo/ip_seen
add wave -divider {Round snapshots HEX - valid when SEEN is 1}
for {set n 1} {$n <= 16} {incr n} {
    add wave -radix hexadecimal -label [format "LR%d" $n] [format {sim:/tb_des_demo/trace_round[%d]/state} $n]
}
for {set n 1} {$n <= 16} {incr n} {
    add wave -divider [format "Round %d details" $n]
    add wave -radix hexadecimal -label [format "K%d" $n] [format {sim:/tb_des_demo/k%d} $n]
    foreach {signal label radix} {left_half L hexadecimal right_half R hexadecimal valid_now VALID binary seen SEEN binary match MATCH binary} {
        add wave -radix $radix -label [format "%s%d" $label $n] [format {sim:/tb_des_demo/trace_round[%d]/%s} $n $signal]
    }
}
catch {configure wave -namecolwidth 220}
catch {configure wave -valuecolwidth 180}
catch {configure wave -timelineunits ns}
run 1 us
wave zoom full
puts "Demo stopped at 1 us; ModelSim stays open. MATCH is valid when COMPARISON_VALID=1."
puts "Results and round states are shown in Transcript and Wave. No text logs are written."
