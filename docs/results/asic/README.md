# SKY130 HD runs

Raw reports from LibreLane 3.0.19, for the three RM(1,5) decoders with one copy. The settings are in
[asic/config.yaml](../../../asic/config.yaml) and are the same for all three. Only the clock changes.

    asic/run.sh synth  rm_decoder_correlator 20     # synthesis and timing, clock of 20 ns
    asic/run.sh layout rm_decoder_correlator 20     # up to layout, DRC and LVS
    asic/collect.sh WORK_FOLDER/*                   # copies the reports here
    node asic/summary.mjs docs/results/asic         # prints the table

Folder names are design, step and clock in ns. In each folder:

- `synthesis_cells.rpt`: cells and area after synthesis
- `timing_all_corners.rpt`: timing at every corner
- `slowest_path.rpt`: the slowest path at the slow corner (100 C, 1.60 V)
- `metrics.json`: every number LibreLane recorded
- `layout.png`: only for layout runs

`netlist_simulation.txt` is the output of `tb/run_netlist.sh` on the netlists after layout.
