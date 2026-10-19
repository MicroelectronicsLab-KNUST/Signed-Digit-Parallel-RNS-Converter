// Reverse-converter baseline: unsigned residue-to-binary converter of
//   S. J. Piestrak, "A high-speed realization of a residue to binary number system
//   converter", IEEE TCAS-II 42(10), 1995, pp. 661-663 (resources/16).
// X = |A + B + C - X1|_{2^{2n}-1} * 2^n + X2, eqs. (1)-(5), with X1 = <X>_{2^n+1},
// X2 = <X>_{2^n}, X3 = <X>_{2^n-1}:
//   A   = {rotr1(X3), rotr1(X3)}
//   B   = {~X2, 1...1}
//   C   = {b0, X1[n-1:1], b0, X1[n-1:1]},  b0 = X1[0] ^ X1[n]
//   -X1 = {1...1 (n-1), ~X1[n:0]}
// Two 2n-bit CSAs with end-around carry, then the 1's complement adder in the
// paper's high-speed (HS) form: S+C and S+C+1 in parallel and a 2n-bit 2:1 mux,
// which also yields the positive zero only (no end-around-carry loop).

module reverse_piestrak #(
    parameter integer N = 4
) (
    input  [N-1:0]   r_minus1,  // X3 = <X>_{2^n-1}
    input  [N-1:0]   r0,        // X2 = <X>_{2^n}
    input  [N:0]     r1,        // X1 = <X>_{2^n+1}
    output [3*N-1:0] x          // X in [0, M-1]
);
    localparam integer W = 2 * N;

    wire [N-1:0] r3 = {r_minus1[0], r_minus1[N-1:1]};
    wire [W-1:0] A  = {r3, r3};
    wire [W-1:0] B  = {~r0, {N{1'b1}}};
    wire         b0 = r1[0] ^ r1[N];
    wire [W-1:0] C  = {b0, r1[N-1:1], b0, r1[N-1:1]};
    wire [W-1:0] D  = {{(N-1){1'b1}}, ~r1};

    // CSA1 with EAC
    wire [W-1:0] s1 = A ^ B ^ C;
    wire [W-1:0] k1 = (A & B) | (A & C) | (B & C);
    wire [W-1:0] c1 = {k1[W-2:0], k1[W-1]};
    // CSA2 with EAC
    wire [W-1:0] s2 = s1 ^ c1 ^ D;
    wire [W-1:0] k2 = (s1 & c1) | (s1 & D) | (c1 & D);
    wire [W-1:0] c2 = {k2[W-2:0], k2[W-1]};
    // 1's complement (mod 2^{2n}-1) adder, HS version
    wire [W:0]   t0 = {1'b0, s2} + {1'b0, c2};
    wire [W:0]   t1 = {1'b0, s2} + {1'b0, c2} + 1'b1;
    wire [W-1:0] xs = t1[W] ? t1[W-1:0] : t0[W-1:0];

    assign x = {xs, r0};
endmodule

// Signed reference: Piestrak's unsigned converter followed by the usual sign
// correction to the balanced range [-M/2, M/2-1]: if X >= M/2 then X - M.
// Modulo 2^{3n}, -M = 2^n, so the correction increments the upper 2n bits.
module reverse_piestrak_signed #(
    parameter integer N = 4
) (
    input  [N-1:0]          r_minus1,
    input  [N-1:0]          r0,
    input  [N:0]            r1,
    output signed [3*N-1:0] x
);
    localparam [3*N-1:0] HALF = (64'd1 << (3*N-1)) - (64'd1 << (N-1));   // M/2
    wire [3*N-1:0] xu;
    reverse_piestrak #(.N(N)) u (.r_minus1(r_minus1), .r0(r0), .r1(r1), .x(xu));
    wire           neg = (xu >= HALF);
    wire [2*N-1:0] hi  = xu[3*N-1:N] + {{(2*N-1){1'b0}}, neg};
    assign x = {hi, xu[N-1:0]};
endmodule
