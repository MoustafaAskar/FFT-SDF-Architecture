`timescale 1ns/1ps
`include "fft_pkg.sv"
import fft_pkg::*;

class driver;

  virtual fft_if vif;
  mailbox #(frame_item) mbx_in;

  function new(virtual fft_if vif, mailbox #(frame_item) mbx_in);
    this.vif    = vif;
    this.mbx_in = mbx_in;
  endfunction

  task run();
    frame_item tr;
    int s, i;

    // Initial reset
    vif.rst       <= 1;
    vif.in_valid  <= 0;
    vif.xr_in     <= '0;
    vif.xi_in     <= '0;
    repeat (4) @(posedge vif.clk);
    vif.rst <= 0;
    @(posedge vif.clk);

    // Stream S frames
    for (s = 0; s < S; s++) begin
      mbx_in.get(tr);

      // Mid‑run reset insertion
      if (s == RESET_SEED) begin
        wait (vif.out_seed_done == (s-1));
        vif.in_valid <= 0; vif.xr_in <= '0; vif.xi_in <= '0;
        @(posedge vif.clk);
        $display("---- Asserting mid-run reset before seed %0d at cycle %0d ----", s, vif.cyc);
        vif.rst <= 1;
        repeat (2) @(posedge vif.clk);
        vif.rst <= 0;
        @(posedge vif.clk);
        $display("---- Deasserted reset; resuming with seed %0d at cycle %0d ----", s, vif.cyc);
      end

      // === First sample of frame ===
      vif.in_valid <= 1;
      vif.xr_in    <= tr.in_r[0];
      vif.xi_in    <= tr.in_i[0];

      // Stamp exactly on the edge this beat is seen by the DUT
      @(posedge vif.clk);
      tr.start_cyc = vif.cyc;

      // Remaining N-1 samples
      for (i = 1; i < N; i++) begin
        vif.in_valid <= 1;
        vif.xr_in    <= tr.in_r[i];
        vif.xi_in    <= tr.in_i[i];
        @(posedge vif.clk);
      end

      // End of frame
      vif.in_valid <= 0;
    end
  endtask
endclass
