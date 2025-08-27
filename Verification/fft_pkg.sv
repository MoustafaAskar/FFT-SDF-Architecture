`timescale 1ns/1ps
package fft_pkg;
  parameter int N         = 8;
  parameter int S         = 100;
  parameter int IN_FRAC   = 6;
  parameter int OUT_FRAC  = 4;
  parameter int LSB_TOL   = 4;
  parameter int PIPELINE_LAT = 5 + 3 + 2;
  parameter int RESET_SEED   = S/2;

  int bin_map [N] = '{0,4,2,6,1,5,3,7};

  function automatic signed [11:0] real_to_fxp (input real val, input int frac_bits);
    int scaled;
    scaled = $rtoi(val * (1 << frac_bits));
    if (scaled >  2047) scaled =  2047;
    if (scaled < -2048) scaled = -2048;
    return scaled[11:0];
  endfunction

  function automatic real fxp_to_real (input signed [11:0] code, input int frac_bits);
    return $itor($signed(code)) / real'(1 << frac_bits);
  endfunction

  function automatic bit fxp_equal_tol (
    input signed [11:0] a, input signed [11:0] b, input int tol
  );
    int diff;
    diff = a - b;
    if (diff < 0) diff = -diff;
    return (diff <= tol);
  endfunction

  class frame_item;
    int seed_idx;
    bit signed [11:0] in_r [N];
    bit signed [11:0] in_i [N];
    real exp_r [N];
    real exp_i [N];
    int start_cyc;
  endclass

  class out_frame;
    int seed_idx;
    bit signed [11:0] out_r [N];
    bit signed [11:0] out_i [N];
    int first_out_cyc;
  endclass
endpackage
