set selected_test tb_des_verify
set run_ns 4000
if {![info exists des_project_root] || [file tail $des_project_root] ne "01_des"} {
    set des_project_root [file normalize [pwd]]
}
do [file join $des_project_root sim visual_check_common.do]
