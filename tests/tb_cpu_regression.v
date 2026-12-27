`timescale 1ns/1ps
module tb_cpu_regression;
    reg clk=0,reset_n=0;
    always #5 clk=~clk;
    wire uart_tx;wire [2:0] led_pwm;
    vsd_soc_min dut(.clk(clk),.reset_n(reset_n),.uart_tx(uart_tx),.led_pwm(led_pwm));
    `include "regression_count.vh"
    reg [63:0] expected [0:EXPECTED_STORES-1];
    integer count=0,cycles=0;
    initial begin
        #1;
        $readmemh("tests/rv32i_regression.mem",dut.bus.rom);
        $readmemh("tests/rv32i_expected.mem",expected);
        repeat(8) @(negedge clk);reset_n=1;
    end
    always @(posedge clk) if(reset_n) begin
        cycles=cycles+1;
        if(cycles>50000) $fatal(1,"CPU regression timed out, stores %0d/%0d",count,EXPECTED_STORES);
        if(dut.bus.do_write && dut.bus.wr_ram) begin
            if(count>=EXPECTED_STORES || {dut.bus.wa,dut.bus.wd}!==expected[count])
                $fatal(1,"Store %0d mismatch: addr=%h data=%h expected=%h",count,dut.bus.wa,dut.bus.wd,expected[count]);
            count=count+1;
            if(count==EXPECTED_STORES) begin
                $display("PASS: %0d RV32I/CSR/trap store checks; ALU shifts/compares, hazards, load-use, x0, branches, JAL, MISA, CSR RMW, illegal MUL, MRET (%0d cycles)",count,cycles);
                $finish;
            end
        end
    end
endmodule
