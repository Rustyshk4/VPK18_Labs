set selected_test tb_rom
set run_ns 2000
if {![info exists des_project_root] || [file tail $des_project_root] ne "01_des"} {
    set des_project_root [file normalize [pwd]]
}
do [file join $des_project_root sim visual_check_common.do]
