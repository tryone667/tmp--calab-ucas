# Run in a fresh copy of perf/soc_verify/soc_axi/run_vivado.
if {[file exists project]} {error "Existing project, use a new build directory"}
set helper [file join [file dirname [file normalize [info script]]] check_route.tcl]
source create_project.tcl
set_property top soc_lite_top [get_filesets sources_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
set_property strategy Performance_Explore [get_runs impl_1]
if {[llength [get_files -of_objects [get_filesets constrs_1] -filter {NAME =~ *soc_lite_top.xdc}]] != 1} {
    error "Board XDC missing"
}
launch_runs impl_1 -to_step route_design -jobs 3
wait_on_run impl_1
if {![string match "route_design Complete*" [get_property STATUS [get_runs impl_1]]]} {
    error "Implementation failed"
}
open_run impl_1
source $helper
check_exp25 [pwd]
exit
