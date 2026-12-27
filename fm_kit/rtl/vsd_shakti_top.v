// SHAKTI E-class SoC top level for the VSDSquadron FM kit (iCE40UP5K-SG48).
// Clock: internal 12 MHz HFOSC. Reset: power-on only (no reset pin, because
// pin 23 is 7-segment "g" on the kit).
module vsd_shakti_top #(
    parameter integer CLK_HZ=12000000,
    parameter integer BAUD=115200,
    parameter ROM_FILE="boot.mem", RAM_FILE="code.mem"
)(
    output wire uart_tx,                       // PMOD pin 1 (FPGA pin 38)
    output wire led_green, led_blue, led_red,  // RGB LED (39/40/41)
    output wire led0, led1, led2, led3,        // user LEDs, active-low
    output wire buzzer, servo,
    input  wire sw0, sw1, sw2, sw3,            // push buttons, active-high
    input  wire sw_tog0, sw_tog1,              // toggle switches, active-high
    output wire seg_a, seg_b, seg_c, seg_d, seg_e, seg_f, seg_g, // active-low
    output wire dig0, dig1,                    // digit enables, active-low
    inout  wire pmod2, pmod3, pmod4, pmod5, pmod6, pmod7, pmod8,
    inout  wire oled_scl, oled_sda
);
    wire core_clk;
    SB_HFOSC #(.CLKHF_DIV("0b10")) hfosc(
        .CLKHFPU(1'b1),.CLKHFEN(1'b1),.CLKHF(core_clk));

    wire soc_reset_n;
    reset_sync rst(.clk(core_clk),.reset_n(1'b1),.soc_reset_n(soc_reset_n));

    wire [2:0] led_pwm;
    wire [5:0] kit_out;   // [3:0] LEDs (1=on), [4] buzzer, [5] servo
    wire [8:0] seg_out;   // [6:0] a..g (1=lit), [7] dig0 on, [8] dig1 on
    wire [8:0] gpio_oe, gpio_o, gpio_i;

    // Two-flop synchronisers for the switch inputs.
    reg [5:0] sw_meta, sw_sync;
    always @(posedge core_clk) begin
        sw_meta <= {sw_tog1, sw_tog0, sw3, sw2, sw1, sw0};
        sw_sync <= sw_meta;
    end

    vsd_soc_min #(.CLK_HZ(CLK_HZ),.BAUD(BAUD),.ROM_FILE(ROM_FILE),.RAM_FILE(RAM_FILE)) soc(
        .clk(core_clk),.reset_n(soc_reset_n),.uart_tx(uart_tx),.led_pwm(led_pwm),
        .kit_out(kit_out),.kit_in(sw_sync),.seg_out(seg_out),
        .gpio_oe(gpio_oe),.gpio_o(gpio_o),.gpio_i(gpio_i));

    SB_RGBA_DRV #(.RGB0_CURRENT("0b000001"),.RGB1_CURRENT("0b000001"),
                  .RGB2_CURRENT("0b000001")) rgb(
        .RGBLEDEN(1'b1),.CURREN(1'b1),.RGB0PWM(led_pwm[0]),
        .RGB1PWM(led_pwm[1]),.RGB2PWM(led_pwm[2]),
        .RGB0(led_green),.RGB1(led_blue),.RGB2(led_red));

    // Software writes 1 = on; the kit hardware is active-low.
    assign {led3, led2, led1, led0} = ~kit_out[3:0];
    assign buzzer = kit_out[4];
    assign servo  = kit_out[5];
    // seg_out[6:0] = real segments A..G. The FM board wires its pins as
    // seg_a=C, seg_b=G, seg_c=D, seg_d=E, seg_e=A, seg_f=B, seg_g=F
    // (same mapping as unified_test_kit.v), so route each segment to its pin.
    assign seg_e = ~seg_out[0];   // A
    assign seg_f = ~seg_out[1];   // B
    assign seg_a = ~seg_out[2];   // C
    assign seg_c = ~seg_out[3];   // D
    assign seg_d = ~seg_out[4];   // E
    assign seg_g = ~seg_out[5];   // F
    assign seg_b = ~seg_out[6];   // G
    assign dig0 = ~seg_out[7];
    assign dig1 = ~seg_out[8];

    // General-purpose pins: output when gpio_oe=1, otherwise input with the
    // internal pull-up. Use oe=1/o=0 to pull low and oe=0 to release (I2C).
    wire [8:0] gpio_pad;
    gpio_pad p0(.oe(gpio_oe[0]),.o(gpio_o[0]),.i(gpio_i[0]),.pad(pmod2));
    gpio_pad p1(.oe(gpio_oe[1]),.o(gpio_o[1]),.i(gpio_i[1]),.pad(pmod3));
    gpio_pad p2(.oe(gpio_oe[2]),.o(gpio_o[2]),.i(gpio_i[2]),.pad(pmod4));
    gpio_pad p3(.oe(gpio_oe[3]),.o(gpio_o[3]),.i(gpio_i[3]),.pad(pmod5));
    gpio_pad p4(.oe(gpio_oe[4]),.o(gpio_o[4]),.i(gpio_i[4]),.pad(pmod6));
    gpio_pad p5(.oe(gpio_oe[5]),.o(gpio_o[5]),.i(gpio_i[5]),.pad(pmod7));
    gpio_pad p6(.oe(gpio_oe[6]),.o(gpio_o[6]),.i(gpio_i[6]),.pad(pmod8));
    gpio_pad p7(.oe(gpio_oe[7]),.o(gpio_o[7]),.i(gpio_i[7]),.pad(oled_scl));
    gpio_pad p8(.oe(gpio_oe[8]),.o(gpio_o[8]),.i(gpio_i[8]),.pad(oled_sda));
endmodule

// Tristate pad with internal pull-up.
module gpio_pad(input wire oe, o, output wire i, inout wire pad);
    SB_IO #(.PIN_TYPE(6'b1010_01), .PULLUP(1'b1)) io(
        .PACKAGE_PIN(pad), .OUTPUT_ENABLE(oe), .D_OUT_0(o), .D_IN_0(i));
endmodule
