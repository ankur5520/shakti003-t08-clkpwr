`timescale 1ns/1ps
module tb_c_banner;
 reg clk=0,reset_n=0;always #5 clk=~clk;
 wire uart_tx;
 wire [2:0] led_pwm;
 vsd_soc_min #(.CLK_HZ(12000000),.BAUD(1000000)) dut(
  .clk(clk),.reset_n(reset_n),.uart_tx(uart_tx),.led_pwm(led_pwm));
 wire green=led_pwm[0],blue=led_pwm[1],red=led_pwm[2];
 localparam integer DIV=12;
 `include "banner_count.vh"
 reg [7:0] expected[0:EXPECTED_BYTES-1];
 integer bytes_seen=0,cycles=0,k;
 reg [7:0] received;
 reg saw_blue=0;
 initial begin
  $readmemh("tests/banner_expected.mem",expected);
  repeat(8) @(negedge clk);reset_n=1;
 end
 always @(negedge clk) if(reset_n) begin
  cycles=cycles+1;
  if(blue===1'b1)saw_blue=1;
  if(cycles>1000000)$fatal(1,"C banner timed out: bytes=%0d/%0d",bytes_seen,EXPECTED_BYTES);
  if(bytes_seen==EXPECTED_BYTES)begin
   if(!saw_blue || green!==1'b1 || blue!==1'b0 || red!==1'b0)
    $fatal(1,"C arithmetic PASS LED state missing");
   $display("PASS: C banner, runtime sum 55 / hex 37, all %0d UART bytes, blue-to-green GPIO (%0d cycles)",bytes_seen,cycles);
   $finish;
  end
 end
 initial forever begin
  @(negedge uart_tx);
  if(reset_n)begin
   repeat(DIV+DIV/2) @(negedge clk);
   for(k=0;k<8;k=k+1)begin received[k]=uart_tx;repeat(DIV) @(negedge clk);end
   if(uart_tx!==1'b1)$fatal(1,"C UART stop bit missing");
   if(bytes_seen>=EXPECTED_BYTES || received!==expected[bytes_seen])
    $fatal(1,"C UART byte %0d mismatch: got %02x expected %02x",bytes_seen,received,expected[bytes_seen]);
   bytes_seen=bytes_seen+1;
  end
 end
endmodule
