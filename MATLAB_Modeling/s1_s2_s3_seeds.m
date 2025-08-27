% export_all_seeds_fixed_top.m
% Export multi-seed I/O for full top module (S1->S2->S3)

load fft_8pt_per_seed.mat   % must contain X_in and s3_out (final top outputs)

N = 8;
S = size(X_in, 2);

fid = fopen('top_all_seeds.sv','w');
fprintf(fid, "// Auto-generated: Full top (S1->S2->S3) multi-seed I/O for %d seeds\n", S);

% ---- Top-level inputs (Q6.6 from X_in) ----
fprintf(fid, "real in_r_top[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(X_in(k,s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real in_i_top[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(X_in(k,s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

% ---- Expected final outputs from Stage-3 (natural bin order 0..7) ----
fprintf(fid, "real exp_r_top[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(s3_out(k,s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real exp_i_top[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(s3_out(k,s)));
        if k < N, fprintf(fid, ', '); end
    end
    fprintf(fid, "}");
    if s < S, fprintf(fid, ",\n"); else, fprintf(fid, "\n"); end
end
fprintf(fid, "};\n");

fclose(fid);
disp('Wrote top_all_seeds.sv');
