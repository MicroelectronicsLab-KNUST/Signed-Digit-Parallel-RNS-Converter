// Self-checking testbench for the Krstic et al. (2016) baseline encoder.
// Checks both tops: baseline_krstic (d tied to 1) and baseline_krstic_d1 with
// d = 1 (standard residue) and d = 0 (diminished-1, <X-1>_{2^n+1}).
//  Phase 1: replay golden vectors from ref_model.py (vectors/base_n<N>.hex).
//  Phase 2 (N <= SWEEP_MAX_N): exhaustive sweep of X = 0..M-1 against a
//           behavioural golden model (%, independent of the RTL).
// Plusargs: +VEC=<file> +NVEC=<count>
`timescale 1ns / 1ps

module tb_baseline_krstic;
    parameter integer N = 4;
    parameter integer SWEEP_MAX_N = 8;
    localparam integer W = 7*N + 2;
    localparam integer MAXV = 1 << 22;
    localparam longint M = ((64'd1 << N) - 1) * (64'd1 << N) * ((64'd1 << N) + 1);

    reg  [3*N-1:0] x;
    wire [N-1:0] r0, r_minus1, r0_d, r_minus1_d, r0_s, r_minus1_s;
    wire [N:0]   r1, r1_d, r1_s;

    baseline_krstic #(.N(N)) dut (
        .input_num(x), .r0(r0), .r_minus1(r_minus1), .r1(r1)
    );
    baseline_krstic_d1 #(.N(N)) dut_s (     // d = 1
        .input_num(x), .d(1'b1), .r0(r0_s), .r_minus1(r_minus1_s), .r1(r1_s)
    );
    baseline_krstic_d1 #(.N(N)) dut_d (     // d = 0
        .input_num(x), .d(1'b0), .r0(r0_d), .r_minus1(r_minus1_d), .r1(r1_d)
    );

    reg [W-1:0] mem [0:MAXV-1];
    reg [1023:0] vec_file;
    integer nvec, i, errors, checked;
    reg [N-1:0] e_rm1, e_r0;
    reg [N:0]   e_r1, e_rd;

    task automatic compare(input [N-1:0] a_rm1, input [N-1:0] a_r0,
                           input [N:0] a_r1, input [N:0] a_rd);
        begin
            checked = checked + 1;
            if (r_minus1 !== a_rm1 || r0 !== a_r0 || r1 !== a_r1 ||
                r_minus1_s !== a_rm1 || r0_s !== a_r0 || r1_s !== a_r1 ||
                r_minus1_d !== a_rm1 || r0_d !== a_r0 || r1_d !== a_rd) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("FAIL N=%0d x=%0d: got (r-1,r0,r1,r1dim)=(%0d,%0d,%0d,%0d) exp (%0d,%0d,%0d,%0d)",
                             N, x, r_minus1, r0, r1, r1_d, a_rm1, a_r0, a_r1, a_rd);
            end
        end
    endtask

    longint v;

    initial begin
        errors = 0;
        checked = 0;
        if (!$value$plusargs("VEC=%s", vec_file)) begin
            $display("ERROR: +VEC=<file> required");
            $finish;
        end
        if (!$value$plusargs("NVEC=%d", nvec)) begin
            $display("ERROR: +NVEC=<count> required");
            $finish;
        end
        if (nvec > MAXV) begin
            $display("ERROR: NVEC=%0d exceeds MAXV=%0d", nvec, MAXV);
            $finish;
        end
        $readmemh(vec_file, mem, 0, nvec - 1);

        // Phase 1: golden vectors from the Python reference model.
        for (i = 0; i < nvec; i = i + 1) begin
            {x, e_rm1, e_r0, e_r1, e_rd} = mem[i];
            #1;
            compare(e_rm1, e_r0, e_r1, e_rd);
        end
        $display("N=%0d vectors: checked=%0d errors=%0d", N, checked, errors);

        // Phase 2: exhaustive sweep of the unsigned range 0..M-1.
        if (N <= SWEEP_MAX_N) begin
            for (v = 0; v < M; v = v + 1) begin
                x = v[3*N-1:0];
                #1;
                compare(N'(v % ((64'd1 << N) - 1)),
                        N'(v % (64'd1 << N)),
                        (N+1)'(v % ((64'd1 << N) + 1)),
                        (N+1)'((v + (64'd1 << N)) % ((64'd1 << N) + 1)));  // <v-1>
            end
            $display("N=%0d sweep done: total checked=%0d errors=%0d", N, checked, errors);
        end

        $display("RESULT N=%0d checked=%0d errors=%0d %s", N, checked, errors,
                 errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
