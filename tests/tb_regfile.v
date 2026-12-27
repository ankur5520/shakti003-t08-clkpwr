`timescale 1ns/1ps
module tb_regfile;
 reg CLK=0;always #5 CLK=~CLK;
 reg [4:0] ADDR_IN=0,ADDR_1=0,ADDR_2=0;
 reg [31:0] D_IN=0;
 reg WE=0;
 wire [31:0] D_OUT_1,D_OUT_2;
 RegFile #(.addr_width(5),.data_width(32),.lo(0),.hi(31)) dut(
 .CLK(CLK),.ADDR_IN(ADDR_IN),.D_IN(D_IN),.WE(WE),.ADDR_1(ADDR_1),.ADDR_2(ADDR_2),
 .ADDR_3(5'd0),.ADDR_4(5'd0),.ADDR_5(5'd0),.D_OUT_1(D_OUT_1),.D_OUT_2(D_OUT_2),
 .D_OUT_3(),.D_OUT_4(),.D_OUT_5());
 reg [31:0] gold [0:31];integer i;
 initial begin
  for(i=0;i<32;i=i+1) gold[i]=0;
  for(i=1;i<32;i=i+1) begin
   @(negedge CLK);ADDR_IN=i;D_IN=0;WE=1;
   @(posedge CLK);#1;
  end
  for(i=0;i<600;i=i+1) begin
   @(negedge CLK);ADDR_IN=$random;D_IN=$random;WE=$random;
   ADDR_1=(i%3==0)?ADDR_IN:$random;
   ADDR_2=(i%4==0)?ADDR_IN:$random;
   if(WE && ADDR_IN!=0) gold[ADDR_IN]=D_IN;
   @(posedge CLK);#1;
   if(D_OUT_1!==gold[ADDR_1] || D_OUT_2!==gold[ADDR_2])
    $fatal(1,"Register-file data/collision mismatch at vector %0d",i);
  end
  $display("PASS: 600 synchronous dual-read register-file vectors, write-first collisions and x0 protection");$finish;
 end
endmodule
