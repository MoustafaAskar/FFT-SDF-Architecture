`ifndef FFT_TYPES_SV
`define FFT_TYPES_SV

class frame_item;
  int tag;           // seed id
  int start_cyc;
  bit signed [11:0] in_r[]; // size N
  bit signed [11:0] in_i[];
  real              exp_r[]; // size N
  real              exp_i[];
  function new(int n=8);
    in_r  = new[n];
    in_i  = new[n];
    exp_r = new[n];
    exp_i = new[n];
  endfunction
endclass

class out_frame;
  int tag;
  int first_out_cyc;
  bit signed [11:0] out_r[];
  bit signed [11:0] out_i[];
  function new(int n=8);
    out_r = new[n];
    out_i = new[n];
  endfunction
endclass

`endif
