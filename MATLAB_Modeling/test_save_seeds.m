clear; clc; close all;

% PARAMETERS
N = 8;
nSeeds = 100;
dtype = 'fxpt';   % try 'double' then 'single', 'FxPt'

% load types
T = fft_types(dtype);

% Preallocate per-seed storage (each column = one seed)
X_in   = complex(zeros(N, nSeeds));   % inputs per seed (double)
Y_out  = complex(zeros(N, nSeeds));   % DUT/MEX outputs per seed (double)
s1_out = complex(zeros(N, nSeeds));
s2_out = complex(zeros(N, nSeeds));
s3_out = complex(zeros(N, nSeeds));
Y_refS = complex(zeros(N, nSeeds));   % MATLAB reference (bit-reversed DIF order)

errPerSeed  = zeros(1, nSeeds);
sqnrPerSeed = zeros(1, nSeeds);

for seed = 1:nSeeds
    rng(seed);

    input = (randn(N,1) + 1j*randn(N,1))*10;
    x = cast(input, 'like', T.stage1_in);

    if seed == 1
        buildInstrumentedMex fft_dif_sdf -args {x, T}
    end

    [Y_my, stage1_ref, stage2_ref, stage3_ref] = fft_dif_sdf_mex(x, T);   % instrumented MEX

    % MATLAB reference FFT, bit-reversed for DIF order
    Y_ref = fft(double(input));
    Y_ref = Y_ref(bitrevorder(1:N));

    % Store per-seed 8-pt input/output
    X_in(:, seed)   = x;
    Y_out(:, seed)  = Y_my;
    s1_out(:, seed)  = stage1_ref;
    s2_out(:, seed)  = stage2_ref;
    s3_out(:, seed)  = stage3_ref;
    Y_refS(:, seed) = Y_ref;

    % Metrics
    errPerSeed(seed) = abs(mean(Y_ref - double(Y_my)));
    sigP = sum(abs(Y_ref).^2);
    noiseP = sum(abs(Y_ref - double(Y_my)).^2) + eps;
    sqnrPerSeed(seed) = 10*log10(sigP / noiseP);
end

% plots
figure;
plot(1:nSeeds, errPerSeed, 'LineWidth', 1.5);
xlabel('Seed'); ylabel('Mean error magnitude'); grid on;
title(sprintf('FFT mean error vs seed (%s)', dtype));

figure;
plot(1:nSeeds, sqnrPerSeed, 'LineWidth', 1.5);
xlabel('Seed'); ylabel('SQNR (dB)'); grid on;
title(sprintf('FFT SQNR vs seed (%s)', dtype));

fprintf('Average SQNR over %d seeds: %.2f dB\n', nSeeds, mean(sqnrPerSeed));
fprintf('Average mean error over %d seeds: %.3e\n', nSeeds, mean(errPerSeed));

% Optional: persist for later
save('fft_8pt_per_seed.mat', 'X_in','Y_out','Y_refS','errPerSeed','sqnrPerSeed');

% Instrumentation GUI
fprintf('\nTo run fractional-length proposal (example):\n');
fprintf(' showInstrumentationResults fft_dif_sdf_mex -proposeFL -defaultDT numerictype(1,32)\n\n');
showInstrumentationResults('fft_dif_sdf_mex');

% If you also want per-stage refs per seed (see next section)
% [Y_my, stage1_ref, stage2_ref, stage3_ref] = fft_dif_sdf(x, T);
% disp(x);
% disp(stage1_ref);
