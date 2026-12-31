// Self-checking testbench. Choose the design with -DDUT=alu8_rca or alu8_cla.
// The reference model uses integer arithmetic, not the RTL's adder structure.
`timescale 1ns/1ps
`ifndef DUT
`define DUT alu8_rca
`endif
`define STR2(x) `"x`"
`define STR(x) `STR2(x)
module tb_alu8;
    reg clk = 0, rst = 0, en = 0;
    reg [7:0] a = 0, b = 0;
    reg [2:0] op = 0;
    wire [7:0] y;
    wire z, n, c, v;

`ifdef GL_PINS
    supply1 VPWR; supply0 VGND;
    `DUT dut (.VPWR(VPWR), .VGND(VGND), .clk(clk), .rst(rst), .en(en),
              .a(a), .b(b), .op(op), .y(y), .z(z), .n(n), .c(c), .v(v));
`else
    `DUT dut (.clk(clk), .rst(rst), .en(en), .a(a), .b(b), .op(op),
              .y(y), .z(z), .n(n), .c(c), .v(v));
`endif

    always #10 clk = ~clk;            // 20 ns, 50 MHz

    // Reference model: packed {y, z, n, c, v}
    function [11:0] model(input [2:0] fop, input [7:0] fa, input [7:0] fb);
        integer ua, ub, sa, sb, r;
        reg [7:0] fy; reg fc, fv;
        begin
            ua = fa; ub = fb;
            sa = fa[7] ? ua - 256 : ua;
            sb = fb[7] ? ub - 256 : ub;
            fc = 0; fv = 0;
            case (fop)
                0: begin fy = ua + ub; fc = (ua + ub > 255);
                         r = sa + sb; fv = (r > 127) || (r < -128); end
                1: begin fy = ua - ub; fc = (ua >= ub);
                         r = sa - sb; fv = (r > 127) || (r < -128); end
                2: fy = fa & fb;
                3: fy = fa | fb;
                4: fy = fa ^ fb;
                5: fy = 255 - ua;
                6: begin fy = ua * 2; fc = (ua >= 128); end
                default: begin fy = ua / 2; fc = ua % 2; end
            endcase
            model = {fy, fy == 8'd0, fy[7], fc, fv};
        end
    endfunction

    // Mirrors the two register stages
    reg [18:0] m_in;
    reg [11:0] m_out;
    integer checks = 0, errors = 0;

    // Drive on the falling edge, sample just before the next one
    task step(input r, input e, input [2:0] o, input [7:0] x, input [7:0] w);
        begin
            rst = r; en = e; op = o; a = x; b = w;
            @(posedge clk);
            if (r) begin
                m_in = 0; m_out = 12'b0000_0000_1000;
            end else if (e) begin
                m_out = model(m_in[18:16], m_in[15:8], m_in[7:0]);
                m_in  = {o, x, w};
            end
            @(negedge clk);
            checks = checks + 1;
            if ({y, z, n, c, v} !== m_out) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("FAIL t=%0t got y=%h zncv=%b%b%b%b, expected y=%h zncv=%b",
                             $time, y, z, n, c, v, m_out[11:4], m_out[3:0]);
            end
        end
    endtask

    // One operation from idle, with a hand-computed answer and a latency check
    task directed(input [2:0] o, input [7:0] x, input [7:0] w,
                  input [7:0] ey, input [3:0] ef);
        begin
            step(1, 0, 0, 0, 0);
            step(0, 1, o, x, w);
            if (y !== 8'h00) begin
                errors = errors + 1; $display("FAIL latency: result after 1 edge");
            end
            step(0, 1, 0, 0, 0);
            checks = checks + 1;
            if ({y, z, n, c, v} !== {ey, ef}) begin
                errors = errors + 1;
                $display("FAIL directed op=%b a=%h b=%h got %h %b%b%b%b want %h %b",
                         o, x, w, y, z, n, c, v, ey, ef);
            end
        end
    endtask

    integer i, j, k, seed = 32'h23C9;
    reg [31:0] rn;

    initial begin
`ifdef VCD
        $dumpfile(`VCD); $dumpvars(0, tb_alu8);
`endif
        @(negedge clk);
        step(1, 0, 3'd5, 8'hAA, 8'h55);      // reset, with en low
        step(1, 1, 3'd5, 8'hAA, 8'h55);      // reset beats enable

        //        op      a      b      y      ZNCV
        directed(3'b000, 8'h7F, 8'h01, 8'h80, 4'b0101);  // + overflow
        directed(3'b000, 8'h80, 8'h80, 8'h00, 4'b1011);  // - overflow, zero
        directed(3'b000, 8'hFF, 8'h01, 8'h00, 4'b1010);  // carry, no overflow
        directed(3'b001, 8'h05, 8'h05, 8'h00, 4'b1010);  // equal: no borrow
        directed(3'b001, 8'h00, 8'h01, 8'hFF, 4'b0100);  // borrow
        directed(3'b001, 8'h80, 8'h01, 8'h7F, 4'b0011);  // signed overflow
        directed(3'b010, 8'hF0, 8'h3C, 8'h30, 4'b0000);
        directed(3'b011, 8'hF0, 8'h0C, 8'hFC, 4'b0100);
        directed(3'b100, 8'hFF, 8'hFF, 8'h00, 4'b1000);
        directed(3'b101, 8'hFF, 8'h12, 8'h00, 4'b1000);
        directed(3'b110, 8'h81, 8'h00, 8'h02, 4'b0010);
        directed(3'b111, 8'h01, 8'h00, 8'h00, 4'b1010);

        // Enable low for several cycles while the inputs keep changing
        step(0, 1, 3'b000, 8'h12, 8'h34);
        step(0, 1, 3'b001, 8'h50, 8'h10);
        for (i = 0; i < 6; i = i + 1) step(0, 0, i, 8'h11 * i, ~i);
        step(0, 1, 3'b000, 0, 0);
        step(1, 1, 3'b000, 8'hFF, 8'hFF);    // reset in mid-stream
        step(0, 0, 3'b000, 0, 0);

        // Random operations, 1 in 8 disabled, 1 in 64 reset
        for (i = 0; i < 2000; i = i + 1) begin
            rn = $random(seed);
            step(rn[24:19] == 0, rn[27:25] != 0, rn[18:16], rn[15:8], rn[7:0]);
        end

`ifndef QUICK
        // Every opcode with every A and B: 8 x 256 x 256 = 524,288 cases
        for (k = 0; k < 8; k = k + 1)
            for (i = 0; i < 256; i = i + 1)
                for (j = 0; j < 256; j = j + 1) step(0, 1, k, i, j);
        step(0, 1, 0, 0, 0);
`endif
        $display("%s: %0d checks, %0d errors: %s", `STR(`DUT), checks, errors,
                 errors == 0 ? "PASS" : "FAIL");
        if (errors != 0) $fatal(1);
        $finish;
    end
endmodule
