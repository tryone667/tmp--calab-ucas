set test_dir [file normalize [file dirname [info script]]]
create_project -force tlb_unit $test_dir/tlb_work -part xc7a200tfbg676-1
add_files $test_dir/../myCPU/tlb.v
add_files -fileset sim_1 $test_dir/tlb_tb.v
set_property top tlb_tb [get_filesets sim_1]
set_property xsim.simulate.runtime all [get_filesets sim_1]
set_property xsim.simulate.log_all_signals false [get_filesets sim_1]
launch_simulation
close_sim
close_project
