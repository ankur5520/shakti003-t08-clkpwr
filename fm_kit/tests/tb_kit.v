`timescale 1ns/1ps
// Pin-level simulation of the FM-kit SoC running build/app.mem.
module tb_kit;
    reg clk = 0;
    always #41.667 clk = ~clk;                         // 12 MHz
    wire uart_tx, led_green, led_blue, led_red, led0, led1, led2, led3, buzzer, servo;
    wire seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g, dig0, dig1;
    wire pmod2, pmod3, pmod4, pmod5, pmod6, pmod7, pmod8, oled_scl, oled_sda;
    // External levels on the pins the program leaves as inputs.
    assign pmod4 = 1'b1; assign pmod5 = 1'b0; assign pmod6 = 1'b1;
    assign pmod7 = 1'b0; assign pmod8 = 1'b1; assign oled_scl = 1'b1; assign oled_sda = 1'b0;

    // UART accelerated to 1 Mbaud (12 clocks per bit) to keep simulation short.
    vsd_shakti_top #(.BAUD(1000000), .RAM_FILE("build/app.mem")) dut(
        .uart_tx(uart_tx), .led_green(led_green), .led_blue(led_blue), .led_red(led_red),
        .led0(led0), .led1(led1), .led2(led2), .led3(led3), .buzzer(buzzer), .servo(servo),
        .sw0(1'b1), .sw1(1'b0), .sw2(1'b1), .sw3(1'b0), .sw_tog0(1'b0), .sw_tog1(1'b1),
        .seg_a(seg_a), .seg_b(seg_b), .seg_c(seg_c), .seg_d(seg_d), .seg_e(seg_e),
        .seg_f(seg_f), .seg_g(seg_g), .dig0(dig0), .dig1(dig1),
        .pmod2(pmod2), .pmod3(pmod3), .pmod4(pmod4), .pmod5(pmod5), .pmod6(pmod6),
        .pmod7(pmod7), .pmod8(pmod8), .oled_scl(oled_scl), .oled_sda(oled_sda));
    initial force dut.core_clk = clk;                  // SB_HFOSC has no sim model

    integer max_cycles, cycles = 0, k;
    reg [7:0] ch;
    reg [8*16-1:0] tail = 0;                           // last 16 characters received
    initial begin
        if (!$value$plusargs("cycles=%d", max_cycles)) max_cycles = 400000;
    end
    always @(posedge clk) begin
        cycles = cycles + 1;
        if (cycles > max_cycles) begin
            $display("\n[tb] stopped after %0d cycles", max_cycles);
            $finish;
        end
    end
    initial forever begin
        @(negedge uart_tx);
        repeat (18) @(posedge clk);
        for (k = 0; k < 8; k = k + 1) begin ch[k] = uart_tx; repeat (12) @(posedge clk); end
        if (ch != 8'h0d) $write("%c", ch);
        if (ch != 8'h0d) tail = {tail[8*15-1:0], ch};
        if (tail[8*12-1:0] == "RESULT PASS\n" || tail[8*12-1:0] == "RESULT FAIL\n") begin
            repeat (50) @(posedge clk);
            check_pins(tail[8*12-1:0] == "RESULT PASS\n");
            $finish;
        end
    end
    task check_pins(input sw_ok);
        reg ok;
        begin
            ok = sw_ok;
            // LED0+LED2 on (active-low pins), buzzer high, servo low
            if ({led3, led2, led1, led0} !== 4'b1010) begin ok = 0; $display("[tb] LED pins %b", {led3, led2, led1, led0}); end
            if (buzzer !== 1'b1 || servo !== 1'b0) begin ok = 0; $display("[tb] buzzer/servo %b%b", buzzer, servo); end
            // digit "3" = segments A,B,C,D,G lit on dig1. Board pins (active-low):
            // A->seg_e, B->seg_f, C->seg_a, D->seg_c, G->seg_b lit; E->seg_d, F->seg_g dark
            if ({seg_g, seg_f, seg_e, seg_d, seg_c, seg_b, seg_a} !== 7'b1001000) begin ok = 0; $display("[tb] segment pins %b", {seg_g, seg_f, seg_e, seg_d, seg_c, seg_b, seg_a}); end
            if ({dig1, dig0} !== 2'b01) begin ok = 0; $display("[tb] digit pins %b", {dig1, dig0}); end
            if (pmod2 !== 1'b1 || pmod3 !== 1'b0) begin ok = 0; $display("[tb] PMOD outputs %b%b", pmod3, pmod2); end
            if (dut.led_pwm !== 3'b110) begin ok = 0; $display("[tb] RGB pwm %b (want red+blue)", dut.led_pwm); end
            $display("[tb] %s after %0d cycles", ok ? "PASS: firmware self-checks and all pin levels correct" : "FAIL", cycles);
        end
    endtask
endmodule
