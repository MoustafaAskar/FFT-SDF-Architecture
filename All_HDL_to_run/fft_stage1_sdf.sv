// Radix-2 DIF, single-path delay feedback (stage 1 for N=8).
// - Input: one complex Q6.6 per cycle when in_valid=1
// - Output: one complex Q7.5 per cycle with out_valid
// - No external flush needed: on in_valid falling edge, module drains remaining L outputs.
// Quantization: round-to-nearest at each right shift (sum >>1, product >>11)
module fft_stage1_sdf #(
    parameter int N         = 8,
    parameter int IN_W      = 12,  // Q6.6 input
    parameter int OUT_W     = 12,  // Q7.5 output
    parameter int TW_W      = 12,  // Q2.10 twiddles
    parameter int IN_FRAC   = 6,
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
    // Stage-1 delay length
    localparam int L = N/2;

    // W_N^k, k=0..L-1 in Q2.10 for N=8
    localparam logic signed [TW_W-1:0] W1R[0:L-1] = '{
        12'sd1024, 12'sd724,   12'sd0,   -12'sd724
    };
    localparam logic signed [TW_W-1:0] W1I[0:L-1] = '{
        12'sd0,   -12'sd724, -12'sd1024, -12'sd724
    };

    // Delay memories (store raw inputs during phase0, rotated diffs during phase1)
    logic signed [IN_W-1:0] dly_r[0:L-1], dly_i[0:L-1];

    // Address and phase toggling every L samples
    logic [$clog2(L)-1:0] addr;
    logic phase; // 0: stream previous diffs, write raw inputs; 1: output sums, write rotated diffs

    // Tail-drain control: after in_valid falls, emit L diffs without inputs
    logic in_valid_d;
    logic tail_active;
    logic [$clog2(L):0] tail_cnt;
    wire  step_en = in_valid || tail_active; // advances addr/phase and output pipeline

    // Wire up current pair: a from delay, b from input
    logic signed [IN_W-1:0] a_r, a_i, b_r, b_i;
    assign a_r = dly_r[addr];
    assign a_i = dly_i[addr];
    assign b_r = xr_in;
    assign b_i = xi_in;

    // Butterfly sum/diff (13b)
    logic signed [IN_W:0] sum_r, sum_i, dif_r, dif_i;
    always_comb begin
        sum_r = a_r + b_r;  // Q7.6
        sum_i = a_i + b_i;
        dif_r = a_r - b_r;  // Q7.6
        dif_i = a_i - b_i;
    end

    // Complex multiply (diff * Wk): 13b * 12b -> 24b
    logic signed [23:0] pr_r, pr_i;
    always_comb begin
        pr_r = dif_r * W1R[addr] - dif_i * W1I[addr];
        pr_i = dif_r * W1I[addr] + dif_i * W1R[addr];
    end

    // Round-to-nearest helper (ties away from zero) for right shift by S bits
    function automatic logic signed [OUT_W-1:0] round_shift12(input logic signed [23:0] val, input int S);
        logic signed [23:0] bias, tmp;
        begin
            bias = (val >= 0) ? (24'sd1 <<< (S-1)) : - (24'sd1 <<< (S-1));
            tmp  = (val + bias) >>> S;
            round_shift12 = tmp[OUT_W-1:0];
        end
    endfunction

    // Sum path rounder: Q7.6 (13b) -> Q7.5 (12b) via >>1
    function automatic logic signed [OUT_W-1:0] round_sum13_to_q75(input logic signed [IN_W:0] x13);
        logic signed [23:0] ext;
        begin
            ext = {{(24-(IN_W+1)){x13[IN_W]}}, x13};
            round_sum13_to_q75 = round_shift12(ext, 1);
        end
    endfunction

    // Next outputs
    logic signed [OUT_W-1:0] y_r_nxt, y_i_nxt;
    logic out_valid_nxt;

    // Predeclare temps
    logic signed [OUT_W-1:0] diff_q75_r, diff_q75_i;
    logic signed [IN_W-1:0]  wr_r, wr_i;

    always_comb begin
        // Defaults
        y_r_nxt        = '0;
        y_i_nxt        = '0;
        out_valid_nxt  = 1'b0;

        // Compute rotated diff (Q7.5) for potential write
        diff_q75_r = round_shift12(pr_r, 11);
        diff_q75_i = round_shift12(pr_i, 11);

        // Select write data (only written when in_valid=1)
        if (phase == 1'b0) begin
            wr_r = b_r;               // store raw input (Q6.6)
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
                    y_r_nxt       = round_sum13_to_q75(sum_r);
                    y_i_nxt       = round_sum13_to_q75(sum_i);
                    out_valid_nxt = 1'b1;
                end
            end
        end
    end

    // Warmup gate: suppress first L outputs (no valid diffs yet)
    logic [$clog2(L):0] warmup;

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
            // dly_* left X-free by synthesis tools; clear if desired.
        end else begin
            // Track in_valid edge
            in_valid_d <= in_valid;

            // Start tail when in_valid falls (drain L diffs gathered in phase1)
            if (in_valid_d && !in_valid) begin
                tail_active <= 1'b1;
                tail_cnt    <= L[$clog2(L):0];
            end else if (tail_active && step_en) begin
                // Count down each tail step (phase==0 outputs)
                if (tail_cnt == 1) begin
                    tail_active <= 1'b0;
                    tail_cnt    <= '0;
                end else begin
                    tail_cnt <= tail_cnt - 1'b1;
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
                if (in_valid) warmup <= warmup + 1'b1;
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
