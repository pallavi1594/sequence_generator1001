# =====================================================================
# wave_setup.tcl  --  clean waveform view for tb_top_seq (Vivado XSim)
#
# Use: set tb_top_seq as the simulation top, Run Behavioral Simulation,
# then in the Tcl Console:   source <path-to-repo>/sim/wave_setup.tcl
# and click Zoom Fit.
#
# Moore state: 0 IDLE  1 S1  2 S10  3 S100  4 S1001
# Mealy state: 0 IDLE  1 S1  2 S10  3 S100
# =====================================================================
set tb /tb_top_seq
set d  $tb/dut

restart
create_wave_config seq_detector_view

add_wave_divider "GENERATOR"
add_wave                 $d/step
add_wave -radix bin      $d/gen_sr
add_wave                 $d/bit_out

add_wave_divider "MOORE DETECTOR"
add_wave -radix unsigned $d/st_moore
add_wave                 $d/det_moore

add_wave_divider "MEALY DETECTOR"
add_wave -radix unsigned $d/st_mealy
add_wave                 $d/det_mealy

add_wave_divider "RESULT"
add_wave -radix bin      $d/last4
add_wave -radix hex      $d/count_bcd

run all
