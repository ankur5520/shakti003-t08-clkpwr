`timescale 1ns/1ps
module tb_soc;
    reg clk=0, reset_n=0;
    always #5 clk=~clk;
    wire uart_tx;
    wire [2:0] led_pwm;
    // Accelerate only UART timing; the compiled firmware polls its status.
    vsd_soc_min #(.CLK_HZ(12000000),.BAUD(1000000)) dut(
        .clk(clk),.reset_n(reset_n),.uart_tx(uart_tx),.led_pwm(led_pwm));
    integer cycles=0, states=0, received_count=0;
    reg [2:0] expected [0:5];
    reg [7:0] received;
    reg [135:0] banner=136'h5348414b5449204c45442064656d6f0d0a;
    integer k;
    initial begin
        expected[0]=1;expected[1]=2;expected[2]=4;
        expected[3]=7;expected[4]=0;expected[5]=1;
        // Shorten the built-in delay loop in simulation only (71-word image).
        // Never modify the delivered boot.mem for this acceleration.
        #1;
        if(dut.bus.rom[66]!==32'h00018e37 || dut.bus.rom[67]!==32'h6a0e0e13)
            $fatal(1,"This smoke test expects the bundled assembly image; run make images first");
        dut.bus.rom[66]=32'h00300e13; // addi t3,zero,3
        dut.bus.rom[67]=32'h000e0e13; // addi t3,t3,0
        repeat(8) @(negedge clk);
        reset_n=1;
    end
    always @(negedge clk) if(reset_n) begin
        cycles=cycles+1;
        if(cycles>100000) $fatal(1,"CPU LED demo timed out: states=%0d UART=%0d",states,received_count);
        if(states<6 && led_pwm===expected[states]) begin
            states=states+1;
            if(states==6) begin
                if(received_count!=17) $fatal(1,"Incomplete UART banner: %0d",received_count);
                $display("PASS: Verilog-reduced SHAKTI CPU booted; UART banner and G/B/R/white/off/repeat verified (%0d cycles)",cycles);
                $finish;
            end
        end
    end
    // UART 8N1 decoder: 12 clocks/bit for the accelerated parameter above.
    initial forever begin
        @(negedge uart_tx);
        if(reset_n) begin
            repeat(18) @(negedge clk);
            for(k=0;k<8;k=k+1) begin
                received[k]=uart_tx;
                repeat(12) @(negedge clk);
            end
            if(uart_tx!==1'b1) $fatal(1,"UART stop bit missing");
            if(received_count>=17 || received!==banner[8*(16-received_count)+:8])
                $fatal(1,"UART byte %0d mismatch: %02x",received_count,received);
            received_count=received_count+1;
        end
    end
endmodule
