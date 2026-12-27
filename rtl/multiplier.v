// Temporary unsigned multiplier for SHAKTI MULSTAGES=2.
// Signed conversion/correction is already performed by mkmuldiv.
module multiplier(input wire CLK, input wire [31:0] A, B, output reg [63:0] P);
    reg [63:0] product_stage1;
    always @(posedge CLK) begin
        product_stage1 <= A * B;
        P <= product_stage1;
    end
endmodule
