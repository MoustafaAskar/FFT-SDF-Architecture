// tb_fft8_sdf_top_all.sv
`timescale 1ns/1ps

module tb_fft8_sdf_top_all;

  // ----------------------------------------
  // Parameters
  // ----------------------------------------
  localparam int N         = 8;
  localparam int S         = 100;
  localparam int IN_FRAC   = 6;   // Q6.6
  localparam int OUT_FRAC  = 4;   // Q8.4
  localparam int LSB_TOL   = 4;   // tolerance (LSBs at OUT_FRAC)
  localparam int PIPELINE_LAT = 5 + 3 + 2;

  // Choose where to inject the mid-run reset (between seed RESET_SEED-1 and RESET_SEED)
  localparam int RESET_SEED = S/2;

  // ----------------------------------------
  // Clock / reset
  // ----------------------------------------
  logic clk = 0, rst;
  always #5 clk = ~clk; // 100 MHz

  // ----------------------------------------
  // DUT I/O
  // ----------------------------------------
  logic                   in_valid;
  logic signed [11:0]     xr_in, xi_in;
  logic                   out_valid;
  logic signed [11:0]     yr_out, yi_out;

  // ----------------------------------------
  // DUT instantiation
  // ----------------------------------------
  fft8_sdf_top dut (
    .clk      (clk),
    .rst      (rst),
    .in_valid (in_valid),
    .xr_in    (xr_in),
    .xi_in    (xi_in),
    .out_valid(out_valid),
    .yr_out   (yr_out),
    .yi_out   (yi_out)
  );

  // ----------------------------------------
  // MATLAB‑exported arrays (natural bin order)
  // ----------------------------------------
  `include "top_all_seeds.sv" // in_r_top, in_i_top, exp_r_top, exp_i_top

  // ----------------------------------------
  // Helper functions
  // ----------------------------------------
  function automatic signed [11:0] real_to_fxp (input real val, input int frac_bits);
    int scaled;
    begin
      scaled = $rtoi(val * (1 << frac_bits));
      if (scaled >  2047) scaled =  2047;
      if (scaled < -2048) scaled = -2048;
      return scaled[11:0];
    end
  endfunction

  function automatic real fxp_to_real (input signed [11:0] code, input int frac_bits);
    return $itor($signed(code)) / real'(1 << frac_bits);
  endfunction

  function automatic bit fxp_equal_tol (
    input signed [11:0] a, input signed [11:0] b, input int tol
  );
    int diff;
    begin
      diff = a - b;
      if (diff < 0) diff = -diff;
      return (diff <= tol);
    end
  endfunction

  // ----------------------------------------
  // Bin map (stream -> natural bin)
  // ----------------------------------------
  int bin_map [N] = '{0,4,2,6,1,5,3,7};

  // ----------------------------------------
  // Cycle counter and per-seed timestamps
  // ----------------------------------------
  int cyc = 0;
  always @(posedge clk) cyc++;

  int frame_start_cyc [S];
  int frame_latency   [S];

  // Handshake from consumer: last fully-checked seed index
  int out_seed_done = -1;

  // Optional sanity: no outputs during reset
  property no_out_during_rst; @(posedge clk) rst |-> !out_valid; endproperty
  assert property(no_out_during_rst)
    else $error("out_valid asserted while rst=1 at cycle %0d", cyc);

  // ----------------------------------------
  // Producer: continuous streaming with a safe mid‑run reset
  // ----------------------------------------
  initial begin : producer
    int s, i;
    rst      = 1;
    in_valid = 0;
    xr_in    = '0;
    xi_in    = '0;
    repeat (4) @(posedge clk);
    rst = 0;
    @(posedge clk);

    for (s = 0; s < S; s++) begin

      // Inject a reset only when the PREVIOUS frame's outputs are fully drained
      if (s == RESET_SEED) begin
        // Wait until consumer finishes seed s-1 (all N outputs checked)
        wait (out_seed_done == (s-1));
        // Idle inputs, then pulse reset
        in_valid <= 0;
        xr_in    <= '0;
        xi_in    <= '0;
        @(posedge clk);
        $display("---- Asserting mid-run reset before seed %0d at cycle %0d ----", s, cyc);
        rst <= 1;
        repeat (2) @(posedge clk);
        rst <= 0;
        @(posedge clk);
        $display("---- Deasserted reset; resuming with seed %0d at cycle %0d ----", s, cyc);
      end

      // Drive frame s (back-to-back streaming except around the reset window)
      in_valid <= 1;
      xr_in    <= real_to_fxp(in_r_top[s][0], IN_FRAC);
      xi_in    <= real_to_fxp(in_i_top[s][0], IN_FRAC);
      @(posedge clk);
      frame_start_cyc[s] = cyc;

      for (i = 1; i < N; i++) begin
        in_valid <= 1;
        xr_in    <= real_to_fxp(in_r_top[s][i], IN_FRAC);
        xi_in    <= real_to_fxp(in_i_top[s][i], IN_FRAC);
        @(posedge clk);
      end
      in_valid <= 0; // end-of-frame
      // No extra idle — preserve original continuous streaming behavior
    end

    in_valid <= 0;
    xr_in    <= '0;
    xi_in    <= '0;
  end

  // ----------------------------------------
  // Consumer
  // ----------------------------------------
  initial begin : consumer
    int current_seed_chk = 0;
    int out_count        = 0;
    int k;
    int min_lat, max_lat;
    int t;
    int lat;

    @(negedge rst); // initial deassert

    while (current_seed_chk < S) begin
      @(posedge clk);
      if (out_valid) begin
        if (out_count == 0) begin
          lat = cyc - frame_start_cyc[current_seed_chk];
          frame_latency[current_seed_chk] = lat;
          $display("==== Seed %0d ====", current_seed_chk);
          $display("Latency seed %0d = %0d cycles", current_seed_chk, lat);
        end

        k = bin_map[out_count];

        if (!fxp_equal_tol(yr_out,
                           real_to_fxp(exp_r_top[current_seed_chk][k], OUT_FRAC),
                           LSB_TOL) ||
            !fxp_equal_tol(yi_out,
                           real_to_fxp(exp_i_top[current_seed_chk][k], OUT_FRAC),
                           LSB_TOL)) begin
          $display("FAIL seed %0d bin %0d: got %0d + %0di [%.4f, %.4f], exp %0d + %0di [%.4f, %.4f]",
                   current_seed_chk, k,
                   yr_out, yi_out,
                   fxp_to_real(yr_out, OUT_FRAC), fxp_to_real(yi_out, OUT_FRAC),
                   real_to_fxp(exp_r_top[current_seed_chk][k], OUT_FRAC),
                   real_to_fxp(exp_i_top[current_seed_chk][k], OUT_FRAC),
                   fxp_to_real(real_to_fxp(exp_r_top[current_seed_chk][k], OUT_FRAC), OUT_FRAC),
                   fxp_to_real(real_to_fxp(exp_i_top[current_seed_chk][k], OUT_FRAC), OUT_FRAC));
        end else begin
          $display("PASS seed %0d bin %0d: %0d + %0di [%.4f, %.4f]",
                   current_seed_chk, k,
                   yr_out, yi_out,
                   fxp_to_real(yr_out, OUT_FRAC), fxp_to_real(yi_out, OUT_FRAC));
        end

        out_count++;
        if (out_count == N) begin
          out_count = 0;
          // Tell the producer this frame is fully drained on the output side
          out_seed_done = current_seed_chk;
          current_seed_chk++;
        end
      end
    end

    min_lat = frame_latency[0];
    max_lat = frame_latency[0];
    for (t = 1; t < S; t++) begin
      if (frame_latency[t] < min_lat) min_lat = frame_latency[t];
      if (frame_latency[t] > max_lat) max_lat = frame_latency[t];
    end
    $display("Latency expected (pipeline) ~ %0d cycles, observed min=%0d, max=%0d",
             PIPELINE_LAT, min_lat, max_lat);
    $display("==== All %0d seeds tested ====", S);
    $stop;
  end

endmodule