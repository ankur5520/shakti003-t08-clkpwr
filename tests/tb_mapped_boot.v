`timescale 1ns/1ps
// Technology-mapped boot test, using the actual iCE40 RAM and LUT models.
module tb_mapped_boot;
 reg clk=0,reset_n=0;always #5 clk=~clk;
 wire uart_tx,led_green,led_blue,led_red;
 vsd_shakti_top dut(.reset_n(reset_n),.uart_rx(1'b1),
 .uart_tx(uart_tx),.led_green(led_green),.led_blue(led_blue),.led_red(led_red));
 // Yosys' oscillator simulation model is a black box. Inject its ideal
 // output here; physical oscillator accuracy is a board-level check.
 initial force dut.hfosc.CLKHF = clk;
 reg [135:0] banner=136'h5348414b5449204c45442064656d6f0d0a;
 reg [7:0] byte_rx;integer count=0,k,cycles=0;
 initial begin repeat(8) @(negedge clk);reset_n=1;end
 always @(negedge clk) begin
  cycles=cycles+1;
  if(cycles>100000) $fatal(1,"Mapped boot timed out, UART count=%0d",count);
  if(count==17 && dut.rgb.RGB0PWM===1'b1 && dut.rgb.RGB1PWM===1'b0 && dut.rgb.RGB2PWM===1'b0) begin
   $display("PASS: iCE40 technology-mapped SHAKTI boot, complete UART banner, first green LED (%0d cycles)",cycles);$finish;
  end
 end
 initial forever begin
  @(negedge uart_tx);
  if(reset_n) begin
   repeat(156) @(negedge clk);
   for(k=0;k<8;k=k+1) begin byte_rx[k]=uart_tx;repeat(104) @(negedge clk);end
   if(uart_tx!==1'b1) $fatal(1,"Mapped UART stop bit missing");
   if(count>=17 || byte_rx!==banner[8*(16-count)+:8]) $fatal(1,"Mapped UART byte %0d mismatch",count);
   count=count+1;
  end
 end
endmodule
