# From 04_integration, do sim/run.do runs the full RAM test by default.
onerror {pause}
set des_run_mode full_ram
if {[info exists des_lab4_mode]} {
    set des_run_mode $des_lab4_mode
    unset des_lab4_mode
}
set des_project_root [file normalize [pwd]]
if {[file tail $des_project_root] eq "sim"} {
    set des_project_root [file dirname $des_project_root]
}
if {[file exists [file join $des_project_root 04_integration rtl des_regmap_wrapper.sv]]} {
    set des_project_root [file join $des_project_root 04_integration]
}
if {![file exists [file join $des_project_root rtl des_regmap_wrapper.sv]]} {
    error "cd into 04_integration or use the package root launcher."
}
cd $des_project_root
file mkdir [file join $des_project_root sim]
set des_library work
switch -- $des_run_mode {
    full_ram {
        set des_library work_full_ram
        set des_tb tb_des_avalon_full_ram
        set des_duration 150000
    }
    checks {
        set des_tb tb_des_avalon
        set des_duration 10000
    }
    demo {
        set des_tb tb_des_avalon_demo
        set des_duration 2000
    }
    default {error "Unknown Lab 4 simulation mode: $des_run_mode"}
}
set des_work_dir [file join $des_project_root sim $des_library]
puts "Project: $des_project_root"
puts "Library: $des_work_dir"
transcript file ""
transcript on
if {![file isdirectory $des_work_dir]} {vlib $des_work_dir}
vmap $des_library $des_work_dir
vlog -work $des_library -sv +incdir+tb -f rtl/files.f [file join tb ${des_tb}.sv]
vsim -voptargs=+acc -onfinish stop -wlf [file join sim ${des_tb}.wlf] $des_library.$des_tb
view wave
catch {view transcript}
set des_wave sim:/$des_tb
if {$des_run_mode eq "full_ram"} {
    proc des_show_block {block} {
        if {![regexp {^[0-9]{1,3}$} $block]} {error "Use a block index from 0 to 255."}
        scan $block %d index
        if {$index > 255} {error "Use a block index from 0 to 255."}
        set tb sim:/tb_des_avalon_full_ram
        if {[examine -radix unsigned $tb/all_done] != 1} {error "Wait for the full RAM test to finish."}
        set key [examine -radix hexadecimal $tb/dut/packet_key]
        set input [examine -radix hexadecimal [format {%s/ram_blocks[%d]} $tb $index]]
        set output [examine -radix hexadecimal [format {%s/cipher_blocks[%d]} $tb $index]]
        puts [format {BLOCK %03d RAM LO=0x%04X HI=0x%04X KEY=%s PLAINTEXT=%s CIPHERTEXT=%s} \
            $index [expr {0x1000 + 8*$index}] [expr {0x1004 + 8*$index}] $key $input $output]
    }
    add wave -divider {Full RAM packet progress}
    foreach signal {phase ram_written ram_verified results_matched} {
        add wave -radix unsigned $des_wave/$signal
    }
    foreach signal {irq all_done} {add wave $des_wave/$signal}
    foreach signal {input_count output_count fifo_count} {
        add wave -radix unsigned $des_wave/dut/$signal
    }
    foreach signal {start_req ready busy done fifo_full fifo_empty} {
        add wave $des_wave/dut/$signal
    }
    add wave -divider {Live datapath - sample on rising CLK}
    add wave -label CLK $des_wave/clk
    set ram_to_des {RAM to DES core}
    add wave -group $ram_to_des -label RAM_DOUT_DES_DIN -radix hexadecimal $des_wave/dut/input_data
    add wave -group $ram_to_des -label DES_IN_VALID $des_wave/dut/input_valid

    set des_to_fifo {DES core to FIFO}
    add wave -group $des_to_fifo -label DES_DOUT_FIFO_DIN -radix hexadecimal $des_wave/dut/output_data
    add wave -group $des_to_fifo -label DES_OUT_VALID $des_wave/dut/core_valid

    add wave -divider {Avalon WORD address and data}
    foreach signal {address writedata readdata} {
        add wave -radix hexadecimal -label avalon_$signal $des_wave/avalon/$signal
    }
    foreach signal {write read waitrequest readdatavalid} {
        add wave -label avalon_$signal $des_wave/avalon/$signal
    }
    set fifo_group {Result path - DES to FIFO to Avalon}
    foreach signal {core_valid fifo_pop result_pending} {
        add wave -group $fifo_group $des_wave/dut/$signal
    }
    foreach signal {output_data fifo_data result_lo_data result_hi_data} {
        add wave -group $fifo_group -radix hexadecimal $des_wave/dut/$signal
    }
    add wave -group $fifo_group -label DES_000 -radix hexadecimal [format {%s/cipher_blocks[0]} $des_wave]
    add wave -divider {DES values in HEX}
    add wave -label KEY -radix hexadecimal $des_wave/dut/packet_key
    foreach signal {plaintext ciphertext expected_ciphertext} {
        add wave -radix hexadecimal $des_wave/$signal
    }
    set round_group {Block 000 - DES rounds}
    add wave -group $round_group -label IP_L0_R0 -radix hexadecimal $des_wave/first_ip_state
    add wave -group $round_group -label IP_SEEN $des_wave/first_ip_seen
    for {set round 1} {$round <= 16} {incr round} {
        set round_path [format {%s/first_round[%d]} $des_wave $round]
        foreach {signal label} {subkey K left_half L right_half R} {
            add wave -group $round_group -radix hexadecimal -label [format {%s%02d} $label $round] $round_path/$signal
        }
        add wave -group $round_group -label [format {ROUND_%02d_SEEN} $round] $round_path/seen
    }
    add wave -group $round_group -label AFTER_FP -radix hexadecimal $des_wave/first_core_ciphertext
    add wave -group $round_group -label FP_SEEN $des_wave/first_cipher_seen
    add wave -divider {RAM readback and ciphertext read from FIFO - HEX}
    for {set block 0} {$block < 256} {incr block} {
        set first [expr {($block / 32) * 32}]
        set group [format {Blocks %03d-%03d} $first [expr {$first + 31}]]
        add wave -group $group -radix hexadecimal -label [format { RAM_%03d} $block] \
            [format {%s/ram_blocks[%d]} $des_wave $block]
        add wave -group $group -radix hexadecimal -label [format { DES_%03d} $block] \
            [format {%s/cipher_blocks[%d]} $des_wave $block]
    }
    catch {configure wave -namecolwidth 230}
    catch {configure wave -valuecolwidth 180}
    puts "PHASE: 1 RAM write; 2 RAM readback; 3 encrypt; 4 compare ciphertexts; 5 PASS."
    run $des_duration ns
    wave zoom full
    catch {WaveRestoreCursors [list [list {Cursor 1} "$des_duration ns" 0]]}
    puts {Use des_show_block 0 .. des_show_block 255 to copy a pair from Transcript.}
    return
}
log -r $des_wave/*
add wave -divider {Control and packet status}
add wave -label CLK $des_wave/clk
add wave -label RESET $des_wave/rst
add wave -radix unsigned -label PHASE $des_wave/phase
foreach {signal label} {soft_reset SOFT_RESET start_req START ready READY busy BUSY done DONE start_accept START_ACCEPT key_load KEY_LOAD key_ready KEY_READY} {
    add wave -label $label $des_wave/dut/$signal
}
add wave -label IRQ $des_wave/irq
add wave -label ALL_DONE $des_wave/all_done
add wave -radix unsigned -label CHECKS $des_wave/checks
add wave -divider {Calculator values HEX}
if {$des_run_mode eq "demo"} {
    foreach signal {KEY PLAINTEXT EXPECTED CIPHERTEXT} {
        add wave -label $signal -radix hexadecimal $des_wave/[string tolower $signal]
    }
    add wave -label MATCH $des_wave/match
} else {
    foreach signal {demo_key shown_plaintext shown_expected shown_ciphertext} {
        add wave -radix hexadecimal $des_wave/$signal
    }
    add wave $des_wave/result_match $des_wave/result_seen $des_wave/result_matches
    for {set n 0} {$n<11} {incr n} {
        add wave -radix hexadecimal -label [format RESULT_%d $n] [format {%s/result_words[%d]} $des_wave $n]
    }
}
add wave -divider {Avalon WORD address and 32-bit data}
foreach signal {address byteenable writedata readdata response} {
    add wave -radix hexadecimal -label avalon_$signal $des_wave/avalon/$signal
}
foreach signal {read write waitrequest readdatavalid writeresponsevalid} {
    add wave -label avalon_$signal $des_wave/avalon/$signal
}
add wave -divider {RAM to DES and DES to FIFO}
foreach signal {ram_core_read input_valid core_valid fifo_full fifo_empty fifo_pop result_pending result_available} {
    add wave $des_wave/dut/$signal
}
foreach signal {input_count output_count packet_count fifo_count ram_core_addr} {
    add wave -radix unsigned $des_wave/dut/$signal
}
foreach signal {packet_key input_data output_data fifo_data error_flags} {
    add wave -radix hexadecimal $des_wave/dut/$signal
}
catch {configure wave -namecolwidth 230}
catch {configure wave -valuecolwidth 180}
catch {configure wave -timelineunits ns}
run $des_duration ns
wave zoom full
puts "Simulation interval complete. GUI, Transcript and Wave stay open."
puts "PHASE demo: 1 reset, 2 load, 3 release, 4 encrypt, 5 read, 6 PASS."
