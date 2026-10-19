// Wrapper so that tb_forward_converter.sv, its vectors (gen_vectors.py) and its
// exhaustive signed sweep can be reused unchanged for baseline_krstic_signed.
module forward_converter #(
    parameter integer N = 4
) (
    input  signed [3*N-1:0] input_num,
    output [N-1:0] r0,
    output [N-1:0] r_minus1,
    output [N:0]   r1
);
    baseline_krstic_signed #(.N(N)) u (
        .input_num(input_num), .r0(r0), .r_minus1(r_minus1), .r1(r1)
    );
endmodule
