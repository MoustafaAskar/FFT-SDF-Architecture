// Radix-2 DIF, single-path delay feedback (stage 3 for N=8).
// - Input: one complex Q7.5 per cycle when in_valid=1
// - Output: one complex Q8.4 per cycle with out_valid
// - No external flush needed: on in_valid falling edge, module drains remaining diffs.
// Quantization: round-to-nearest (ties away from zero)
//   sum: 13b (Q7.5) >> 1 -> Q8.4 (with saturation)
//   prod: (Q7.5 * Q12.0) >> 1 -> Q8.4
module fft_stage3_sdf #(
    parameter int N         = 8,
    parameter int IN_W      = 12,  // Q7.5 input
    parameter int OUT_W     = 12,  // Q8.4 output
    parameter int TW_W      = 12,  // Q12.0 twiddles (trivial)
    parameter int IN_FRAC   = 5,
    parameter int OUT_FRAC  = 4,
    parameter int TW_FRAC   = 0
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
    // Stage-3 delay length for N=8
    localparam int L = N/8; // 1
    localparam int ADDR_W = 1; // avoid zero-width

    // W3^k in Q12.0 (only k=0 used for L=1): 1 + j*0
    localparam logic signed [TW_W-1:0] W3R[0:L-1] = '{ 12'sd1 };
    localparam logic signed [TW_W-1:0] W3I[0:L-1] = '{ 12'sd0 };

    // Saturation limits for OUT_W (Q8.4)
    localparam logic signed [OUT_W-1:0] OUT_MAX = {1'b0, {(OUT_W-1){1'b1}}}; // +2^(W-1)-1
    localparam logic signed [OUT_W-1:0] OUT_MIN = {1'b1, {(OUT_W-1){1'b0}}}; // -2^(W-1)
    localparam logic signed [23:0] OUT_MAX_24 = {{(24-OUT_W){1'b0}}, OUT_MAX};
    localparam logic signed [23:0] OUT_MIN_24 = {{(24-OUT_W){1'b1}}, OUT_MIN};

    // Delay memories (store raw inputs during phase0 as Q7.5, rotated diffs during phase1 as Q8.4)
    logic signed [OUT_W-1:0] dly_r[0:L-1], dly_i[0:L-1];

    // Address and phase toggling every L samples
    logic [ADDR_W-1:0] addr;
    logic phase; // 0: stream previous diffs, write raw inputs; 1: output sums, write rotated diffs

    // Tail-drain control: track diffs pending to be streamed
    logic in_valid_d;
    logic tail_active;
    logic [$clog2(L+1)-1:0] pend_diffs; // 0..L
    logic [$clog2(L+1)-1:0] tail_cnt;
    wire  step_en = in_valid || tail_active; // advances addr/phase and output pipeline

    // Current pair: a from delay, b from input
    logic signed [OUT_W-1:0] a_mem_r, a_mem_i;
    logic signed [IN_W-1:0]  b_r, b_i;
    assign a_mem_r = dly_r[addr];
    assign a_mem_i = dly_i[addr];
    assign b_r     = xr_in;
    assign b_i     = xi_in;

    // Interpret memory as Q7.5 only during phase1 math (when it holds raw inputs)
    logic signed [IN_W-1:0] a_r_q75, a_i_q75;
    assign a_r_q75 = a_mem_r[IN_W-1:0];
    assign a_i_q75 = a_mem_i[IN_W-1:0];

    // Butterfly sum/diff (widened by 1 bit, keep same frac on math side)
    logic signed [IN_W:0] sum_r, sum_i, dif_r, dif_i;
    always_comb begin
        sum_r = a_r_q75 + b_r; // used only in phase1
        sum_i = a_i_q75 + b_i;
        dif_r = a_r_q75 - b_r; // used only in phase1
        dif_i = a_i_q75 - b_i;
    end

    // Complex multiply (diff * Wk): 13b * 12b -> 24b
    logic signed [23:0] pr_r, pr_i;
    always_comb begin
        pr_r = dif_r * W3R[addr] - dif_i * W3I[addr]; // with L=1: pr_r = dif_r
        pr_i = dif_r * W3I[addr] + dif_i * W3R[addr]; // with L=1: pr_i = dif_i
    end

    // Round-to-nearest (ties away) helper for right shift by S (S>=0)
    function automatic logic signed [OUT_W-1:0] round_shift24(input logic signed [23:0] val, input int S);
        logic signed [23:0] bias, tmp;
        begin
            if (S == 0) begin
                return val[OUT_W-1:0];
            end else begin
                bias = (val >= 0) ? (24'sd1 <<< (S-1)) : - (24'sd1 <<< (S-1));
                tmp  = (val + bias) >>> S;
                return tmp[OUT_W-1:0];
            end
        end
    endfunction

    // Sum path quantizer: 13b (Q7.5) -> Q8.4 via >>1, with saturation
    function automatic logic signed [OUT_W-1:0] quant_sum13_to_q84(input logic signed [IN_W:0] x13);
        logic signed [23:0] ext, shf;
        begin
            ext = {{(24-(IN_W+1)){x13[IN_W]}}, x13}; // sign-extend to 24b
            // shift by (IN_FRAC - OUT_FRAC) = 1 with rounding
            shf = (ext >= 0) ? (ext + 24'sd1) >>> 1 : (ext - 24'sd1) >>> 1;
            if (shf > OUT_MAX_24)       return OUT_MAX;
            else if (shf < OUT_MIN_24)  return OUT_MIN;
            else                        return shf[OUT_W-1:0];
        end
    endfunction

    // Next outputs
    logic signed [OUT_W-1:0] y_r_nxt, y_i_nxt;
    logic out_valid_nxt;

    // Rotated diff rounded to Q8.4 (>> (IN_FRAC+TW_FRAC-OUT_FRAC) = 1)
    logic signed [OUT_W-1:0] diff_q84_r, diff_q84_i;

    // Writeback mux data (registered when in_valid)
    logic signed [OUT_W-1:0]  wr_r, wr_i;

    always_comb begin
        // Defaults
        y_r_nxt        = '0;
        y_i_nxt        = '0;
        out_valid_nxt  = 1'b0;

        // Compute rotated diff (Q8.4)
        diff_q84_r = round_shift24(pr_r, IN_FRAC + TW_FRAC - OUT_FRAC); // 1
        diff_q84_i = round_shift24(pr_i, IN_FRAC + TW_FRAC - OUT_FRAC); // 1

        // Select write data (only written when in_valid=1)
        if (phase == 1'b0) begin
            // Store raw input as Q7.5 in OUT_W container
            wr_r = {{(OUT_W-IN_W){b_r[IN_W-1]}}, b_r};
            wr_i = {{(OUT_W-IN_W){b_i[IN_W-1]}}, b_i};
        end else begin
            // Store rotated diff as Q8.4
            wr_r = diff_q84_r;
            wr_i = diff_q84_i;
        end

        // Output selection
        if (step_en) begin
            if (phase == 1'b0) begin
                // Stream previous diffs (valid during normal and tail cycles)
                y_r_nxt       = a_mem_r; // Q8.4
                y_i_nxt       = a_mem_i;
                out_valid_nxt = 1'b1;
            end else begin
                // Output sums only when we have a real input this cycle
                if (in_valid) begin
                    y_r_nxt       = quant_sum13_to_q84(sum_r); // Q8.4
                    y_i_nxt       = quant_sum13_to_q84(sum_i);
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
