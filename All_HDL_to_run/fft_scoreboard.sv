`timescale 1ns/1ps
`include "fft_pkg.sv"
import fft_pkg::*;

class scoreboard;

  mailbox #(frame_item) mbx_exp;
  mailbox #(out_frame)  mbx_act;
  int frame_latency[S];
  virtual fft_if vif;

  function new(mailbox #(frame_item) mbx_exp,
               mailbox #(out_frame)  mbx_act,
               virtual fft_if         vif);
    this.mbx_exp = mbx_exp;
    this.mbx_act = mbx_act;
    this.vif     = vif;
  endfunction

  task run();
    // === All declarations first ===
    frame_item     tr;
    out_frame      of;
    int            current_seed_chk = 0;
    int            k, min_lat, max_lat, t, lat;
    logic signed [11:0] exp_r_code;
    logic signed [11:0] exp_i_code;

    // === Main loop ===
    while (current_seed_chk < S) begin
      mbx_exp.get(tr);
      mbx_act.get(of);

      // Correct latency definition
      lat = of.first_out_cyc - tr.start_cyc;
      frame_latency[current_seed_chk] = lat;

      $display("==== Seed %0d ====", current_seed_chk);
      $display("Latency seed %0d = %0d cycles", current_seed_chk, lat);

      foreach (of.out_r[idx]) begin
        k = bin_map[idx];

        // Expected fixed‑point codes
        exp_r_code = real_to_fxp(tr.exp_r[k], OUT_FRAC);
        exp_i_code = real_to_fxp(tr.exp_i[k], OUT_FRAC);

        if (!fxp_equal_tol(of.out_r[idx], exp_r_code, LSB_TOL) ||
            !fxp_equal_tol(of.out_i[idx], exp_i_code, LSB_TOL)) begin
          $display(
            "time : %0d FAIL seed %0d bin %0d: got %0d + %0di [%.4f, %.4f], exp %0d + %0di [%.4f, %.4f]",
            $time,current_seed_chk, k,
            of.out_r[idx], of.out_i[idx],
            fxp_to_real(of.out_r[idx], OUT_FRAC),
            fxp_to_real(of.out_i[idx], OUT_FRAC),
            exp_r_code, exp_i_code,
            fxp_to_real(exp_r_code, OUT_FRAC),
            fxp_to_real(exp_i_code, OUT_FRAC)
          );
        end else begin
          $display(
            "time : %0d PASS seed %0d bin %0d: %0d + %0di [%.4f, %.4f]",
            $time,current_seed_chk, k,
            of.out_r[idx], of.out_i[idx],
            fxp_to_real(of.out_r[idx], OUT_FRAC),
            fxp_to_real(of.out_i[idx], OUT_FRAC)
          );
        end
      end

      // Update handshake for driver
      vif.out_seed_done = current_seed_chk;
      current_seed_chk++;
    end

    // Summary latencies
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
  endtask
endclass
