`timescale 1ns/1ps
module tb_multiplier;
    reg CLK=0;
    always #5 CLK=~CLK;
    reg [31:0] A=0,B=0;
    wire [63:0] P;
    multiplier dut(.CLK(CLK),.A(A),.B(B),.P(P));
    reg [63:0] expected=0, previous;
    integer n;
    initial begin
        for(n=0;n<205;n=n+1) begin
            @(negedge CLK);
            case(n)
                0:begin A=0; B=32'hffffffff; end
                1:begin A=32'hffffffff; B=32'hffffffff; end
                2:begin A=32'h80000000; B=32'h80000000; end
                3:begin A=1; B=32'hffffffff; end
                default:begin A=$random;B=$random;end
            endcase
            previous=expected;
            expected={32'd0,A}*{32'd0,B};
            @(posedge CLK); #1;
            if(n>0 && P!==previous) $fatal(1,"Two-stage multiply mismatch at vector %0d",n);
        end
        $display("PASS: 204 unsigned multiply results, including maximum/high-bit cases and changing inputs");
        $finish;
    end
endmodule
