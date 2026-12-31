// 8-bit synchronous ALU, CLA adder.
// Two register stages: inputs are captured on enabled edge n, and the result
// and flags appear after enabled edge n+1 (latency = 2 enabled clock edges).
// rst is synchronous, active high, and has priority over en.
// en = 0 holds every register.
`default_nettype none
module alu8_cla (
    input  wire       clk,
    input  wire       rst,
    input  wire       en,
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire [2:0] op,
    output reg  [7:0] y,
    output reg        z,
    output reg        n,
    output reg        c,
    output reg        v
);
    localparam OP_ADD = 3'b000, OP_SUB = 3'b001, OP_AND = 3'b010,
               OP_OR  = 3'b011, OP_XOR = 3'b100, OP_NOT = 3'b101,
               OP_LSL = 3'b110, OP_LSR = 3'b111;

    // Stage 1: input registers
    reg [7:0] a_q, b_q;
    reg [2:0] op_q;

    // A - B = A + ~B + 1, so the carry out means "no borrow"
    wire       sub = (op_q == OP_SUB);
    wire [7:0] sum;
    wire       c7, cout;

    adder_cla u_add (
        .a(a_q), .b(b_q ^ {8{sub}}), .cin(sub),
        .sum(sum), .c7(c7), .cout(cout)
    );

    reg [7:0] y_d;
    reg       c_d, v_d;

    always @* begin
        c_d = 1'b0;
        v_d = 1'b0;
        case (op_q)
            OP_ADD, OP_SUB: begin
                y_d = sum;
                c_d = cout;
                v_d = cout ^ c7;
            end
            OP_AND:  y_d = a_q & b_q;
            OP_OR:   y_d = a_q | b_q;
            OP_XOR:  y_d = a_q ^ b_q;
            OP_NOT:  y_d = ~a_q;
            OP_LSL:  {c_d, y_d} = {a_q, 1'b0};
            default: {y_d, c_d} = {1'b0, a_q};   // OP_LSR
        endcase
    end

    // Stage 2: output registers
    always @(posedge clk) begin
        if (rst) begin
            a_q  <= 8'd0;
            b_q  <= 8'd0;
            op_q <= 3'd0;
            y    <= 8'd0;
            z    <= 1'b1;            // result register is zero after reset
            n    <= 1'b0;
            c    <= 1'b0;
            v    <= 1'b0;
        end else if (en) begin
            a_q  <= a;
            b_q  <= b;
            op_q <= op;
            y    <= y_d;
            z    <= (y_d == 8'd0);
            n    <= y_d[7];
            c    <= c_d;
            v    <= v_d;
        end
    end
endmodule
`default_nettype wire
