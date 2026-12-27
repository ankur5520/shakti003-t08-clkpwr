`timescale 1ns/1ps
module tb_mapped_regression;
    reg clk=0,reset_n=0;
    always #5 clk=~clk;
    wire uart_tx;wire led_green,led_blue,led_red;
    vsd_shakti_top dut(.reset_n(reset_n),.uart_rx(1'b1),.uart_tx(uart_tx),
 .led_green(led_green),.led_blue(led_blue),.led_red(led_red));
 // Yosys' oscillator simulation model is a black box. Inject its ideal
 // output here; physical oscillator accuracy is a board-level check.
 initial force dut.hfosc.CLKHF = clk;
    `include "regression_count.vh"
    reg [63:0] expected [0:EXPECTED_STORES-1];
    integer count=0,cycles=0;
    initial begin
        #1;
        $readmemh("tests/rv32i_expected.mem",expected);
        repeat(8) @(negedge clk);reset_n=1;
    end
    always @(posedge clk) if(reset_n) begin
        cycles=cycles+1;
        if(cycles>50000) $fatal(1,"CPU regression timed out, stores %0d/%0d",count,EXPECTED_STORES);
        if(dut.\soc.bus.have_aw [0] && dut.\soc.bus.have_w [0] && !dut.\soc.bus.bvalid [0] && dut.\soc.bus.wa [31:12]==20'h80000) begin
            if(count>=EXPECTED_STORES || {dut.\soc.bus.wa ,dut.\soc.bus.wd }!==expected[count])
                $fatal(1,"Store %0d mismatch: addr=%h data=%h expected=%h",count,dut.\soc.bus.wa ,dut.\soc.bus.wd ,expected[count]);
            count=count+1;
            if(count==EXPECTED_STORES) begin
                $display("PASS: mapped %0d RV32I/CSR/trap store checks; ALU shifts/compares, hazards, load-use, x0, branches, JAL, MISA, CSR RMW, illegal MUL, MRET (%0d cycles)",count,cycles);
                $finish;
            end
        end
    end
endmodule
