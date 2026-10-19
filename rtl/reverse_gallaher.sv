// Digit-parallel reverse (RNS -> binary) converters for {2^n-1, 2^n, 2^n+1}.
//
// reverse_gallaher_unsigned: the unsigned method of
//   D. Gallaher, F. E. Petry, P. Srinivasan, "The digit parallel method for fast RNS
//   to weighted number system conversion for specific moduli (2^k-1, 2^k, 2^k+1)",
//   IEEE TCAS-II 44(1), 1997, pp. 53-57, with the boundary-case correction of
//   P. V. Ananda Mohan, IEEE TCAS-II 47(9), 2000, pp. 972-974.
// reverse_signed: our signed extension of the same method (8 cases).
//
// Notation (forward fold, see forward_converter / baseline_krstic):
//   R-1 = N2 + N1 + N0 - a(2^n-1),   R1 = N2 - N1 + N0 + b(2^n+1),   R0 = N0
//   A = R-1 + R1 - 2R0 = 2N2 - a(2^n-1) + b(2^n+1)     (Gallaher: 2*X2)
//   B = R-1 - R1       = 2N1 - a(2^n-1) - b(2^n+1)     (Gallaher: 2*X1)
// A fits n+2 bits and B fits n+1 bits (two's complement). The case (a, b)
// (Gallaher's (m, n) with m = a, n = -b) is selected by the bit-level functions
// below from
//   a0 = A[0] (parity of a+b),  t = A[n+1:n],  zA = (A[n-1:0] == 0),
//   sB = B[n],  zB = (B == 0),  eB = (B == -2),
// and then 2N2 = A + a(2^n-1) - b(2^n+1),  2N1 = B + a(2^n-1) + b(2^n+1) (both even,
// computed modulo 2^(n+2) and 2^(n+1)); X = {N2, N1, R0}. Organisation as in
// Gallaher Fig. 2: two adders for A and B, a case evaluator with a one-hot
// constant select, two adders and a one-bit shift.
// The selection functions are those of the paper (Table of selection functions)
// and were checked exhaustively (n = 3..8) against a Python model.

module reverse_gallaher_unsigned #(
    parameter integer N = 4
) (
    input  [N-1:0]   r_minus1,  // <X>_{2^n-1}, 0..2^n-2
    input  [N-1:0]   r0,        // <X>_{2^n}
    input  [N:0]     r1,        // <X>_{2^n+1}, 0..2^n
    output [3*N-1:0] x          // X in [0, M-1]
);
    localparam integer WA = N + 2;
    localparam integer WB = N + 1;
    localparam integer M1 = (1 << N) - 1;
    localparam integer P1 = (1 << N) + 1;
    // constants K2 = a(2^n-1) - b(2^n+1) (mod 2^WA), K1 = a(2^n-1) + b(2^n+1) (mod 2^WB)
    localparam [WA-1:0] K2_00 = 0,          K2_10 = M1,          K2_01 = -P1;
    localparam [WA-1:0] K2_11 = M1 - P1,    K2_1m = M1 + P1,     K2_20 = 2*M1;
    localparam [WA-1:0] K2_2m = 2*M1 + P1;
    localparam [WB-1:0] K1_00 = 0,          K1_10 = M1,          K1_01 = P1;
    localparam [WB-1:0] K1_11 = M1 + P1,    K1_1m = M1 - P1,     K1_20 = 2*M1;
    localparam [WB-1:0] K1_2m = 2*M1 - P1;

    wire [WA-1:0] A = {2'b0, r_minus1} + {1'b0, r1} - {1'b0, r0, 1'b0};
    wire [WB-1:0] B = {1'b0, r_minus1} - r1;

    wire       a0 = A[0];
    wire [1:0] t  = A[N+1:N];
    wire       zA = ~|A[N-1:0];
    wire       sA = A[N+1];
    wire       zAall = (t == 2'b00) & zA;   // A == 0
    wire       sB = B[N];
    wire       zB = ~|B;

    // case evaluator (one-hot); unsigned: 7 cases
    wire c01 =  a0 & (t == 2'b01);                       // A > 2^n
    wire c2m =  a0 & (t == 2'b10);                       // A < -2^n
    wire c10 =  a0 & (t[1] ~^ t[0]);                     // |A| < 2^n
    wire c00 = ~a0 & ~sA & ~sB;                          // A >= 0, B >= 0
    wire c1m = ~a0 &  sA & ~sB & ~zB;                    // A < 0,  B > 0
    wire c11 = ~a0 & ~sA & ~zAall & sB;                  // A > 0,  B < 0
    wire c20 = ~a0 & ((sA & (sB | zB)) | (zAall & sB));  // A <= 0, B <= 0, not (0,0)

    wire [WA-1:0] K2 = ({WA{c00}} & K2_00) | ({WA{c10}} & K2_10) | ({WA{c01}} & K2_01) |
                       ({WA{c11}} & K2_11) | ({WA{c1m}} & K2_1m) | ({WA{c20}} & K2_20) |
                       ({WA{c2m}} & K2_2m);
    wire [WB-1:0] K1 = ({WB{c00}} & K1_00) | ({WB{c10}} & K1_10) | ({WB{c01}} & K1_01) |
                       ({WB{c11}} & K1_11) | ({WB{c1m}} & K1_1m) | ({WB{c20}} & K1_20) |
                       ({WB{c2m}} & K1_2m);

    wire [WA-1:0] S2 = A + K2;   // 2*N2
    wire [WB-1:0] S1 = B + K1;   // 2*N1
    assign x = {S2[N:1], S1[N:1], r0};
endmodule

module reverse_signed #(
    parameter integer N = 4
) (
    input  [N-1:0]          r_minus1,
    input  [N-1:0]          r0,
    input  [N:0]            r1,
    output signed [3*N-1:0] x       // X in [-M/2, M/2-1], two's complement
);
    localparam integer WA = N + 2;
    localparam integer WB = N + 1;
    localparam integer M1 = (1 << N) - 1;
    localparam integer P1 = (1 << N) + 1;
    localparam [WA-1:0] K2_00 = 0,          K2_10 = M1,          K2_01 = -P1;
    localparam [WA-1:0] K2_11 = M1 - P1,    K2_m1 = -M1 - P1,    K2_02 = -2*P1;
    localparam [WA-1:0] K2_1m = M1 + P1,    K2_20 = 2*M1;
    localparam [WB-1:0] K1_00 = 0,          K1_10 = M1,          K1_01 = P1;
    localparam [WB-1:0] K1_11 = M1 + P1,    K1_m1 = -M1 + P1,    K1_02 = 2*P1;
    localparam [WB-1:0] K1_1m = M1 - P1,    K1_20 = 2*M1;

    wire [WA-1:0] A = {2'b0, r_minus1} + {1'b0, r1} - {1'b0, r0, 1'b0};
    wire [WB-1:0] B = {1'b0, r_minus1} - r1;

    wire       a0 = A[0];
    wire [1:0] t  = A[N+1:N];
    wire       zA = ~|A[N-1:0];
    wire       sB = B[N];
    wire       zB = ~|B;
    wire       eB = (B == {{(WB-1){1'b1}}, 1'b0});     // B == -2

    // case evaluator (one-hot); signed: 8 cases
    wire t00 = (t == 2'b00), t01 = (t == 2'b01), t10 = (t == 2'b10), t11 = (t == 2'b11);
    wire c10 =  a0 &  t[1];                                         // A < 0
    wire c01 =  a0 & ~t[1];                                         // A > 0
    wire c00 = ~a0 & (t00 | t11) & ~sB;
    wire c11 = ~a0 & sB & (t00 | (t11 & ~zA) | (t01 & zA));
    wire c20 = ~a0 & ((t10 & (sB | zB)) | (t11 & zA & sB));
    wire c1m = ~a0 & t10 & ~sB & ~zB;
    wire c02 = ~a0 & t01 & ~zA & sB & ~eB;
    wire cm1 = ~a0 & t01 & ((~zA & (~sB | eB)) | (zA & ~sB));

    wire [WA-1:0] K2 = ({WA{c00}} & K2_00) | ({WA{c10}} & K2_10) | ({WA{c01}} & K2_01) |
                       ({WA{c11}} & K2_11) | ({WA{cm1}} & K2_m1) | ({WA{c02}} & K2_02) |
                       ({WA{c1m}} & K2_1m) | ({WA{c20}} & K2_20);
    wire [WB-1:0] K1 = ({WB{c00}} & K1_00) | ({WB{c10}} & K1_10) | ({WB{c01}} & K1_01) |
                       ({WB{c11}} & K1_11) | ({WB{cm1}} & K1_m1) | ({WB{c02}} & K1_02) |
                       ({WB{c1m}} & K1_1m) | ({WB{c20}} & K1_20);

    wire [WA-1:0] S2 = A + K2;   // 2*N2 (two's complement)
    wire [WB-1:0] S1 = B + K1;   // 2*N1
    assign x = {S2[N:1], S1[N:1], r0};
endmodule
