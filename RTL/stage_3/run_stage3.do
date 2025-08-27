# Compile
vlog -sv +acc +cover -covercells fft_stage3_sdf.sv stage3_all_seeds.sv tb_fft_stage3_all.sv

# Simulate TB with coverage
vsim -voptargs=+acc work.tb_fft_stage3_all -cover

# Waves: add everything at TB top; avoid deep wildcards that may fail
add wave *

# Save coverage on exit
coverage save fft_s3_sdf.ucdb -onexit

# Run
run -all

# Coverage Report
# vcover report fft_s3_sdf.ucdb -details -annotate -output stage_3_coverage_report.txt
