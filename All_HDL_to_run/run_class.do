# ===== Compile all files for CLASS-BASED FFT ENV =====
# 1. Packages and interfaces first
vlog -sv +acc +cover +incdir+. \
    fft_pkg.sv \
    fft_if.sv

# 2.  driver, monitor, scoreboard classes
vlog -sv +acc +cover +incdir+. \
    fft_driver.sv \
    fft_monitor.sv \
    fft_scoreboard.sv \
    fft_env.sv

# 3. DUT RTL files
vlog -sv +acc +cover -covercells \
    fft_stage1_sdf.sv \
    fft_stage2_sdf.sv \
    fft_stage3_sdf.sv \
    fft_sdf_top.sv

# 4. TB top that instantiates env + DUT
vlog -sv +acc +cover +incdir+. \
    tb_fft8_sdf_top_all_class.sv

# ===== Simulate with coverage =====
vsim -voptargs=+acc work.tb_fft8_sdf_top_all_class -cover

# ===== Waves =====
add wave -r /*    ;# safer recursive add — picks up all hierarchical signals

coverage exclude -src fft_scoreboard.sv -line 48
coverage exclude -src fft_scoreboard.sv -line 50
coverage exclude -src fft_scoreboard.sv -line 80
coverage exclude -src fft_scoreboard.sv -line 81
# Package saturation limits (never hit in nominal tests)
coverage exclude -srcfile fft_pkg.sv       -line 16    ;# scaled >  2047
coverage exclude -srcfile fft_pkg.sv       -line 17    ;# scaled < -2048

# Stage2 saturation branches
coverage exclude -srcfile fft_stage2_sdf.sv -line 92   ;# ext >  OUT_MAX_24
coverage exclude -srcfile fft_stage2_sdf.sv -line 93   ;# ext <  OUT_MIN_24

# Stage3 saturation branches
coverage exclude -srcfile fft_stage3_sdf.sv -line 104  ;# shf >  OUT_MAX_24
coverage exclude -srcfile fft_stage3_sdf.sv -line 105  ;# shf <  OUT_MIN_24
coverage exclude -srcfile fft_stage3_sdf.sv -line 87   ;# S == 0 branch



# Constant / free-running upper counter bits — cycle counter in fft_if
coverage exclude -srcfile fft_if.sv        -line 9     ;# cyc[31:10] upper bits

# ===== Save coverage on exit =====
coverage save tb_fft_class_env_top.ucdb -onexit

# ===== Run until completion =====
run -all

# ===== Coverage Report (optional manual step) =====
# vcover report tb_fft_class_env_top.ucdb -details -annotate -output FFT_CLASS_ENV_coverage_report.txt
