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
// The case (a, b) (Gallaher's (m, n) with m = a, n = -b) is selected from the
// parity of A and the signs / magnitudes of A and B; then
//   2N2 = A + a(2^n-1) - b(2^n+1),  2N1 = B + a(2^n-1) + b(2^n+1),
// both even, and X = {N2, N1, R0}. Architecture as Gallaher Fig. 2: two adders for
// A and B, a case evaluator selecting two constants, two adders, a 1-bit shift.
// Both selection rules were checked exhaustively (n = 3..8) against Python models.

module reverse_gallaher_unsigned #(
    parameter integer N = 4
) (
    input  [N-1:0]   r_minus1,  // <X>_{2^n-1}, 0..2^n-2
    input  [N-1:0]   r0,        // <X>_{2^n}
    input  [N:0]     r1,        // <X>_{2^n+1}, 0..2^n
    output [3*N-1:0] x          // X in [0, M-1]
);
    localparam integer W = N + 3;
    localparam signed [W-1:0] M1 = (1 <<< N) - 1;
    localparam signed [W-1:0] P1 = (1 <<< N) + 1;
    localparam signed [W-1:0] TN = (1 <<< N);

    wire signed [W-1:0] A = $signed({3'b0, r_minus1}) + $signed({2'b0, r1}) - $signed({2'b0, r0, 1'b0});
    wire signed [W-1:0] B = $signed({3'b0, r_minus1}) - $signed({2'b0, r1});

    // Case evaluator: constants K2 = a(2^n-1) - b(2^n+1), K1 = a(2^n-1) + b(2^n+1)
    reg signed [W-1:0] K2, K1;
    always @(*) begin
        if (A[0]) begin                                    // a + b odd
            if (A > TN)       begin K2 = -P1;          K1 = P1;          end  // (0, 1)
            else if (A < -TN) begin K2 = 2*M1 + P1;    K1 = 2*M1 - P1;   end  // (2,-1)
            else              begin K2 = M1;           K1 = M1;          end  // (1, 0)
        end else begin                                     // a + b even
            if (A >= 0 && B >= 0)   begin K2 = 0;        K1 = 0;        end  // (0, 0)
            else if (A < 0 && B > 0) begin K2 = M1 + P1; K1 = M1 - P1;  end  // (1,-1)
            else if (A > 0 && B < 0) begin K2 = M1 - P1; K1 = M1 + P1;  end  // (1, 1)
            else                    begin K2 = 2*M1;     K1 = 2*M1;     end  // (2, 0)
        end
    end

    wire signed [W-1:0] S2 = A + K2;   // 2*N2
    wire signed [W-1:0] S1 = B + K1;   // 2*N1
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
    localparam integer W = N + 3;
    localparam signed [W-1:0] M1 = (1 <<< N) - 1;
    localparam signed [W-1:0] P1 = (1 <<< N) + 1;
    localparam signed [W-1:0] TN = (1 <<< N);

    wire signed [W-1:0] A = $signed({3'b0, r_minus1}) + $signed({2'b0, r1}) - $signed({2'b0, r0, 1'b0});
    wire signed [W-1:0] B = $signed({3'b0, r_minus1}) - $signed({2'b0, r1});

    // N2 is signed, so a in {-1..2}, b in {-1..2}: 8 cases.
    reg signed [W-1:0] K2, K1;
    always @(*) begin
        if (A[0]) begin
            if (A < 0) begin K2 = M1;   K1 = M1;   end                          // (1, 0)
            else       begin K2 = -P1;  K1 = P1;   end                          // (0, 1)
        end else if (A > TN) begin
            if (B < -2) begin K2 = -2*P1;     K1 = 2*P1;      end               // (0, 2)
            else        begin K2 = -M1 - P1;  K1 = -M1 + P1;  end               // (-1,1)
        end else if (A < -TN) begin
            if (B <= 0) begin K2 = 2*M1;      K1 = 2*M1;      end               // (2, 0)
            else        begin K2 = M1 + P1;   K1 = M1 - P1;   end               // (1,-1)
        end else if (A == TN) begin
            if (B <= -2) begin K2 = M1 - P1;  K1 = M1 + P1;   end               // (1, 1)
            else         begin K2 = -M1 - P1; K1 = -M1 + P1;  end               // (-1,1)
        end else if (A == -TN) begin
            if (B < 0)  begin K2 = 2*M1;      K1 = 2*M1;      end               // (2, 0)
            else        begin K2 = 0;         K1 = 0;         end               // (0, 0)
        end else begin
            if (B >= 0) begin K2 = 0;         K1 = 0;         end               // (0, 0)
            else        begin K2 = M1 - P1;   K1 = M1 + P1;   end               // (1, 1)
        end
    end

    wire signed [W-1:0] S2 = A + K2;   // 2*N2, N2 signed
    wire signed [W-1:0] S1 = B + K1;   // 2*N1
    assign x = {S2[N:1], S1[N:1], r0};
endmodule
