`timescale 1ns/1ps
interface fft_if (input logic clk);
  logic rst;
  logic in_valid;
  logic signed [11:0] xr_in, xi_in;
  logic out_valid;
  logic signed [11:0] yr_out, yi_out;

  int cyc;
  int out_seed_done; // shared handshake between producer & scoreboard

  always @(posedge clk) cyc <= cyc + 1;
endinterface
