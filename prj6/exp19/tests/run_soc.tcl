set origin [file normalize [file dirname [info script]]/../soc_verify/soc_axi/run_vivado]
cd $origin
source create_project.tcl
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
set_property xsim.simulate.runtime all [get_filesets sim_1]
launch_simulation
close_sim
close_project
