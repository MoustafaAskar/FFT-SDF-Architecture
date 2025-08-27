function [Y, stage1_out, stage2_out , stage3_out ] = fft_dif_sdf(x, T) %#codegen
% FFT_DIF_SDF  Radix-2 DIF SDF model (N = 8)
% Returns bit-reversed output (so testbench can compare directly).
% All intermediate vectors are explicit for instrumentation.

N = 8;
assert(numel(x)==N, 'Input x must be length 8.');

% Twiddles (cast to types)
W1 = cast(exp(-1j*2*pi*(0:(N/2-1))/N).', 'like', T.W1); % 4x1
W2 = cast(exp(-1j*2*pi*(0:(N/4-1))/(N/2)).', 'like', T.W2); % 2x1
W3 = cast(exp(-1j*2*pi*(0:(N/8-1))/(N/4)).', 'like', T.W3); % 1x1 (==1)

%% Stage 1  (4 butterflies)
stage1_in = cast(x, 'like', T.stage1_in);

add1_vec = cast(stage1_in(1:4) + stage1_in(5:8), 'like', T.add1_vec);   % 4x1
sub1_vec = cast(stage1_in(1:4) - stage1_in(5:8), 'like', T.sub1_vec);   % 4x1
mul1_vec = cast(sub1_vec .* W1, 'like', T.mul1_vec);                   % 4x1

stage1_out = cast([add1_vec; mul1_vec], 'like', T.stage1_out);        % 8x1

%% Stage 2  (4 butterflies arranged as 2 groups of size 4)
stage2_in = cast(stage1_out, 'like', T.stage2_in);

add2_vec = cast(zeros(4,1)+1i*zeros(4,1), 'like', T.add2_vec);
sub2_vec = cast(zeros(4,1)+1i*zeros(4,1), 'like', T.sub2_vec);
mul2_vec = cast(zeros(4,1)+1i*zeros(4,1), 'like', T.mul2_vec);

pos = 1;
for groupStart = 1:4:8         % groups: indices 1..4 and 5..8
    halfSize = 2;              % within a group of 4
    for j = 0:(halfSize-1)
        idxA = groupStart + j;  
        idxB = idxA + halfSize; 
        a = stage2_in(idxA);
        b = stage2_in(idxB);
        add2_vec(pos) = cast(a + b, 'like', T.add2_vec);
        sub2_vec(pos) = cast(a - b, 'like', T.sub2_vec);
        % twiddle index within group: j -> use W2(j+1)
        mul2_vec(pos) = cast(sub2_vec(pos) .* W2(j+1), 'like', T.mul2_vec);
        pos = pos + 1;
    end
end

stage2_out = cast([add2_vec; mul2_vec], 'like', T.stage2_out); % 8x1

%% Stage 3  (4 butterflies arranged as 4 groups of size 2)
stage3_in = cast(stage2_out, 'like', T.stage3_in);

add3_vec = cast(zeros(4,1)+1i*zeros(4,1), 'like', T.add3_vec);
sub3_vec = cast(zeros(4,1)+1i*zeros(4,1), 'like', T.sub3_vec);
mul3_vec = cast(zeros(4,1)+1i*zeros(4,1), 'like', T.mul3_vec);

pos = 1;
for groupStart = 1:2:7        % groups start indices: 1,3,5,7 (size 2)
    idxA = groupStart;
    idxB = idxA + 1;
    a = stage3_in(idxA);
    b = stage3_in(idxB);
    add3_vec(pos) = cast(a + b, 'like', T.add3_vec);
    sub3_vec(pos) = cast(a - b, 'like', T.sub3_vec);
    % W3 has length 1 for N=8 and groupSize=2; use W3(1)
    mul3_vec(pos) = cast(sub3_vec(pos) .* W3(1), 'like', T.mul3_vec);
    pos = pos + 1;
end

stage3_out = cast([add3_vec; mul3_vec], 'like', T.stage3_out); % 8x1

% Return bit-reversed order (DIF algorithm output normally requires this)
br_idx = bitrevorder(1:N);
Y = cast(stage3_out(br_idx), 'like', T.Y);

end

