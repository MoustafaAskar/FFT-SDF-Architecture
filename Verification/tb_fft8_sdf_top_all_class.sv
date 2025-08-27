`timescale 1ns/1ps
`include "fft_if.sv"
`include "fft_pkg.sv"
`include "fft_env.sv"

module tb_fft8_sdf_top_all_class;
  

  // Clock
  logic clk = 0;
  always #5 clk = ~clk; // 100 MHz

  // Interface instance
  fft_if intf(clk);

  // DUT instance
  fft8_sdf_top dut (
    .clk       (clk),
    .rst       (intf.rst),
    .in_valid  (intf.in_valid),
    .xr_in     (intf.xr_in),
    .xi_in     (intf.xi_in),
    .out_valid (intf.out_valid),
    .yr_out    (intf.yr_out),
    .yi_out    (intf.yi_out)
  );

  // Environment handle
  env e;

  initial begin
    e = new(intf);
    e.build_stimulus();
    e.run();
  end

  // Assertion: no outputs during reset
  property no_out_during_rst;
    @(posedge clk) intf.rst |=> !intf.out_valid;
  endproperty
  assert property(no_out_during_rst)
    else $fatal("%0d out_valid asserted while rst=1 at cycle %0d",$time, intf.cyc);

endmodule
