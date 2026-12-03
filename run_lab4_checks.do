# Start from the package root; ModelSim info script is not required.
set des_bundle_root ""
foreach des_candidate [list [pwd] [file dirname [pwd]] [file dirname [file dirname [pwd]]]] {
    if {[file exists [file join $des_candidate 04_integration rtl des_regmap_wrapper.sv]]} {
        set des_bundle_root [file normalize $des_candidate]
        break
    }
}
if {$des_bundle_root eq ""} {error "cd into DES_current_visual, then run this launcher."}
set des_project_root [file join $des_bundle_root 04_integration]
set des_lab4_mode checks
do [file join $des_project_root sim run.do]
