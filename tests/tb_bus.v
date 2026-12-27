`timescale 1ns/1ps
module tb_bus;
    reg clk=0,reset_n=0;
    always #5 clk=~clk;
    reg [1:0] awvalid=0,wvalid=0,bready=0,arvalid=0,rready=0;
    reg [63:0] awaddr=0,wdata=0,araddr=0;
    reg [7:0] wstrb=0;
    reg [3:0] arsize=4'b1010;
    wire [1:0] awready,wready,arready,bvalid,rvalid;
    wire [3:0] bresp,rresp;
    wire [63:0] rdata;
    wire uart_tx;
    wire [2:0] led_pwm;
    vsd_bus_min dut(.*);
    task send_aw(input integer m,input [31:0] addr);
        begin
            @(negedge clk);awaddr[m*32+:32]=addr;awvalid[m]=1;
            @(posedge clk);while(!awready[m]) @(posedge clk);
            @(negedge clk);awvalid[m]=0;
        end
    endtask
    task send_w(input integer m,input [31:0] data,input [3:0] strobe);
        begin
            @(negedge clk);wdata[m*32+:32]=data;wstrb[m*4+:4]=strobe;wvalid[m]=1;
            @(posedge clk);while(!wready[m]) @(posedge clk);
            @(negedge clk);wvalid[m]=0;
        end
    endtask
    task check_b(input integer m,input [1:0] resp);
        begin
            wait(bvalid[m]);@(negedge clk);
            if(bresp[m*2+:2]!==resp) $fatal(1,"B response mismatch");
            repeat(3) begin
                @(negedge clk);
                if(!bvalid[m] || bresp[m*2+:2]!==resp) $fatal(1,"B response changed under backpressure");
            end
            bready[m]=1;@(negedge clk);bready[m]=0;
        end
    endtask
    task read_word(input integer m,input [31:0] addr,input [31:0] data,input [1:0] resp);
        begin
            @(negedge clk);araddr[m*32+:32]=addr;arvalid[m]=1;
            @(posedge clk);while(!arready[m]) @(posedge clk);
            @(negedge clk);arvalid[m]=0;
            wait(rvalid[m]);@(negedge clk);
            if(rresp[m*2+:2]!==resp || (resp==0 && rdata[m*32+:32]!==data))
                $fatal(1,"R response mismatch at %h: data=%h resp=%h",addr,rdata[m*32+:32],rresp[m*2+:2]);
            repeat(3) begin
                @(negedge clk);
                if(!rvalid[m] || rresp[m*2+:2]!==resp || (resp==0 && rdata[m*32+:32]!==data))
                    $fatal(1,"R response changed under backpressure");
            end
            rready[m]=1;@(negedge clk);rready[m]=0;
        end
    endtask
    initial begin
        repeat(5) @(negedge clk);reset_n=1;
        // AW first, W later.
        fork send_aw(0,32'h80000000);begin repeat(4) @(negedge clk);send_w(0,32'h12345678,4'hf);end join
        check_b(0,0);
        // W first, AW later, byte enables must preserve other lanes.
        fork send_w(0,32'haabbccdd,4'b0101);begin repeat(4) @(negedge clk);send_aw(0,32'h80000000);end join
        check_b(0,0);
        fork read_word(0,32'h80000000,32'h12bb56dd,0);read_word(1,32'h00001000,32'h80001137,0);join
        // GPIO and both error paths.
        fork send_aw(0,32'h00040100);send_w(0,32'h00004180,4'hf);join
        check_b(0,0);
        read_word(0,32'h00040100,32'h4180,0);
        read_word(0,32'hdead0000,0,2'b11);
        read_word(0,32'h80000001,0,2'b10);
        fork send_aw(0,32'h00001000);send_w(0,32'hffffffff,4'hf);join
        check_b(0,2'b11);
        $display("PASS: AW/W independence, byte writes, concurrent I/D reads, stable responses, ROM protection and errors");
        $finish;
    end
    initial begin #100000; $fatal(1,"Bus test timed out");end
endmodule
