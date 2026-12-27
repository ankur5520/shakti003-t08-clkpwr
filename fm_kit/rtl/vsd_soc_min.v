module vsd_soc_min #(parameter integer CLK_HZ=12000000, BAUD=115200,
 parameter ROM_FILE="boot.mem", RAM_FILE="code.mem")
(input wire clk, reset_n, output wire uart_tx, output wire [2:0] led_pwm,
 output wire [5:0] kit_out, input wire [5:0] kit_in, output wire [8:0] seg_out,
 output wire [8:0] gpio_oe, gpio_o, input wire [8:0] gpio_i);
    wire [1:0] awvalid;
    wire [1:0] wvalid;
    wire [1:0] bready;
    wire [1:0] arvalid;
    wire [1:0] rready;
    wire [63:0] awaddr;
    wire [63:0] wdata;
    wire [63:0] araddr;
    wire [7:0] wstrb;
    wire [3:0] arsize;
    wire [1:0] awready;
    wire [1:0] wready;
    wire [1:0] arready;
    wire [1:0] bvalid;
    wire [1:0] rvalid;
    wire [3:0] bresp;
    wire [3:0] rresp;
    wire [63:0] rdata;
    mkeclass cpu(
        .CLK(clk),
        .RST_N(reset_n),
        .master_d_awvalid(awvalid[0]),
        .master_d_wvalid(wvalid[0]),
        .master_d_bready(bready[0]),
        .master_d_arvalid(arvalid[0]),
        .master_d_rready(rready[0]),
        .master_d_awaddr(awaddr[0+:32]),
        .master_d_wdata(wdata[0+:32]),
        .master_d_araddr(araddr[0+:32]),
        .master_d_wstrb(wstrb[0+:4]),
        .master_d_arsize(arsize[0+:2]),
        .master_d_awprot(),
        .master_d_arprot(),
        .master_d_awsize(),
        .master_d_m_awready_awready(awready[0]),
        .master_d_m_wready_wready(wready[0]),
        .master_d_m_arready_arready(arready[0]),
        .master_d_m_bvalid_bvalid(bvalid[0]),
        .master_d_m_rvalid_rvalid(rvalid[0]),
        .master_d_m_bvalid_bresp(bresp[0+:2]),
        .master_d_m_rvalid_rresp(rresp[0+:2]),
        .master_d_m_rvalid_rdata(rdata[0+:32]),
        .master_i_awvalid(awvalid[1]),
        .master_i_wvalid(wvalid[1]),
        .master_i_bready(bready[1]),
        .master_i_arvalid(arvalid[1]),
        .master_i_rready(rready[1]),
        .master_i_awaddr(awaddr[32+:32]),
        .master_i_wdata(wdata[32+:32]),
        .master_i_araddr(araddr[32+:32]),
        .master_i_wstrb(wstrb[4+:4]),
        .master_i_arsize(arsize[2+:2]),
        .master_i_awprot(),
        .master_i_arprot(),
        .master_i_awsize(),
        .master_i_m_awready_awready(awready[1]),
        .master_i_m_wready_wready(wready[1]),
        .master_i_m_arready_arready(arready[1]),
        .master_i_m_bvalid_bvalid(bvalid[1]),
        .master_i_m_rvalid_rvalid(rvalid[1]),
        .master_i_m_bvalid_bresp(bresp[2+:2]),
        .master_i_m_rvalid_rresp(rresp[2+:2]),
        .master_i_m_rvalid_rdata(rdata[32+:32]),
        .sb_clint_msip_put(1'd0),
        .EN_sb_clint_msip_put(1'b1),
        .RDY_sb_clint_msip_put(),
        .sb_clint_mtip_put(1'd0),
        .EN_sb_clint_mtip_put(1'b1),
        .RDY_sb_clint_mtip_put(),
        .sb_clint_mtime_put(64'd0),
        .EN_sb_clint_mtime_put(1'b1),
        .RDY_sb_clint_mtime_put(),
        .sb_ext_interrupt_put(1'b0),
        .EN_sb_ext_interrupt_put(1'b1),
        .RDY_sb_ext_interrupt_put(),
        .debug_server_abstractOperation_cmd(47'd0),
        .EN_debug_server_abstractOperation(1'b0),
        .RDY_debug_server_abstractOperation(),
        .EN_debug_server_abstractReadResponse(1'b0),
        .debug_server_abstractReadResponse(),
        .RDY_debug_server_abstractReadResponse(),
        .debug_server_haltRequest_halt_request(1'b0),
        .debug_server_resumeRequest_resume_request(1'b0),
        .debug_server_hartReset_hart_reset_v(1'b0),
        .debug_server_dm_active_dm_active(1'b0),
        .debug_server_has_reset(),
        .debug_server_is_halted(),
        .debug_server_is_unavailable()
    );
    vsd_bus_min #(.CLK_HZ(CLK_HZ),.BAUD(BAUD),.ROM_FILE(ROM_FILE),.RAM_FILE(RAM_FILE)) bus(
        .clk(clk),
        .reset_n(reset_n),
        .awvalid(awvalid),
        .wvalid(wvalid),
        .bready(bready),
        .arvalid(arvalid),
        .rready(rready),
        .awaddr(awaddr),
        .wdata(wdata),
        .araddr(araddr),
        .wstrb(wstrb),
        .arsize(arsize),
        .awready(awready),
        .wready(wready),
        .arready(arready),
        .bvalid(bvalid),
        .rvalid(rvalid),
        .bresp(bresp),
        .rresp(rresp),
        .rdata(rdata),
        .uart_tx(uart_tx),
        .led_pwm(led_pwm),
        .kit_out(kit_out),.kit_in(kit_in),.seg_out(seg_out),
        .gpio_oe(gpio_oe),.gpio_o(gpio_o),.gpio_i(gpio_i)
    );
endmodule
