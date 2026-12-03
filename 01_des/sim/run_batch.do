# Legacy entry point, GUI only.
if {![info exists des_project_root]} {set des_project_root [file normalize [pwd]]}
do [file join $des_project_root sim run_core_check.do]
