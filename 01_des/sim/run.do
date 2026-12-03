# Direct use: cd into 01_des, then do sim/run.do.
if {![info exists des_project_root] || [file tail $des_project_root] ne "01_des"} {
    set des_project_root [file normalize [pwd]]
}
if {![file exists [file join $des_project_root rtl files.f]]} {
    error "Use the root run_des.do launcher, or cd into 01_des first."
}
do [file join $des_project_root sim wave.do]
