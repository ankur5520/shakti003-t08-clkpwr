// Verilog-only reduction: explicit iCE40 BRAM register file for 32 RV32 GPRs.
// Two read banks share writes. mkstage1 adds a synchronous operand-read cycle.
// Debug read ports 3-5 are disabled. x0 remains hardwired to zero.
module RegFile #(parameter addr_width=5,data_width=32,lo=0,hi=31)(
 input wire CLK,input wire [addr_width-1:0] ADDR_IN,
 input wire [data_width-1:0] D_IN,input wire WE,
 input wire [addr_width-1:0] ADDR_1,ADDR_2,ADDR_3,ADDR_4,ADDR_5,
 output wire [data_width-1:0] D_OUT_1,D_OUT_2,D_OUT_3,D_OUT_4,D_OUT_5);
 wire [31:0] q1,q2;
 wire wen=WE && ADDR_IN!=0;
 reg zero1,zero2,collision1,collision2;
 reg [31:0] collision_data;
 always @(posedge CLK) begin
  zero1<=(ADDR_1==0);zero2<=(ADDR_2==0);
  collision1<=wen && ADDR_IN==ADDR_1;
  collision2<=wen && ADDR_IN==ADDR_2;
  collision_data<=D_IN;
 end
 SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0)) bank1_0(
  .RCLK(CLK),.RCLKE(1'b1),.RE(1'b1),.RADDR({6'd0,ADDR_1}),
  .RDATA(q1[0+:16]),.WCLK(CLK),.WCLKE(1'b1),.WE(wen),
  .WADDR({6'd0,ADDR_IN}),.WDATA(D_IN[0+:16]),.MASK(16'd0));
 SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0)) bank1_1(
  .RCLK(CLK),.RCLKE(1'b1),.RE(1'b1),.RADDR({6'd0,ADDR_1}),
  .RDATA(q1[16+:16]),.WCLK(CLK),.WCLKE(1'b1),.WE(wen),
  .WADDR({6'd0,ADDR_IN}),.WDATA(D_IN[16+:16]),.MASK(16'd0));
 SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0)) bank2_0(
  .RCLK(CLK),.RCLKE(1'b1),.RE(1'b1),.RADDR({6'd0,ADDR_2}),
  .RDATA(q2[0+:16]),.WCLK(CLK),.WCLKE(1'b1),.WE(wen),
  .WADDR({6'd0,ADDR_IN}),.WDATA(D_IN[0+:16]),.MASK(16'd0));
 SB_RAM40_4K #(.READ_MODE(0),.WRITE_MODE(0)) bank2_1(
  .RCLK(CLK),.RCLKE(1'b1),.RE(1'b1),.RADDR({6'd0,ADDR_2}),
  .RDATA(q2[16+:16]),.WCLK(CLK),.WCLKE(1'b1),.WE(wen),
  .WADDR({6'd0,ADDR_IN}),.WDATA(D_IN[16+:16]),.MASK(16'd0));
 assign D_OUT_1=zero1 ? 32'd0 : collision1 ? collision_data : q1;
 assign D_OUT_2=zero2 ? 32'd0 : collision2 ? collision_data : q2;
 assign D_OUT_3=0;assign D_OUT_4=0;assign D_OUT_5=0;
 // synopsys translate_off
 initial if(addr_width!=5 || data_width!=32 || lo!=0 || hi!=31)
  $fatal(1,"This temporary RegFile supports only 32 x 32-bit GPRs");
 // synopsys translate_on
endmodule
