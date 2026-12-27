// One-byte-at-a-time 8N1 TX; firmware must poll busy before writes.
module uart_tx_min #(
    parameter integer CLK_HZ = 12000000,
    parameter integer BAUD = 115200
)(input wire clk, reset_n, start, input wire [7:0] data,
  output wire tx, output wire busy);
    localparam integer DIVISOR = (CLK_HZ + BAUD/2) / BAUD;
    reg [15:0] ticks;
    reg [3:0] bits_left;
    reg [9:0] shift;
    assign busy = (bits_left != 0);
    assign tx = busy ? shift[0] : 1'b1;
    always @(posedge clk) begin
        if (!reset_n) begin
            ticks <= 0; bits_left <= 0; shift <= 10'h3ff;
        end else if (start && !busy) begin
            shift <= {1'b1, data, 1'b0};
            bits_left <= 10;
            ticks <= DIVISOR-1;
        end else if (busy) begin
            if (ticks == 0) begin
                shift <= {1'b1, shift[9:1]};
                bits_left <= bits_left - 1'b1;
                ticks <= DIVISOR-1;
            end else ticks <= ticks - 1'b1;
        end
    end
endmodule
