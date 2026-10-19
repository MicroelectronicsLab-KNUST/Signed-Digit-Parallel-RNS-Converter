// Self-checking testbench for the digit-parallel reverse converters.
//   SIGNED = 1: reverse_signed (PIESTRAK = 0) or reverse_piestrak_signed (PIESTRAK = 1),
//               forward partner forward_converter (signed input)
//   SIGNED = 0: reverse_gallaher_unsigned (PIESTRAK = 0) or reverse_piestrak
//               (PIESTRAK = 1), forward partner baseline_krstic
//  Phase 1: golden residues from ref_model.py -> reverse -> expected X.
//           Signed vectors (vectors/vec_n<N>.hex, {x, r-1, r0, r1}) cover the whole
//           3n-bit word; words outside [-M/2, M/2-1] must come back as x +- M.
//           Unsigned vectors (vectors/base_n<N>.hex, {x, r-1, r0, r1, r1dim}).
//  Phase 2 (N <= SWEEP_MAX_N): round trip reverse(forward(X)) == X for every input
//           word (signed: all 3n-bit words, with the aliasing rule; unsigned: 0..M-1).
//  Phase 3 (N <= SWEEP_MAX_N): every canonical residue triple -> reverse -> X must be
//           in range and have exactly those residues (behavioural %), i.e.
//           forward(reverse(r)) == r without relying on the forward RTL.
// Plusargs: +VEC=<file> +NVEC=<count>
`timescale 1ns / 1ps

module tb_reverse;
    parameter integer N = 4;
    parameter integer SIGNED = 1;
    parameter integer PIESTRAK = 0;
    parameter integer SWEEP_MAX_N = 8;
    localparam integer WV = 7*N + 2;   // wide enough for both vector formats
    localparam integer MAXV = 1 << 22;
    localparam longint M1 = (64'sd1 <<< N) - 1;
    localparam longint M0 = (64'sd1 <<< N);
    localparam longint P1 = (64'sd1 <<< N) + 1;
    localparam longint M  = M1 * M0 * P1;
    localparam longint LO = SIGNED ? -(M / 2) : 0;
    localparam longint HI = SIGNED ? M / 2 - 1 : M - 1;

    // forward partner (phase 2)
    reg  [3*N-1:0] xin;
    wire [N-1:0]   f_rm1, f_r0;
    wire [N:0]     f_r1;
    wire [3*N-1:0] x_rt;
    // reverse under direct test (phases 1, 3)
    reg  [N-1:0]   t_rm1, t_r0;
    reg  [N:0]     t_r1;
    wire [3*N-1:0] x_t;

    generate
        if (SIGNED && PIESTRAK) begin : g_ps
            forward_converter #(.N(N)) fwd (.input_num(xin), .r0(f_r0), .r_minus1(f_rm1), .r1(f_r1));
            reverse_piestrak_signed #(.N(N)) rev_rt (.r_minus1(f_rm1), .r0(f_r0), .r1(f_r1), .x(x_rt));
            reverse_piestrak_signed #(.N(N)) rev_t  (.r_minus1(t_rm1), .r0(t_r0), .r1(t_r1), .x(x_t));
        end else if (SIGNED) begin : g_s
            forward_converter #(.N(N)) fwd (.input_num(xin), .r0(f_r0), .r_minus1(f_rm1), .r1(f_r1));
            reverse_signed #(.N(N)) rev_rt (.r_minus1(f_rm1), .r0(f_r0), .r1(f_r1), .x(x_rt));
            reverse_signed #(.N(N)) rev_t  (.r_minus1(t_rm1), .r0(t_r0), .r1(t_r1), .x(x_t));
        end else if (PIESTRAK) begin : g_p
            baseline_krstic #(.N(N)) fwd (.input_num(xin), .r0(f_r0), .r_minus1(f_rm1), .r1(f_r1));
            reverse_piestrak #(.N(N)) rev_rt (.r_minus1(f_rm1), .r0(f_r0), .r1(f_r1), .x(x_rt));
            reverse_piestrak #(.N(N)) rev_t  (.r_minus1(t_rm1), .r0(t_r0), .r1(t_r1), .x(x_t));
        end else begin : g_u
            baseline_krstic #(.N(N)) fwd (.input_num(xin), .r0(f_r0), .r_minus1(f_rm1), .r1(f_r1));
            reverse_gallaher_unsigned #(.N(N)) rev_rt (.r_minus1(f_rm1), .r0(f_r0), .r1(f_r1), .x(x_rt));
            reverse_gallaher_unsigned #(.N(N)) rev_t  (.r_minus1(t_rm1), .r0(t_r0), .r1(t_r1), .x(x_t));
        end
    endgenerate

    function automatic longint as_int(input [3*N-1:0] w);
        longint v;
        begin
            v = longint'(w);
            if (SIGNED && w[3*N-1]) v = v - (64'sd1 <<< (3*N));
            as_int = v;
        end
    endfunction

    function automatic longint fold(input longint v);   // alias partner in range
        begin
            if (v < LO) fold = v + M;
            else if (v > HI) fold = v - M;
            else fold = v;
        end
    endfunction

    function automatic longint pmod(input longint v, input longint m);
        longint r;
        begin
            r = v % m;
            if (r < 0) r = r + m;
            pmod = r;
        end
    endfunction

    reg [WV-1:0] mem [0:MAXV-1];
    reg [1023:0] vec_file;
    integer nvec, i, errors, checked;
    longint v, got, a, b, c;
    reg [3*N-1:0] vx;

    task automatic fail(input longint exp_x, input longint got_x, input [8*8-1:0] tag);
        begin
            errors = errors + 1;
            if (errors <= 10)
                $display("FAIL %0s N=%0d SIGNED=%0d: exp %0d got %0d (r=%0d,%0d,%0d)",
                         tag, N, SIGNED, exp_x, got_x, t_rm1, t_r0, t_r1);
        end
    endtask

    initial begin
        errors = 0;
        checked = 0;
        if (!$value$plusargs("VEC=%s", vec_file) || !$value$plusargs("NVEC=%d", nvec)) begin
            $display("ERROR: +VEC=<file> +NVEC=<count> required");
            $finish;
        end
        if (nvec > MAXV) begin
            $display("ERROR: NVEC=%0d exceeds MAXV=%0d", nvec, MAXV);
            $finish;
        end
        $readmemh(vec_file, mem, 0, nvec - 1);

        // Phase 1: golden residues from the Python reference model.
        for (i = 0; i < nvec; i = i + 1) begin
            if (SIGNED) {vx, t_rm1, t_r0, t_r1} = mem[i][6*N:0];
            else        {vx, t_rm1, t_r0, t_r1} = mem[i][7*N+1:N+1];
            #1;
            checked = checked + 1;
            if (as_int(x_t) != fold(as_int(vx))) fail(fold(as_int(vx)), as_int(x_t), "vec");
        end
        $display("N=%0d SIGNED=%0d vectors: checked=%0d errors=%0d", N, SIGNED, checked, errors);

        if (N <= SWEEP_MAX_N) begin
            // Phase 2: round trip through the forward converter, every input word.
            if (SIGNED) begin
                for (v = -(64'sd1 <<< (3*N-1)); v < (64'sd1 <<< (3*N-1)); v = v + 1) begin
                    xin = v[3*N-1:0];
                    #1;
                    checked = checked + 1;
                    if (as_int(x_rt) != fold(v)) fail(fold(v), as_int(x_rt), "rt");
                end
            end else begin
                for (v = 0; v < M; v = v + 1) begin
                    xin = v[3*N-1:0];
                    #1;
                    checked = checked + 1;
                    if (as_int(x_rt) != v) fail(v, as_int(x_rt), "rt");
                end
            end
            $display("N=%0d SIGNED=%0d round trip done: total checked=%0d errors=%0d", N, SIGNED, checked, errors);

            // Phase 3: every canonical residue triple.
            for (a = 0; a < M1; a = a + 1)
                for (b = 0; b < M0; b = b + 1)
                    for (c = 0; c < P1; c = c + 1) begin
                        t_rm1 = a[N-1:0]; t_r0 = b[N-1:0]; t_r1 = c[N:0];
                        #1;
                        checked = checked + 1;
                        got = as_int(x_t);
                        if (got < LO || got > HI || pmod(got, M1) != a || pmod(got, M0) != b
                            || pmod(got, P1) != c)
                            fail(-1, got, "res");
                    end
            $display("N=%0d SIGNED=%0d residue sweep done: total checked=%0d errors=%0d", N, SIGNED, checked, errors);
        end

        $display("RESULT N=%0d SIGNED=%0d checked=%0d errors=%0d %s", N, SIGNED, checked, errors,
                 errors == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
