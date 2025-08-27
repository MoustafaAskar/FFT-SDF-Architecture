# Compile
vlog -sv +acc +cover -covercells fft_stage1_sdf.sv stage1_all_seeds.sv tb_fft_stage1_all.sv

# Simulate TB with coverage
vsim -voptargs=+acc work.tb_fft_stage1_all -cover

# Waves: add everything at TB top; avoid deep wildcards that may fail
add wave *

# Save coverage on exit
coverage save fft_stage1_sdf.ucdb -onexit

# Run
run -all

# Coverage Report
# vcover report fft_stage1_sdf.ucdb -details -annotate -output stage_1_coverage_report.txt
