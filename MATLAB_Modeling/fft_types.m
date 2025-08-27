function T = fft_types(dtype)
% FFT_TYPES  Type table for FFT SDF model (N=8)
% Supports: 'double', 'single', 'fxpt'
% - double/single: complex floating point
% - fxpt: fixed-point with WL=12 bits, scaling from instrumentation


switch lower(dtype)
    case 'double'
        
        T.stage1_in  = double([]);  T.add1_vec   = double([]);  T.sub1_vec   = double([]);  T.mul1_vec   = double([]);  T.stage1_out = double([]);
        T.stage2_in  = double([]);  T.add2_vec   = double([]);  T.sub2_vec   = double([]);  T.mul2_vec   = double([]);  T.stage2_out = double([]);
        T.stage3_in  = double([]);  T.add3_vec   = double([]);  T.sub3_vec   = double([]);  T.mul3_vec   = double([]);  T.stage3_out = double([]);
        T.W1 = double([]); T.W2 = double([]); T.W3 = double([]);
        T.Y = double([]);

    case 'single'
        T.stage1_in  = single([]);  T.add1_vec   = single([]);  T.sub1_vec   = single([]);  T.mul1_vec   = single([]);  T.stage1_out = single([]);
        T.stage2_in  = single([]);  T.add2_vec   = single([]);  T.sub2_vec   = single([]);  T.mul2_vec   = single([]);  T.stage2_out = single([]);
        T.stage3_in  = single([]);  T.add3_vec   = single([]);  T.sub3_vec   = single([]);  T.mul3_vec   = single([]);  T.stage3_out = single([]);
        T.W1 = single([]); T.W2 = single([]); T.W3 = single([]);
        T.Y = single([]);

case 'fxpt'
    % === From instrumentation results (WL=12) ===

    % Twiddles (complex)
    T.W1 =   fi([], 1, 2+10, 10); % 2 integer 10 fraction
    T.W2 =   fi([], 1, 2+10, 10); % 2 integer 10 fraction
    T.W3 =   fi([], 1, 12+0, 0); % 12 integer 0 fraction

    % Stage 1
    T.stage1_in  =    fi([], 1, 6+6, 6); % 6 integer 6 fraction
    T.add1_vec   =    fi([], 1, 7+5, 5); % 7 integer 5 fraction
    T.sub1_vec   =    fi([], 1, 7+5, 5); % 7 integer 5 fraction
    T.mul1_vec   =    fi([], 1, 7+5, 5); % 7 integer 5 fraction
    T.stage1_out =    fi([], 1, 7+5, 5); % 7 integer 5 fraction

    % Stage 2
    T.stage2_in  =    fi([], 1, 7+5, 5);
    T.add2_vec   =    fi([], 1, 7+5, 5);
    T.sub2_vec   =    fi([], 1, 7+5, 5);
    T.mul2_vec   =    fi([], 1, 7+5, 5);
    T.stage2_out =    fi([], 1, 7+5, 5);

    % Stage 3
    T.stage3_in  =    fi([], 1, 7+5, 5);
    T.add3_vec   =    fi([], 1, 8+4, 4);
    T.sub3_vec   =    fi([], 1, 8+4, 4);
    T.mul3_vec   =    fi([], 1, 8+4, 4);
    T.stage3_out =    fi([], 1, 8+4, 4);

    % Output
    T.Y =    fi([], 1, 8+4, 4);

    % Loop/index vars (unsigned integers)
    T.N          = fi([], 0, 4, 0);
    T.groupStart = fi([], 0, 4, 0);
    T.halfSize   = fi([], 0, 4, 0);
    T.idxA       = fi([], 0, 4, 0);
    T.idxB       = fi([], 0, 4, 0);
    T.j          = fi([], 0, 4, 0);
    T.pos        = fi([], 0, 4, 0);
    T.br_idx     = fi([], 0, 4, 0);
    otherwise
        error('Unsupported dtype: %s', dtype);
end
end
