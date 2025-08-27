% export_all_seeds_fixed.m
load fft_8pt_per_seed.mat  % X_in (8x100), s1_out (8x100)

N = 8; 
S = size(X_in,2);
fid = fopen('stage1_all_seeds.sv','w');

fprintf(fid, "// Auto-generated: Q6.6 inputs, Q7.5 outputs for %d seeds\n", S);

% ---- Inputs (real, imag) ----
fprintf(fid, "real in_r[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(X_in(k,s)));
        if k < N
            fprintf(fid, ', ');
        end
    end
    fprintf(fid, "}");
    if s < S
        fprintf(fid, ",\n");
    else
        fprintf(fid, "\n");
    end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real in_i[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(X_in(k,s)));
        if k < N
            fprintf(fid, ', ');
        end
    end
    fprintf(fid, "}");
    if s < S
        fprintf(fid, ",\n");
    else
        fprintf(fid, "\n");
    end
end
fprintf(fid, "};\n\n");

% ---- Expected outputs (real, imag) ----
fprintf(fid, "real exp_r_all[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', real(s1_out(k,s)));
        if k < N
            fprintf(fid, ', ');
        end
    end
    fprintf(fid, "}");
    if s < S
        fprintf(fid, ",\n");
    else
        fprintf(fid, "\n");
    end
end
fprintf(fid, "};\n\n");

fprintf(fid, "real exp_i_all[%d][%d] = '{\n", S, N);
for s = 1:S
    fprintf(fid, "  '{");
    for k = 1:N
        fprintf(fid, '% .4f', imag(s1_out(k,s)));
        if k < N
            fprintf(fid, ', ');
        end
    end
    fprintf(fid, "}");
    if s < S
        fprintf(fid, ",\n");
    else
        fprintf(fid, "\n");
    end
end
fprintf(fid, "};\n");

fclose(fid);
disp('Wrote stage1_all_seeds.sv');
