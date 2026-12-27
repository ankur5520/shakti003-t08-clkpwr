module vsd_shakti_top #(
    parameter integer CLK_HZ=12000000,
    parameter integer BAUD=115200,
    parameter ROM_FILE="boot.mem", RAM_FILE="code.mem"
)(input wire reset_n, uart_rx,
  output wire uart_tx, led_green, led_blue, led_red);
    // Board clock: same internal nominal 12 MHz source as the working lab.
    wire core_clk;
    SB_HFOSC #(.CLKHF_DIV("0b10")) hfosc(
        .CLKHFPU(1'b1),.CLKHFEN(1'b1),.CLKHF(core_clk));
    wire soc_reset_n;
    wire [2:0] led_pwm;
    reset_sync rst(.clk(core_clk),.reset_n(reset_n),.soc_reset_n(soc_reset_n));
    vsd_soc_min #(.CLK_HZ(CLK_HZ),.BAUD(BAUD),.ROM_FILE(ROM_FILE),.RAM_FILE(RAM_FILE)) soc(
        .clk(core_clk),.reset_n(soc_reset_n),.uart_tx(uart_tx),.led_pwm(led_pwm));
    // uart_rx is reserved; the temporary UART supports transmission only.
    SB_RGBA_DRV #(.RGB0_CURRENT("0b000001"),.RGB1_CURRENT("0b000001"),
                  .RGB2_CURRENT("0b000001")) rgb(
        .RGBLEDEN(1'b1),.CURREN(1'b1),.RGB0PWM(led_pwm[0]),
        .RGB1PWM(led_pwm[1]),.RGB2PWM(led_pwm[2]),
        .RGB0(led_green),.RGB1(led_blue),.RGB2(led_red));
endmodule
