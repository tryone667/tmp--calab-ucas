# Run after route_design with the implementation open in Vivado 2019.2.
# Keep the course constraints. Do not program hardware from this script.
proc check_exp25 {dir} {
    set cpu [get_clocks cpu_clk_clk_pll]
    set timer [get_clocks timer_clk_clk_pll]
    foreach {clock period} [list $cpu 20.0 $timer 10.0] {
        if {[llength $clock] != 1 || abs([get_property PERIOD $clock]-$period)>0.001} {
            error "Unexpected clock $clock (expected period $period ns)"
        }
    }
    if {[llength [get_ports]] != 87} { error "Unexpected board port count" }
    foreach port [get_ports] {
        if {[get_property PACKAGE_PIN $port] eq "" || [get_property IOSTANDARD $port] ne "LVCMOS33"} {
            error "Missing board constraint on $port"
        }
    }
    report_timing_summary -max_paths 10 -file [file join $dir timing.rpt]
    report_drc -file [file join $dir drc.rpt]
    report_utilization -file [file join $dir utilization.rpt]
    report_route_status -file [file join $dir routing.rpt]
    foreach kind {max min} {
        set path [get_timing_paths -delay_type $kind -max_paths 1]
        if {![llength $path]} { error "No $kind timing path" }
        set slack [get_property SLACK $path]
        puts "EXP25 $kind slack $slack ns"
        if {$slack < 0} { error "Timing violation, inspect timing.rpt" }
    }
    set fd [open [file join $dir timing.rpt] r]
    set summary [read $fd]
    close $fd
    if {![string match "*All user specified timing constraints are met.*" $summary]} {
        error "Review timing.rpt before generating a bitstream"
    }
    puts "EXP25 checks passed for CPU 50 MHz and timer 100 MHz"
    write_bitstream [file join $dir exp25_50MHz.bit]
}
