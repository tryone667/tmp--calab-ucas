# exp24 D-Cache hit latency candidate

The exp23 CPU is copied here with one optimization in `myCPU/dcache.v`. Cache size, line width, replacement policy, writeback, bypass coherence, and CACOP behavior are unchanged.

## Change

On acceptance of a cacheable data request, D-Cache now looks up the tag immediately. A hit prepares the load result or merges the store on that clock edge and enters the response state. exp23 first entered `S_LOOKUP` and used a later edge to determine the hit. This removes one state cycle from the hit path. Misses and uncached accesses retain their existing lookup, fill, and bypass path.

The tag compare, way selection, and read selection now sit on the request acceptance path, which can increase combinational delay. Simulation shows improved scores. FPGA timing has not been checked.

## Vivado simulation

Prepare `func/obj/inst_ram.coe`, `inst_ram.mif`, `test.meta`, and `gettrace/golden_trace_coremark.txt` plus `golden_trace_dhrystone.txt` using the perf build instructions. In Vivado 2019.2, open `perf/soc_verify/soc_axi/run_vivado`, run `source create_project.tcl` in the Tcl console, and open `project/loongson.xpr`. The project adds `../../../myCPU`, which resolves to `prj7/exp24/myCPU`. Confirm the AXI RAM COE path resolves to the perf image. Run Simulation, then Run Behavioral Simulation.

Set `PERF_SIM_BENCH` to 0 in `perf/soc_verify/soc_axi/testbench/mycpu_tb.v` for CoreMark or 1 for Dhrystone, save, then relaunch behavioral simulation. PASS includes a `PERF TEST PASS` line and `PASS!!!`. The monitor also verifies benchmark checksums and each traced register writeback. `PERF_SIM_DISPLAY 0` shows the absolute score. Set it to 1 for the per-MHz display.

## Results

Vivado 2019.2, perf AXI SoC, fixed RAM read latency 25 cycles and write latency 3 cycles. Both scores below are normalized per MHz.

| Version | CoreMark/MHz | Dhrystone DMIPS/MHz |
| --- | ---: | ---: |
| exp23 baseline | 0.94 | 0.30 |
| exp24 candidate | 0.98 | 0.32 |

Both benchmarks passed checksum and writeback trace checks on both versions. Candidate CoreMark used 1,025,308 CPU cycles and matched 446,998 writebacks. Dhrystone used 35,911 cycles and matched 6,831 writebacks.

These runs used the existing perf image and traces, not a freshly rebuilt image. FPGA synthesis and timing still need review.
