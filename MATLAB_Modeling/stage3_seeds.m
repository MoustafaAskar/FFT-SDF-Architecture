% export_all_seeds_fixed_stage3.m
% Exports Stage‑3 inputs (from s2_out) and expected outputs (from s3_out)
% in DUT stream order, matching your RTL stage3 SDF behavior.

load fft_8pt_per_seed.mat   % must contain s2_out (N x S), s3_out (N x S)

N = 8;
S = size(s2_out, 2);

% Stream order mapping: stream_idx -> index within s2_out/s3_out columns
% For N=8 SDF DIF, Stage‑2->Stage‑3 stream is identity (adjust if needed).
stream_map = [1 2 3 4 5 6 7 8];  % MATLAB 1‑based indexing

fid = fopen('stage3_all_seeds.sv','w');
fprintf(fid, "// Auto-generated: Stage-3 Q7.5 inputs & Q8.4 outputs for %d seeds (DUT stream order)\n", S);

% ---- Inputs (Stage‑2 outputs as Stage‑3 inputs, Q7.5) ----
fprintf(fid, "real in_r_s3[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(s2_out(stream_map(k), s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real in_i_s3[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(s2_out(stream_map(k), s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

% ---- Expected outputs (Stage‑3 DUT outputs, Q8.4) ----
fprintf(fid, "real exp_r_s3[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(s3_out(stream_map(k), s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real exp_i_s3[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(s3_out(stream_map(k), s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n");

fclose(fid);
disp('Wrote stage3_all_seeds.sv');
