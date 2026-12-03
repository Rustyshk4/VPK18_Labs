# Start from the package root. Does not depend on ModelSim info script semantics.
set des_bundle_root ""
foreach des_candidate [list [pwd] [file dirname [pwd]] [file dirname [file dirname [pwd]]]] {
    if {[file isdirectory [file join $des_candidate 01_des rtl]] &&
         [file isdirectory [file join $des_candidate 02_registers generated]] &&
         [file isdirectory [file join $des_candidate 03_control rtl]]} {
        set des_bundle_root [file normalize $des_candidate]
        break
    }
}
if {$des_bundle_root eq ""} {
    error "Open the DES_current_visual folder with cd, then run this script."
}
set des_project_root [file join $des_bundle_root 02_registers]
do [file join $des_project_root sim run.do]
