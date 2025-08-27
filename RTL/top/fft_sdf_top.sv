// fft8_sdf_top.sv
`timescale 1ns/1ps
module fft8_sdf_top
#(
  parameter int IN_W     = 12,
  parameter int OUT_W    = 12,
  parameter int IN_FRAC  = 5,   // Q7.5 at input
  parameter int OUT_FRAC = 4    // Q8.4 at final output
)(
  input  logic                   clk,
  input  logic                   rst,

  input  logic                   in_valid,
  input  logic signed [IN_W-1:0] xr_in,
  input  logic signed [IN_W-1:0] xi_in,

  output logic                   out_valid,
  output logic signed [OUT_W-1:0] yr_out,
  output logic signed [OUT_W-1:0] yi_out
);

  // Stage 1 -> Stage 2 wires (Q7.5 externally, internal carriers widen inside stages)
  logic                   v1;
  logic signed [11:0]     r1, i1;

  // Stage 2 -> Stage 3 wires (Q7.5)
  logic                   v2;
  logic signed [11:0]     r2, i2;

  // Stage 3 -> Top output (Q8.4)
  logic                   v3;
  logic signed [11:0]     r3, i3;

  // Stage 1
  fft_stage1_sdf u_s1 (
    .clk      (clk),
    .rst      (rst),
    .in_valid (in_valid),
    .xr_in    (xr_in),
    .xi_in    (xi_in),
    .out_valid(v1),
    .yr_out   (r1),
    .yi_out   (i1)
  );

  // Stage 2
  fft_stage2_sdf u_s2 (
    .clk      (clk),
    .rst      (rst),
    .in_valid (v1),
    .xr_in    (r1),
    .xi_in    (i1),
    .out_valid(v2),
    .yr_out   (r2),
    .yi_out   (i2)
  );

  // Stage 3
  fft_stage3_sdf u_s3 (
    .clk      (clk),
    .rst      (rst),
    .in_valid (v2),
    .xr_in    (r2),
    .xi_in    (i2),
    .out_valid(v3),
    .yr_out   (r3),
    .yi_out   (i3)
  );

  // Top outputs
  assign out_valid = v3;
  assign yr_out    = r3;
  assign yi_out    = i3;

endmodule
