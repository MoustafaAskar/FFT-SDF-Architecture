// Radix-2 DIF, single-path delay feedback (stage 2 for N=8).
// - Input: one complex Q7.5 per cycle when in_valid=1
// - Output: one complex Q7.5 per cycle with out_valid
// - No external flush needed: on in_valid falling edge, module drains remaining diffs.
// Quantization: round-to-nearest (ties away from zero)
//   sum:  widen to 13b, re-quantize to Q7.5 (no shift, saturate)
//   prod: (Q7.5 * Q2.10) >> 10 -> Q7.5
module fft_stage2_sdf #(
    parameter int N         = 8,
    parameter int IN_W      = 12,  // Q7.5 input
    parameter int OUT_W     = 12,  // Q7.5 output
    parameter int TW_W      = 12,  // Q2.10 twiddles
    parameter int IN_FRAC   = 5,
    parameter int OUT_FRAC  = 5,
    parameter int TW_FRAC   = 10
) (
    input  logic                     clk,
    input  logic                     rst,        // sync reset
    input  logic                     in_valid,
    input  logic signed [IN_W-1:0]   xr_in,
    input  logic signed [IN_W-1:0]   xi_in,
    output logic                     out_valid,
    output logic signed [OUT_W-1:0]  yr_out,
    output logic signed [OUT_W-1:0]  yi_out
);
    // Stage-2 delay length for N=8
    localparam int L = N/4; // 2

    // W_N^k for stage 2 (k=0..L-1), N=8 -> [1, -j] in Q2.10
    localparam logic signed [TW_W-1:0] W2R[0:L-1] = '{ 12'sd1024,  12'sd0     };
    localparam logic signed [TW_W-1:0] W2I[0:L-1] = '{ 12'sd0,    -12'sd1024  };

    // Saturation limits for OUT_W (Q7.5)
    localparam logic signed [OUT_W-1:0] OUT_MAX = {1'b0, {(OUT_W-1){1'b1}}}; // +2^(W-1)-1
    localparam logic signed [OUT_W-1:0] OUT_MIN = {1'b1, {(OUT_W-1){1'b0}}}; // -2^(W-1)
    localparam logic signed [23:0] OUT_MAX_24 = {{(24-OUT_W){1'b0}}, OUT_MAX};
    localparam logic signed [23:0] OUT_MIN_24 = {{(24-OUT_W){1'b1}}, OUT_MIN};

    // Delay memories (store raw inputs during phase0, rotated diffs during phase1)
    logic signed [IN_W-1:0] dly_r[0:L-1], dly_i[0:L-1];

    // Address and phase toggling every L samples
    logic [$clog2(L)-1:0] addr;
    logic phase; // 0: stream previous diffs, write raw inputs; 1: output sums, write rotated diffs

    // Tail-drain control (robust): track how many diffs are pending to be streamed
    logic in_valid_d;
    logic tail_active;
    logic [$clog2(L+1)-1:0] pend_diffs; // 0..L
    logic [$clog2(L+1)-1:0] tail_cnt;
    wire  step_en = in_valid || tail_active; // advances addr/phase and output pipeline

    // Current pair: a from delay, b from input
    logic signed [IN_W-1:0] a_r, a_i, b_r, b_i;
    assign a_r = dly_r[addr];
    assign a_i = dly_i[addr];
    assign b_r = xr_in;
    assign b_i = xi_in;

    // Butterfly sum/diff (widened by 1 bit, keep same frac bits)
    logic signed [IN_W:0] sum_r, sum_i, dif_r, dif_i;
    always_comb begin
        sum_r = a_r + b_r;  // widen
        sum_i = a_i + b_i;
        dif_r = a_r - b_r;  // widen
        dif_i = a_i - b_i;
    end

    // Complex multiply (diff * Wk): 13b * 12b -> 24b
    logic signed [23:0] pr_r, pr_i;
    always_comb begin
        pr_r = dif_r * W2R[addr] - dif_i * W2I[addr];
        pr_i = dif_r * W2I[addr] + dif_i * W2R[addr];
    end

    // Round-to-nearest helper (ties away from zero) for right shift by S bits (S>0)
    function automatic logic signed [OUT_W-1:0] round_shift12(input logic signed [23:0] val, input int S);
        logic signed [23:0] bias, tmp;
        begin
            // S must be > 0 for rounding; caller ensures that.
            bias = (val >= 0) ? (24'sd1 <<< (S-1)) : - (24'sd1 <<< (S-1));
            tmp  = (val + bias) >>> S;
            return tmp[OUT_W-1:0];
        end
    endfunction

    // Sum path quantizer: 13b (same frac) -> Q7.5 without shift, with saturation
    function automatic logic signed [OUT_W-1:0] quant_sum13_to_q75(input logic signed [IN_W:0] x13);
        logic signed [23:0] ext;
        begin
            ext = {{(24-(IN_W+1)){x13[IN_W]}}, x13}; // sign-extend to 24b
            if (ext > OUT_MAX_24)       return OUT_MAX;
            else if (ext < OUT_MIN_24)  return OUT_MIN;
            else                        return ext[OUT_W-1:0];
        end
    endfunction

    // Next outputs
    logic signed [OUT_W-1:0] y_r_nxt, y_i_nxt;
    logic out_valid_nxt;

    // Rotated diff rounded to Q7.5 (>>10)
    logic signed [OUT_W-1:0] diff_q75_r, diff_q75_i;

    // Writeback mux data (registered when in_valid)
    logic signed [IN_W-1:0]  wr_r, wr_i;

    always_comb begin
        // Defaults
        y_r_nxt        = '0;
        y_i_nxt        = '0;
        out_valid_nxt  = 1'b0;

        // Compute rotated diff (Q7.5)
        diff_q75_r = round_shift12(pr_r, IN_FRAC + TW_FRAC - OUT_FRAC); // 10
        diff_q75_i = round_shift12(pr_i, IN_FRAC + TW_FRAC - OUT_FRAC); // 10

        // Select write data (only written when in_valid=1)
        if (phase == 1'b0) begin
            wr_r = b_r;               // store raw input (Q7.5)
            wr_i = b_i;
        end else begin
            wr_r = diff_q75_r;        // store rotated diff (Q7.5)
            wr_i = diff_q75_i;
        end

        // Output selection
        if (step_en) begin
            if (phase == 1'b0) begin
                // Stream previous diffs (valid during normal and tail cycles)
                y_r_nxt       = a_r;
                y_i_nxt       = a_i;
                out_valid_nxt = 1'b1;
            end else begin
                // Output sums only when we have a real input this cycle
                if (in_valid) begin
                    y_r_nxt       = quant_sum13_to_q75(sum_r);
                    y_i_nxt       = quant_sum13_to_q75(sum_i);
                    out_valid_nxt = 1'b1;
                end
            end
        end
    end

    // Warmup gate: suppress first L outputs (no valid diffs yet)
    logic [$clog2(L):0] warmup;

    // Sequential
    int i;
    always_ff @(posedge clk) begin
        if (rst) begin
            addr        <= '0;
            phase       <= 1'b0;
            warmup      <= '0;
            yr_out      <= '0;
            yi_out      <= '0;
            out_valid   <= 1'b0;
            in_valid_d  <= 1'b0;
            tail_active <= 1'b0;
            tail_cnt    <= '0;
            pend_diffs  <= '0;
            for (i = 0; i < L; i++) begin
                dly_r[i] <= '0;
                dly_i[i] <= '0;
            end
        end else begin
            // Track in_valid edge
            in_valid_d <= in_valid;

            // Warmup counts only real inputs
            if (warmup < L) begin
                if (in_valid) warmup <= warmup + 1'b1;
            end

            // Pending diffs bookkeeping:
            // - When generating a diff (phase1 with input), one enters the buffer
            if (in_valid && phase == 1'b1) begin
                if (pend_diffs != L[$clog2(L+1)-1:0]) pend_diffs <= pend_diffs + 1'b1;
            end
            // - When emitting a diff (phase0 and out_valid_nxt), one leaves the buffer
            if (phase == 1'b0 && out_valid_nxt && (pend_diffs != '0)) begin
                pend_diffs <= pend_diffs - 1'b1;
            end

            // Start tail when in_valid falls: drain exactly the pending diffs
            if (in_valid_d && !in_valid) begin
                tail_active <= (pend_diffs != '0);
                tail_cnt    <= pend_diffs;
            end else if (tail_active && step_en) begin
                // Decrement tail counter only when a diff is actually emitted
                if (phase == 1'b0 && out_valid_nxt) begin
                    if (tail_cnt == 1) begin
                        tail_active <= 1'b0;
                        tail_cnt    <= '0;
                    end else begin
                        tail_cnt <= tail_cnt - 1'b1;
                    end
                end
            end

            // Write current slot only on real input
            if (in_valid) begin
                dly_r[addr] <= wr_r;
                dly_i[addr] <= wr_i;
            end

            // Advance address/phase on input or tail step
            if (step_en) begin
                if (addr == L-1) begin
                    addr  <= '0;
                    phase <= ~phase;
                end else begin
                    addr  <= addr + 1'b1;
                end
            end

            // Valid gating (initial warmup only counts real inputs)
            if (warmup < L) begin
                out_valid <= 1'b0;
            end else begin
                out_valid <= out_valid_nxt;
            end

            // Register outputs when producing a valid item
            if (out_valid_nxt) begin
                yr_out <= y_r_nxt;
                yi_out <= y_i_nxt;
            end
        end
    end
endmodule
