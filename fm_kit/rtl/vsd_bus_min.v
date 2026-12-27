// Two AXI4-Lite masters: index 0=data, index 1=instruction.
// One buffered address per master; independent AW/W capture, stable R/B
// responses under backpressure, one shared memory access at a time.
// Demo firmware uses aligned 32-bit loads/stores. Burst/atomic accesses,
// peripheral byte accesses and the original SoC register set are excluded.
module vsd_bus_min #(
    parameter integer CLK_HZ=12000000,
    parameter integer BAUD=115200,
    parameter ROM_FILE="boot.mem",
    parameter RAM_FILE="code.mem"
)(
    input wire clk, reset_n,
    input wire [1:0] awvalid, wvalid, bready, arvalid, rready,
    input wire [63:0] awaddr, wdata, araddr,
    input wire [7:0] wstrb,
    input wire [3:0] arsize,
    output wire [1:0] awready, wready, arready,
    output reg [1:0] bvalid, rvalid,
    output reg [3:0] bresp, rresp,
    output reg [63:0] rdata,
    output wire uart_tx,
    output wire [2:0] led_pwm,
    output wire [5:0] kit_out,
    input wire [5:0] kit_in,
    output wire [8:0] seg_out,
    output wire [8:0] gpio_oe, gpio_o,
    input wire [8:0] gpio_i
);
    // FM-kit profile: the ROM holds only a fixed 16-word boot stub that jumps
    // to RAM, so application size never changes LUT usage. Applications live
    // in 8 KiB of block RAM (16 EBRs) initialised from code.mem, which also
    // lets `icebram` swap programs without re-running synthesis.
    (* ram_style = "logic" *) reg [31:0] rom [0:15];
    reg [31:0] ram [0:2047];
    initial begin
        $readmemh(ROM_FILE,rom);
        $readmemh(RAM_FILE,ram);
    end
    reg [31:0] rom_q, ram_q;
    reg [1:0] have_aw, have_w, have_ar;
    reg [31:0] write_addr [0:1], write_data [0:1], read_addr [0:1];
    reg [3:0] write_strobe [0:1];
    reg [1:0] read_size [0:1];
    reg rd_pending, rd_owner;
    reg [1:0] rd_source;
    reg [31:0] rd_io;
    reg [1:0] rd_error;
    // Only the demonstrated GPIO bits consume storage.
    reg [2:0] gpio_dir, gpio_data;
    wire [31:0] gpio_dir_word = {17'd0,gpio_dir[2],5'd0,gpio_dir[1:0],7'd0};
    // FM-kit peripherals (see firmware/kit.h for the C view).
    reg [5:0] kit_out_r;
    reg [8:0] seg_r, gpio_oe_r, gpio_o_r;
    reg [31:0] cycle_count;
    assign kit_out = kit_out_r;
    assign seg_out = seg_r;
    assign gpio_oe = gpio_oe_r;
    assign gpio_o = gpio_o_r;
    wire uart_busy;
    reg uart_start;
    reg [7:0] uart_data;
    uart_tx_min #(.CLK_HZ(CLK_HZ),.BAUD(BAUD)) uart(
        .clk(clk),.reset_n(reset_n),.start(uart_start),.data(uart_data),
        .tx(uart_tx),.busy(uart_busy));
    assign led_pwm = gpio_dir & gpio_data;
    assign awready = {2{reset_n}} & ~have_aw & ~bvalid;
    assign wready = {2{reset_n}} & ~have_w & ~bvalid;
    assign arready[0] = reset_n && !have_ar[0] && !rvalid[0] && !(rd_pending && !rd_owner);
    assign arready[1] = reset_n && !have_ar[1] && !rvalid[1] && !(rd_pending && rd_owner);
    wire do_write0 = have_aw[0] && have_w[0] && !bvalid[0];
    wire do_write1 = have_aw[1] && have_w[1] && !bvalid[1] && !do_write0;
    wire do_write = do_write0 || do_write1;
    wire wr_owner = do_write1;
    wire [31:0] wa = wr_owner ? write_addr[1] : write_addr[0];
    wire [31:0] wd = wr_owner ? write_data[1] : write_data[0];
    wire [3:0] ws = wr_owner ? write_strobe[1] : write_strobe[0];
    wire do_read0 = have_ar[0] && !rvalid[0] && !rd_pending && !do_write;
    wire do_read1 = have_ar[1] && !rvalid[1] && !rd_pending && !do_write && !do_read0;
    wire do_read = do_read0 || do_read1;
    wire rr_owner = do_read1;
    wire [31:0] ra = rr_owner ? read_addr[1] : read_addr[0];
    wire [1:0] rs = rr_owner ? read_size[1] : read_size[0];
    wire wr_ram = (wa[31:13] == 19'h40000);
    wire rd_rom = (ra[31:12] == 20'h00001);
    wire rd_ram = (ra[31:13] == 19'h40000);
    // Dedicated synchronous memory ports, without resetting the arrays.
    always @(posedge clk) begin
        if (do_read && rd_rom) rom_q <= rom[ra[5:2]];
        if (do_read && rd_ram) ram_q <= ram[ra[12:2]];
        // Byte/halfword stores arrive with the byte address and shifted strobes,
        // so RAM accepts any address and the strobes select the lanes.
        if (reset_n && do_write && wr_ram) begin
            if (ws[0]) ram[wa[12:2]][7:0] <= wd[7:0];
            if (ws[1]) ram[wa[12:2]][15:8] <= wd[15:8];
            if (ws[2]) ram[wa[12:2]][23:16] <= wd[23:16];
            if (ws[3]) ram[wa[12:2]][31:24] <= wd[31:24];
        end
    end
    integer m;
    always @(posedge clk) begin
        if (!reset_n) begin
            have_aw<=0; have_w<=0; have_ar<=0;
            bvalid<=0; rvalid<=0; bresp<=0; rresp<=0; rdata<=0;
            rd_pending<=0; rd_owner<=0; rd_source<=0; rd_io<=0; rd_error<=0;
            gpio_dir<=0; gpio_data<=0; uart_start<=0; uart_data<=0;
            kit_out_r<=0; seg_r<=0; gpio_oe_r<=0; gpio_o_r<=0; cycle_count<=0;
            for(m=0;m<2;m=m+1) begin
                write_addr[m]<=0; write_data[m]<=0; write_strobe[m]<=0;
                read_addr[m]<=0; read_size[m]<=0;
            end
        end else begin
            uart_start<=0;
            cycle_count<=cycle_count+1'b1;
            for(m=0;m<2;m=m+1) begin
                if (bvalid[m] && bready[m]) bvalid[m]<=0;
                if (rvalid[m] && rready[m]) rvalid[m]<=0;
                if (awvalid[m] && awready[m]) begin
                    have_aw[m]<=1; write_addr[m]<=awaddr[m*32+:32];
                end
                if (wvalid[m] && wready[m]) begin
                    have_w[m]<=1; write_data[m]<=wdata[m*32+:32];
                    write_strobe[m]<=wstrb[m*4+:4];
                end
                if (arvalid[m] && arready[m]) begin
                    have_ar[m]<=1; read_addr[m]<=araddr[m*32+:32];
                    read_size[m]<=arsize[m*2+:2];
                end
            end
            if (do_write) begin
                have_aw[wr_owner]<=0; have_w[wr_owner]<=0;
                bvalid[wr_owner]<=1;
                bresp[wr_owner*2+:2]<=2'b00;
                if (wr_ram) begin end
                else if (wa[1:0] != 0) bresp[wr_owner*2+:2]<=2'b10;
                else if (wa == 32'h00040100) begin
                    if(ws[0]) gpio_dir[0]<=wd[7];
                    if(ws[1]) begin gpio_dir[1]<=wd[8]; gpio_dir[2]<=wd[14]; end
                end else if (wa == 32'h00040108) begin
                    if(ws[0]) gpio_data[0]<=wd[7];
                    if(ws[1]) begin gpio_data[1]<=wd[8]; gpio_data[2]<=wd[14]; end
                end else if (wa == 32'h00011304) begin
                    if (ws[0] && !uart_busy && !uart_start) begin
                        uart_data<=wd[7:0]; uart_start<=1;
                    end else bresp[wr_owner*2+:2]<=2'b10;
                end else if (wa == 32'h00040200) kit_out_r<=wd[5:0];
                else if (wa == 32'h00040208) seg_r<=wd[8:0];
                else if (wa == 32'h0004020c) gpio_oe_r<=wd[8:0];
                else if (wa == 32'h00040210) gpio_o_r<=wd[8:0];
                else bresp[wr_owner*2+:2]<=2'b11;
            end
            if (rd_pending) begin
                rd_pending<=0;
                rvalid[rd_owner]<=1;
                rresp[rd_owner*2+:2]<=rd_error;
                case(rd_source)
                    0:rdata[rd_owner*32+:32]<=rom_q;
                    1:rdata[rd_owner*32+:32]<=ram_q;
                    default:rdata[rd_owner*32+:32]<=rd_io;
                endcase
            end
            if (do_read) begin
                have_ar[rr_owner]<=0; rd_pending<=1; rd_owner<=rr_owner;
                rd_source<=2; rd_io<=0; rd_error<=0;
                if (ra[1:0] != 0 || rs != 2'd2) rd_error<=2'b10;
                else if (rd_rom) rd_source<=0;
                else if (rd_ram) rd_source<=1;
                else if (ra == 32'h00040100) rd_io<=gpio_dir_word;
                // Original GPIO data read is the input value, tied low here.
                else if (ra == 32'h00040108) rd_io<=0;
                else if (ra == 32'h0001130c) rd_io<={30'd0,(uart_busy|uart_start),1'b0};
                else if (ra == 32'h00040200) rd_io<={26'd0,kit_out_r};
                else if (ra == 32'h00040204) rd_io<={26'd0,kit_in};
                else if (ra == 32'h00040208) rd_io<={23'd0,seg_r};
                else if (ra == 32'h0004020c) rd_io<={23'd0,gpio_oe_r};
                else if (ra == 32'h00040210) rd_io<={23'd0,gpio_o_r};
                else if (ra == 32'h00040214) rd_io<={23'd0,gpio_i};
                else if (ra == 32'h00040218) rd_io<=cycle_count;
                else rd_error<=2'b11;
            end
        end
    end
endmodule
