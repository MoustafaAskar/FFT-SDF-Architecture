# Compile
vlog -sv +acc +cover -covercells fft_stage2_sdf.sv stage2_all_seeds.sv tb_fft_stage2_all.sv

# Simulate TB with coverage
vsim -voptargs=+acc work.tb_fft_stage2_all -cover

# Waves: add everything at TB top; avoid deep wildcards that may fail
add wave *

# Save coverage on exit
coverage save fft_stage2_sdf.ucdb -onexit

# Run
run -all

# Coverage Report
# vcover report fft_stage2_sdf.ucdb -details -annotate -output stage_2_coverage_report.txt
