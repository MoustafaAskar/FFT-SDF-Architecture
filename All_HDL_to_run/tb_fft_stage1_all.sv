`timescale 1ns/1ps
module tb_fft_stage1_all;

  localparam int N        = 8;
  localparam int S        = 100;
  localparam int IN_FRAC  = 6;   // Q6.6
  localparam int OUT_FRAC = 5;   // Q7.5
  localparam int LSB_TOL  = 3;

  // clock/reset
  logic clk, rst;
  initial clk = 0;
  always #5 clk = ~clk;

  // DUT I/O
  logic                     in_valid;
  logic signed [11:0]       xr_in, xi_in;
  logic                     out_valid;
  logic signed [11:0]       yr_out, yi_out;

  fft_stage1_sdf dut (
    .clk(clk), .rst(rst),
    .in_valid(in_valid),
    .xr_in(xr_in), .xi_in(xi_in),
    .out_valid(out_valid),
    .yr_out(yr_out), .yi_out(yi_out)
  );

  // helpers
  function automatic signed [11:0] real_to_fxp(real val, int frac_bits);
    int scaled;
    begin
      scaled = $rtoi(val * (1 << frac_bits));
      if (scaled >  2047) scaled =  2047;
      if (scaled < -2048) scaled = -2048;
      return scaled[11:0];
    end
  endfunction

  function automatic real fxp_to_real(signed [11:0] code, int frac_bits);
    return $itor($signed(code)) / real'(1 << frac_bits);
  endfunction

  function automatic bit fxp_equal_tol(signed [11:0] a, signed [11:0] b, int tol);
    int diff; begin diff = a - b; if (diff < 0) diff = -diff; return (diff <= tol); end
  endfunction

  // MATLAB‑provided data (rows 1..8 in natural bin order)
  `include "stage1_all_seeds.sv"

  // mapping from out_count -> MATLAB row index (0-based)
  int bin_map [N] = '{0,1,2,3,4,5,6,7};

  // bookkeeping
  int s, i;
  int out_count;
  // Global cycle counter
  int cyc = 0;
  always @(posedge clk) cyc++;

  // Track per-frame latency
  int  frame_start_cyc [S];
  int  frame_latency   [S];
  int  in_idx = 0;
  int  out_idx = 0;
  int  current_seed = 0;

  always @(posedge clk) begin
    // Detect frame start on input side
    if (in_valid && (in_idx % N == 0)) begin
      frame_start_cyc[current_seed] = cyc;
    end
    if (in_valid) in_idx++;

    // Detect first output of a frame
    if (out_valid && (out_idx % N == 0)) begin
      frame_latency[current_seed] = cyc - frame_start_cyc[current_seed];
      $display("Latency seed %0d = %0d cycles", current_seed, frame_latency[current_seed]);
      current_seed++;
    end
    if (out_valid) out_idx++;
  end


  initial begin
    // reset
    rst = 1;
    in_valid = 0;
    xr_in = '0; xi_in = '0;
    repeat (4) @(posedge clk);
    rst = 0;

    // loop over seeds back-to-back for continuous streaming
    out_count = 0;
    s = 0;
    i = 0;

    fork
      // drive inputs for all seeds without idle gap
      begin
        for (s = 0; s < S; s++) begin
          for (i = 0; i < N; i++) begin
            @(posedge clk);
            in_valid <= 1;
            xr_in <= real_to_fxp(in_r[s][i], IN_FRAC);
            xi_in <= real_to_fxp(in_i[s][i], IN_FRAC);
          end
        end
        // after last input
        @(posedge clk);
        in_valid <= 0;
        xr_in <= '0; xi_in <= '0;
      end

      // monitor outputs and check against expected
      begin
        automatic int current_seed = 0;
        int k;
        while (current_seed < S) begin
          @(posedge clk);
          if (out_valid) begin
            k = bin_map[out_count];
            if (!fxp_equal_tol(yr_out, real_to_fxp(exp_r_all[current_seed][k], OUT_FRAC), LSB_TOL) ||
                !fxp_equal_tol(yi_out, real_to_fxp(exp_i_all[current_seed][k], OUT_FRAC), LSB_TOL)) begin
              $display("FAIL seed %0d bin %0d: got %0d + %0di [%.4f, %.4f], exp %0d + %0di [%.4f, %.4f]",
                       current_seed, k, yr_out, yi_out,
                       fxp_to_real(yr_out, OUT_FRAC), fxp_to_real(yi_out, OUT_FRAC),
                       real_to_fxp(exp_r_all[current_seed][k], OUT_FRAC),
                       real_to_fxp(exp_i_all[current_seed][k], OUT_FRAC),
                       fxp_to_real(real_to_fxp(exp_r_all[current_seed][k], OUT_FRAC), OUT_FRAC),
                       fxp_to_real(real_to_fxp(exp_i_all[current_seed][k], OUT_FRAC), OUT_FRAC));
            end else begin
              $display("PASS seed %0d bin %0d: %0d + %0di [%.4f, %.4f]",
                       current_seed, k, yr_out, yi_out,
                       fxp_to_real(yr_out, OUT_FRAC), fxp_to_real(yi_out, OUT_FRAC));
            end

            out_count++;
            if (out_count == N) begin
              out_count = 0;
              current_seed++;
              if (current_seed < S)
                $display("==== Seed %0d ====", current_seed);
            end
          end
        end
        $display("==== All %0d seeds tested ====", S);
        $stop;
      end
    join
  end

endmodule
