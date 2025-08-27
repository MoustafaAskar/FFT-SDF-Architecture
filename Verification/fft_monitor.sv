`timescale 1ns/1ps
`include "fft_pkg.sv"
import fft_pkg::*;

class monitor;

  virtual fft_if vif;
  mailbox #(out_frame) mbx_out;

  function new(virtual fft_if vif, mailbox #(out_frame) mbx_out);
    this.vif     = vif;
    this.mbx_out = mbx_out;
  endfunction

  task run();
    out_frame of;
    int count = 0;

    forever begin
      @(posedge vif.clk);
      if (vif.out_valid) begin
        if (count == 0) begin
          of = new;
          of.first_out_cyc = vif.cyc; // stamp on first output valid
        end
        of.out_r[count] = vif.yr_out;
        of.out_i[count] = vif.yi_out;
        count++;
        if (count == N) begin
          mbx_out.put(of);
          count = 0;
        end
      end
    end
  endtask
endclass
