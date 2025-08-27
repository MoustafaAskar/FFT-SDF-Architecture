% export_all_seeds_fixed_stage2.m

load fft_8pt_per_seed.mat  % s1_out (N x S), s2_out (N x S)

N = 8;
S = size(s1_out, 2);

% Stream order mapping: stream_idx -> bin index
stream_map = [1 2 3 4 5 6 7 8]; % 1-based for MATLAB (bins 0..7 -> idx 1..8)

fid = fopen('stage2_all_seeds.sv','w');
fprintf(fid, "// Auto-generated: Stage-2 Q7.5 inputs & outputs for %d seeds\n", S);

% ---- Inputs (Stage‑1 outputs in DUT stream order) ----
fprintf(fid, "real in_r_s2[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(s1_out(stream_map(k),s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real in_i_s2[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(s1_out(stream_map(k),s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

% ---- Expected outputs (Stage‑2 in DUT stream order) ----
fprintf(fid, "real exp_r_s2[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(s2_out(stream_map(k),s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real exp_i_s2[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(s2_out(stream_map(k),s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n");

fclose(fid);
disp('Wrote stage2_all_seeds.sv');
