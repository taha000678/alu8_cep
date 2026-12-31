// 8-bit carry-lookahead adder: two 4-bit lookahead groups with a
// second-level lookahead for the group carries.
// c7 is the carry into bit 7, needed for the signed-overflow flag.
`default_nettype none
module cla4 (
    input  wire [3:0] g,
    input  wire [3:0] p,
    input  wire       cin,
    output wire [3:0] c,     // carry INTO each bit of the group
    output wire       gg,    // group generate
    output wire       gp     // group propagate
);
    assign c[0] = cin;
    assign c[1] = g[0] | (p[0] & cin);
    assign c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & cin);
    assign c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0])
                | (p[2] & p[1] & p[0] & cin);
    assign gg   = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1])
                | (p[3] & p[2] & p[1] & g[0]);
    assign gp   = &p;
endmodule

module adder_cla (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    output wire [7:0] sum,
    output wire       c7,
    output wire       cout
);
    wire [7:0] g = a & b;
    wire [7:0] p = a ^ b;
    wire [7:0] c;
    wire gg0, gp0, gg1, gp1;

    wire c4 = gg0 | (gp0 & cin);

    cla4 u_lo (.g(g[3:0]), .p(p[3:0]), .cin(cin), .c(c[3:0]), .gg(gg0), .gp(gp0));
    cla4 u_hi (.g(g[7:4]), .p(p[7:4]), .cin(c4),  .c(c[7:4]), .gg(gg1), .gp(gp1));

    assign sum  = p ^ c;
    assign c7   = c[7];
    assign cout = gg1 | (gp1 & gg0) | (gp1 & gp0 & cin);
endmodule
`default_nettype wire
