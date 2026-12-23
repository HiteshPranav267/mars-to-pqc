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
- `layout.png`: only for the 20 ns layouts

`netlist_simulation.txt` is the output of `tb/run_netlist.sh` on the netlists after layout.

## Results

| Run | Clock ns | Cells | Cell area um2 | Die area um2 | Slack slow ns | Slack typical ns | Worst hold ns | DRC | LVS | Antenna | Slew warnings | Capacitance warnings |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| rm_decoder_butterfly-layout-13 | 13 | 2917 | 22841 | 47698 | -1.69 | 5.56 | 0.11 | 0 | 0 | 0 | 142 | 0 |
| rm_decoder_butterfly-layout-14.5 | 14.5 | 2920 | 22848 | 47698 | -0.17 | 6.96 | 0.11 | 0 | 0 | 0 | 154 | 0 |
| rm_decoder_butterfly-layout-15 | 15 | 2920 | 22848 | 47698 | 0.33 | 7.46 | 0.11 | 0 | 0 | 0 | 154 | 0 |
| rm_decoder_butterfly-layout-20 | 20 | 2920 | 22848 | 47698 | 5.33 | 12.46 | 0.11 | 0 | 0 | 0 | 154 | 0 |
| rm_decoder_butterfly-synth-20 | 20 | 1596 | 18374 | - | 7.02 | 13.20 | 0.03 | - | - | - | 1236 | 10 |
| rm_decoder_correlator-layout-15 | 15 | 621 | 5378 | 12994 | -0.06 | 7.35 | 0.11 | 0 | 0 | 0 | 11 | 0 |
| rm_decoder_correlator-layout-15.5 | 15.5 | 621 | 5378 | 12994 | 0.44 | 7.85 | 0.11 | 0 | 0 | 0 | 11 | 0 |
| rm_decoder_correlator-layout-20 | 20 | 621 | 5378 | 12994 | 4.94 | 12.35 | 0.11 | 0 | 0 | 0 | 11 | 0 |
| rm_decoder_correlator-synth-20 | 20 | 334 | 4297 | - | 5.72 | 12.79 | 0.03 | - | - | - | 59 | 0 |
| rm_decoder_parallel-layout-20 | 20 | 6339 | 53317 | 106936 | 12.91 | 14.18 | 0.10 | 0 | 0 | 0 | 37 | 0 |
| rm_decoder_parallel-layout-6 | 6 | 6402 | 53555 | 106936 | 0.19 | 2.95 | -0.24 | 0 | 0 | 0 | 37 | 1 |
| rm_decoder_parallel-layout-7 | 7 | 6370 | 53435 | 106936 | 1.19 | 3.78 | -0.16 | 0 | 0 | 0 | 37 | 0 |
| rm_decoder_parallel-layout-7.5 | 7.5 | 6339 | 53317 | 106936 | 1.71 | 4.18 | -0.20 | 0 | 0 | 0 | 37 | 0 |
| rm_decoder_parallel-layout-9 | 9 | 6339 | 53317 | 106936 | 3.21 | 5.38 | 0.10 | 0 | 0 | 0 | 37 | 0 |
| rm_decoder_parallel-synth-20 | 20 | 3298 | 43428 | - | 14.71 | 15.20 | 0.00 | - | - | - | 135 | 2 |

Slack below 0 means timing failed. "Slack" is setup slack. Slew and capacitance warnings are counted over all corners.
