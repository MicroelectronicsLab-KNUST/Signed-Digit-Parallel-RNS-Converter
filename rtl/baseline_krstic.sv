// Baseline for comparison: unsigned binary-to-RNS encoder of
//   I. Krstic, N. Stamenkovic, V. Stojanovic, "Binary to RNS encoder for the
//   moduli set {2^n-1, 2^n, 2^n+1} with embedded diminished-1 channel",
//   Facta Universitatis (Electronics and Energetics) 29(1), 2016, pp. 101-112.
// Input X is an unsigned 3n-bit integer, 0 <= X <= M-1, M = 2^3n - 2^n.
// Written at bit level after Figs. 1 and 2 of that paper (ripple CPAs, as drawn).
//
//   mod 2^n-1 (Fig. 1): CSA with end-around carry -> CPA with carry-in 1
//                       -> decrementer (borrow-in = ~cout, MSB stage is an XOR).
//   mod 2^n   (eq. 3) : truncation, x2 = N0.
//   mod 2^n+1 (Fig. 2): CSA on N2, ~N1, N0 with end-around inverted carry
//                       -> CPA with carry-in d -> selection network (eqs. 10-13).
//                       d = 1: x3 = <X>_{2^n+1};  d = 0: x3' = <X-1>_{2^n+1}
//                       (diminished-1; zero is 2^n, i.e. zero-indication bit set).
//
// Tops:  baseline_krstic    : standard residues only (d tied to 1), same ports as
//                             forward_converter; this is the like-for-like baseline.
//        baseline_krstic_d1 : full encoder of the paper with the d switch exposed.

module krstic_core #(
    parameter integer N = 4
) (
    input  [3*N-1:0] x,
    input            d,
    output [N-1:0]   x1,   // <X>_{2^n-1}
    output [N-1:0]   x2,   // <X>_{2^n}
    output [N:0]     x3    // <X>_{2^n+1} (d=1) or <X-1>_{2^n+1} (d=0)
);
    wire [N-1:0] N0 = x[N-1:0];
    wire [N-1:0] N1 = x[2*N-1:N];
    wire [N-1:0] N2 = x[3*N-1:2*N];

    assign x2 = N0;

    genvar i;

    // ---------------- modulo 2^n - 1 ----------------
    wire [N-1:0] s1, c1;            // CSA sum / carry (carry c1[i] has weight 2^(i+1))
    wire [N-1:0] cv1;               // carry vector after end-around rotation
    wire [N:0]   k1;                // CPA carries
    wire [N-1:0] y1;                // CPA sum
    wire [N:0]   b1;                // decrementer borrows
    generate
        for (i = 0; i < N; i = i + 1) begin : g_m1
            assign s1[i] = N2[i] ^ N1[i] ^ N0[i];
            assign c1[i] = (N2[i] & N1[i]) | (N2[i] & N0[i]) | (N1[i] & N0[i]);
        end
    endgenerate
    assign cv1 = {c1[N-2:0], c1[N-1]};          // EAC
    assign k1[0] = 1'b1;                         // LSB "HA-bar": input driven by logic 1
    generate
        for (i = 0; i < N; i = i + 1) begin : g_m1_cpa
            assign y1[i]   = s1[i] ^ cv1[i] ^ k1[i];
            assign k1[i+1] = (s1[i] & cv1[i]) | (s1[i] & k1[i]) | (cv1[i] & k1[i]);
        end
    endgenerate
    assign b1[0] = ~k1[N];                       // end-around inverted carry into decrementer
    generate
        for (i = 0; i < N; i = i + 1) begin : g_m1_dec
            assign x1[i] = y1[i] ^ b1[i];        // half-subtractor difference (MSB: XOR only)
            if (i < N - 1) begin : g_bw
                assign b1[i+1] = ~y1[i] & b1[i];
            end
        end
    endgenerate
    assign b1[N] = 1'b0;                         // MSB borrow not generated

    // ---------------- modulo 2^n + 1 ----------------
    wire [N-1:0] N1n = ~N1;                      // one's complement of N1
    wire [N-1:0] s3, c3;
    wire [N-1:0] cv3;
    wire [N:0]   k3;
    wire [N:0]   a;                              // A = S + C + d, a[N] = cout
    wire [N:1]   p;                              // carries of A + 0 1..1 (eq. 10)
    wire         sel;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_p1
            assign s3[i] = N2[i] ^ N1n[i] ^ N0[i];
            assign c3[i] = (N2[i] & N1n[i]) | (N2[i] & N0[i]) | (N1n[i] & N0[i]);
        end
    endgenerate
    assign cv3 = {c3[N-2:0], ~c3[N-1]};          // EAIC
    assign k3[0] = d;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_p1_cpa
            assign a[i]    = s3[i] ^ cv3[i] ^ k3[i];
            assign k3[i+1] = (s3[i] & cv3[i]) | (s3[i] & k3[i]) | (cv3[i] & k3[i]);
        end
    endgenerate
    assign a[N] = k3[N];
    assign p[1] = a[0];
    generate
        for (i = 1; i < N; i = i + 1) begin : g_p
            assign p[i+1] = p[i] | a[i];
        end
    endgenerate
    assign sel = a[N] & p[N];                    // A > 2^n
    assign x3[0] = a[0] ^ sel;                   // eq. 13
    generate
        for (i = 1; i < N; i = i + 1) begin : g_x3
            assign x3[i] = a[i] ^ (sel & ~p[i]);
        end
    endgenerate
    assign x3[N] = a[N] & ~p[N];
endmodule

module baseline_krstic #(
    parameter integer N = 4
) (
    input  [3*N-1:0] input_num,  // Unsigned 3n-bit input, 0 <= X <= M-1
    output [N-1:0]   r0,         // Residue mod 2^n
    output [N-1:0]   r_minus1,   // Residue mod 2^n - 1
    output [N:0]     r1          // Residue mod 2^n + 1
);
    krstic_core #(.N(N)) u_core (
        .x(input_num), .d(1'b1), .x1(r_minus1), .x2(r0), .x3(r1)
    );
endmodule

module baseline_krstic_d1 #(
    parameter integer N = 4
) (
    input  [3*N-1:0] input_num,  // Unsigned 3n-bit input, 0 <= X <= M-1
    input            d,          // 1: standard mod 2^n+1 residue, 0: diminished-1
    output [N-1:0]   r0,
    output [N-1:0]   r_minus1,
    output [N:0]     r1
);
    krstic_core #(.N(N)) u_core (
        .x(input_num), .d(d), .x1(r_minus1), .x2(r0), .x3(r1)
    );
endmodule

// ---------------------------------------------------------------------------
// Signed variant of the Krstic et al. encoder (not in their paper; added here so
// that the comparison with forward_converter covers the same function).
// A 3n-bit two's-complement word is X = U - s*2^3n, U its unsigned pattern and
// s = x[3n-1]. Since <-2^3n> is -1 mod 2^n-1, 0 mod 2^n and +1 mod 2^n+1:
//   mod 2^n-1: CPA carry-in becomes ~s (instead of 1): <S + C + 1 - s>, then the
//              same decrementer. S + C >= 1 whenever s = 1, so no wrap below 0.
//   mod 2^n  : unchanged, x2 = N0.
//   mod 2^n+1: CPA carry-in becomes s: A = S + C + s, and the result is <A + 1>:
//              a[n] = 1 -> A + 1 - (2^n+1) = a[n-1:0]
//              a[n] = 0 -> A + 1 (an n-bit incrementer, result <= 2^n).
// Correct and canonical for every 3n-bit input word.
module krstic_signed_core #(
    parameter integer N = 4
) (
    input  [3*N-1:0] x,
    output [N-1:0]   x1,
    output [N-1:0]   x2,
    output [N:0]     x3
);
    wire [N-1:0] N0 = x[N-1:0];
    wire [N-1:0] N1 = x[2*N-1:N];
    wire [N-1:0] N2 = x[3*N-1:2*N];
    wire         s  = x[3*N-1];

    assign x2 = N0;

    genvar i;

    // ---------------- modulo 2^n - 1 ----------------
    wire [N-1:0] s1, c1, cv1, y1;
    wire [N:0]   k1, b1;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_m1
            assign s1[i] = N2[i] ^ N1[i] ^ N0[i];
            assign c1[i] = (N2[i] & N1[i]) | (N2[i] & N0[i]) | (N1[i] & N0[i]);
        end
    endgenerate
    assign cv1 = {c1[N-2:0], c1[N-1]};          // EAC
    assign k1[0] = ~s;                           // signed: 1 - s
    generate
        for (i = 0; i < N; i = i + 1) begin : g_m1_cpa
            assign y1[i]   = s1[i] ^ cv1[i] ^ k1[i];
            assign k1[i+1] = (s1[i] & cv1[i]) | (s1[i] & k1[i]) | (cv1[i] & k1[i]);
        end
    endgenerate
    assign b1[0] = ~k1[N];
    generate
        for (i = 0; i < N; i = i + 1) begin : g_m1_dec
            assign x1[i] = y1[i] ^ b1[i];
            if (i < N - 1) begin : g_bw
                assign b1[i+1] = ~y1[i] & b1[i];
            end
        end
    endgenerate
    assign b1[N] = 1'b0;

    // ---------------- modulo 2^n + 1 ----------------
    wire [N-1:0] N1n = ~N1;
    wire [N-1:0] s3, c3, cv3;
    wire [N:0]   k3, a;
    wire [N:0]   g;                              // incrementer carries, g[i] = &a[i-1:0]
    generate
        for (i = 0; i < N; i = i + 1) begin : g_p1
            assign s3[i] = N2[i] ^ N1n[i] ^ N0[i];
            assign c3[i] = (N2[i] & N1n[i]) | (N2[i] & N0[i]) | (N1n[i] & N0[i]);
        end
    endgenerate
    assign cv3 = {c3[N-2:0], ~c3[N-1]};          // EAIC
    assign k3[0] = s;                            // A = S + C + s = <X - 1> (diminished-1 of X)
    generate
        for (i = 0; i < N; i = i + 1) begin : g_p1_cpa
            assign a[i]    = s3[i] ^ cv3[i] ^ k3[i];
            assign k3[i+1] = (s3[i] & cv3[i]) | (s3[i] & k3[i]) | (cv3[i] & k3[i]);
        end
    endgenerate
    assign a[N] = k3[N];
    assign g[0] = 1'b1;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_inc
            assign g[i+1] = g[i] & a[i];
            assign x3[i]  = a[i] ^ (g[i] & ~a[N]);  // a[N] = 1: pass a[N-1:0]
        end
    endgenerate
    assign x3[N] = g[N] & ~a[N];
endmodule

module baseline_krstic_signed #(
    parameter integer N = 4
) (
    input  signed [3*N-1:0] input_num,  // Signed 3n-bit input (same port as forward_converter)
    output [N-1:0] r0,
    output [N-1:0] r_minus1,
    output [N:0]   r1
);
    krstic_signed_core #(.N(N)) u_core (
        .x(input_num), .x1(r_minus1), .x2(r0), .x3(r1)
    );
endmodule
