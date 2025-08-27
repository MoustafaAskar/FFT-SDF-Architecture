`timescale 1ns/1ps
`include "fft_pkg.sv"
`include "fft_driver.sv"
`include "fft_monitor.sv"
`include "fft_scoreboard.sv"
  import fft_pkg::*;
class env;

  virtual fft_if vif;

  // Components
  driver      drv;
  monitor     mon;
  scoreboard  sb;

  // Mailboxes
  mailbox #(frame_item) mbx_drv;
  mailbox #(frame_item) mbx_sb_exp;
  mailbox #(out_frame)  mbx_mon;

  function new(virtual fft_if vif);
    this.vif = vif;
    mbx_drv    = new();
    mbx_sb_exp = new();
    mbx_mon    = new();
    drv = new(vif, mbx_drv);
    mon = new(vif, mbx_mon);
    sb  = new(mbx_sb_exp, mbx_mon, vif);
  endfunction

  task build_stimulus();
    // This is where i feed in the stimulus from include file
    // top_all_seeds.sv arrays:
    `include "top_all_seeds.sv"
    frame_item tr;
    for (int s = 0; s < S; s++) begin
      tr = new();
      tr.seed_idx = s;
      for (int i = 0; i < N; i++) begin
        tr.in_r[i]  = real_to_fxp(in_r_top[s][i], IN_FRAC);
        tr.in_i[i]  = real_to_fxp(in_i_top[s][i], IN_FRAC);
        tr.exp_r[i] = exp_r_top[s][i];
        tr.exp_i[i] = exp_i_top[s][i];
      end
      mbx_drv.put(tr);
      // Also send a *copy* for scoreboard expected side
      mbx_sb_exp.put(tr);
    end
  endtask

  task run();
    vif.out_seed_done = -1;
    fork
      drv.run();
      mon.run();
      sb.run();
    join_none
  endtask
endclass
