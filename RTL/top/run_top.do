# Compile
vlog -sv +acc +cover -covercells fft_stage1_sdf.sv fft_stage2_sdf.sv fft_stage3_sdf.sv fft_sdf_top.sv top_all_seeds.sv tb_fft_sdf_top_all.sv
# Simulate TB with coverage
vsim -voptargs=+acc work.tb_fft8_sdf_top_all -cover

# Waves: add everything at TB top; avoid deep wildcards that may fail
add wave *

# Save coverage on exit
coverage save tb_fft_sdf_top.ucdb -onexit

# Run
run -all

# Coverage Report
# vcover report tb_fft_sdf_top.ucdb -details -annotate -output FFT_TOP_coverage_report.txt
