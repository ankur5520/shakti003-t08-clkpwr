// Power-on reset plus asynchronous assertion / synchronous release.
module reset_sync(input wire clk, input wire reset_n, output wire soc_reset_n);
    reg [1:0] release_sync = 2'b00;
    reg [9:0] startup_count = 10'd0;
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) release_sync <= 2'b00;
        else release_sync <= {release_sync[0], 1'b1};
    end
    always @(posedge clk) begin
        if (!release_sync[1]) startup_count <= 10'd0;
        else if (!(&startup_count)) startup_count <= startup_count + 1'b1;
    end
    assign soc_reset_n = release_sync[1] & (&startup_count);
endmodule
