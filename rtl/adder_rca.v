// 8-bit ripple-carry adder: eight chained full adders.
// c7 is the carry into bit 7, needed for the signed-overflow flag.
`default_nettype none
module adder_rca (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    output wire [7:0] sum,
    output wire       c7,
    output wire       cout
);
    wire [8:0] c;
    assign c[0] = cin;

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : g_fa
            assign sum[i] = a[i] ^ b[i] ^ c[i];
            assign c[i+1] = (a[i] & b[i]) | (c[i] & (a[i] ^ b[i]));
        end
    endgenerate

    assign c7   = c[7];
    assign cout = c[8];
endmodule
`default_nettype wire
