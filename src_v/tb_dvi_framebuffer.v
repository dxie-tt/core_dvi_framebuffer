//-----------------------------------------------------------------
//                    DVI Framebuffer Testbench
//                              V0.1
//                     github.com/ultraembedded
//                          Copyright 2020
//
//                       License: MIT
//-----------------------------------------------------------------

`timescale 1ns/1ps

module tb_dvi_framebuffer;

//-----------------------------------------------------------------
// Parameters
//-----------------------------------------------------------------
parameter VIDEO_WIDTH      = 640;  // Use supported resolution
parameter VIDEO_HEIGHT     = 480; // Use supported resolution
parameter VIDEO_REFRESH    = 60;
parameter VIDEO_ENABLE     = 1;
parameter VIDEO_X2_MODE    = 0;
parameter VIDEO_FB_RAM     = 32'h1000000;

parameter CLK_PERIOD       = 40;  // Keep same clock for simplicity
parameter CLK_X5_PERIOD    = 8;   // 125MHz

//-----------------------------------------------------------------
// Clock and Reset
//-----------------------------------------------------------------
reg clk;
reg clk_x5;
reg rst;

initial
begin
    clk = 0;
    forever #(CLK_PERIOD/2) clk = ~clk;
end

initial
begin
    clk_x5 = 0;
    forever #(CLK_X5_PERIOD/2) clk_x5 = ~clk_x5;
end

initial
begin
    rst = 1;
    #(CLK_PERIOD * 10);
    rst = 0;
end

//-----------------------------------------------------------------
// AXI-Lite Configuration Interface
//-----------------------------------------------------------------
reg         cfg_awvalid;
reg [31:0]  cfg_awaddr;
reg         cfg_wvalid;
reg [31:0]  cfg_wdata;
reg [3:0]   cfg_wstrb;
reg         cfg_bready;
reg         cfg_arvalid;
reg [31:0]  cfg_araddr;
reg         cfg_rready;

wire        cfg_awready;
wire        cfg_wready;
wire        cfg_bvalid;
wire [1:0]  cfg_bresp;
wire        cfg_arready;
wire        cfg_rvalid;
wire [31:0] cfg_rdata;
wire [1:0]  cfg_rresp;

//-----------------------------------------------------------------
// AXI Master Interface (to memory)
//-----------------------------------------------------------------
wire        outport_awvalid;
wire [31:0] outport_awaddr;
wire [3:0]  outport_awid;
wire [7:0]  outport_awlen;
wire [1:0]  outport_awburst;
wire        outport_wvalid;
wire [31:0] outport_wdata;
wire [3:0]  outport_wstrb;
wire        outport_wlast;
wire        outport_bready;
wire        outport_arvalid;
wire [31:0] outport_araddr;
wire [3:0]  outport_arid;
wire [7:0]  outport_arlen;
wire [1:0]  outport_arburst;
wire        outport_rready;

reg         outport_awready;
reg         outport_wready;
reg         outport_bvalid;
reg [1:0]   outport_bresp;
reg [3:0]   outport_bid;
reg         outport_arready;
reg         outport_rvalid;
reg [31:0]  outport_rdata;
reg [1:0]   outport_rresp;
reg [3:0]   outport_rid;
reg         outport_rlast;

//-----------------------------------------------------------------
// DVI Outputs
//-----------------------------------------------------------------
wire        intr;
wire        dvi_red;
wire        dvi_green;
wire        dvi_blue;
wire        dvi_clock;

//-----------------------------------------------------------------
// Memory Model
//-----------------------------------------------------------------
reg [31:0] memory [0:1024*1024-1];  // 4MB memory
reg [31:0] read_addr;
reg [7:0]  read_count;
reg [7:0]  read_len;

// Initialize memory with test pattern (RGBA8888 format)
initial
begin
    integer i;
    for (i = 0; i < 1024*1024; i = i + 1)
    begin
        // Create a simple gradient pattern
        // RGBA8888 format (little-endian): [7:0]=R, [15:8]=G, [23:16]=B, [31:24]=A
        memory[i] = {8'hFF, 8'h00, 8'h00, 8'hFF}; // Red pixel (A=255, B=0, G=0, R=255)
        if (i % 100 == 0)
            memory[i] = {8'hFF, 8'hFF, 8'hFF, 8'hFF}; // White pixel
        else if (i % 200 == 0)
            memory[i] = {8'hFF, 8'h00, 8'hFF, 8'h00}; // Green pixel
        else if (i % 300 == 0)
            memory[i] = {8'hFF, 8'hFF, 8'h00, 8'h00}; // Blue pixel
    end
end

// AXI Memory Model - Read Channel
always @(posedge clk or posedge rst)
begin
    if (rst)
    begin
        outport_arready <= 1'b1;
        outport_rvalid  <= 1'b0;
        outport_rdata   <= 32'b0;
        outport_rresp   <= 2'b0;
        outport_rid     <= 4'b0;
        outport_rlast   <= 1'b0;
        read_addr       <= 32'b0;
        read_count      <= 8'b0;
        read_len        <= 8'b0;
    end
    else
    begin
        // Address phase
        if (outport_arvalid && outport_arready)
        begin
            // Map framebuffer addresses to memory array
            // Subtract base address and convert to word address
            read_addr       <= (outport_araddr - VIDEO_FB_RAM) >> 2;
            read_len        <= outport_arlen;
            read_count      <= 8'b0;
            outport_arready <= 1'b0;
            outport_rvalid  <= 1'b1;
            outport_rid     <= outport_arid;
        end
        
        // Data phase
        if (outport_rvalid && outport_rready)
        begin
            outport_rdata <= memory[read_addr];
            read_addr     <= read_addr + 1;
            read_count    <= read_count + 1;
            
            if (read_count == read_len)
            begin
                outport_rlast   <= 1'b1;
                outport_rvalid  <= 1'b0;
                outport_arready <= 1'b1;
            end
            else
            begin
                outport_rlast <= 1'b0;
            end
        end
        
        if (outport_rlast && outport_rready)
        begin
            outport_rlast <= 1'b0;
        end
    end
end

// AXI Memory Model - Write Channel (not used, but need to respond)
always @(posedge clk or posedge rst)
begin
    if (rst)
    begin
        outport_awready <= 1'b0;
        outport_wready  <= 1'b0;
        outport_bvalid  <= 1'b0;
        outport_bresp   <= 2'b0;
        outport_bid     <= 4'b0;
    end
    else
    begin
        outport_awready <= 1'b0;
        outport_wready  <= 1'b0;
        outport_bvalid  <= 1'b0;
    end
end

//-----------------------------------------------------------------
// DUT Instantiation
//-----------------------------------------------------------------
dvi_framebuffer #(
    .VIDEO_WIDTH    (VIDEO_WIDTH),
    .VIDEO_HEIGHT   (VIDEO_HEIGHT),
    .VIDEO_REFRESH  (VIDEO_REFRESH),
    .VIDEO_ENABLE   (VIDEO_ENABLE),
    .VIDEO_X2_MODE  (VIDEO_X2_MODE),
    .VIDEO_FB_RAM   (VIDEO_FB_RAM)
) u_dut (
    .clk_i              (clk),
    .rst_i              (rst),
    .clk_x5_i           (clk_x5),
    
    // AXI-Lite Config Interface
    .cfg_awvalid_i      (cfg_awvalid),
    .cfg_awaddr_i       (cfg_awaddr),
    .cfg_wvalid_i       (cfg_wvalid),
    .cfg_wdata_i        (cfg_wdata),
    .cfg_wstrb_i        (cfg_wstrb),
    .cfg_bready_i       (cfg_bready),
    .cfg_arvalid_i      (cfg_arvalid),
    .cfg_araddr_i       (cfg_araddr),
    .cfg_rready_i       (cfg_rready),
    
    .cfg_awready_o      (cfg_awready),
    .cfg_wready_o       (cfg_wready),
    .cfg_bvalid_o       (cfg_bvalid),
    .cfg_bresp_o        (cfg_bresp),
    .cfg_arready_o      (cfg_arready),
    .cfg_rvalid_o       (cfg_rvalid),
    .cfg_rdata_o        (cfg_rdata),
    .cfg_rresp_o        (cfg_rresp),
    
    // AXI Master Interface
    .outport_awvalid_o  (outport_awvalid),
    .outport_awaddr_o   (outport_awaddr),
    .outport_awid_o     (outport_awid),
    .outport_awlen_o    (outport_awlen),
    .outport_awburst_o  (outport_awburst),
    .outport_wvalid_o   (outport_wvalid),
    .outport_wdata_o    (outport_wdata),
    .outport_wstrb_o    (outport_wstrb),
    .outport_wlast_o    (outport_wlast),
    .outport_bready_o   (outport_bready),
    .outport_arvalid_o  (outport_arvalid),
    .outport_araddr_o   (outport_araddr),
    .outport_arid_o     (outport_arid),
    .outport_arlen_o    (outport_arlen),
    .outport_arburst_o  (outport_arburst),
    .outport_rready_o   (outport_rready),
    
    .outport_awready_i  (outport_awready),
    .outport_wready_i   (outport_wready),
    .outport_bvalid_i   (outport_bvalid),
    .outport_bresp_i    (outport_bresp),
    .outport_bid_i      (outport_bid),
    .outport_arready_i  (outport_arready),
    .outport_rvalid_i   (outport_rvalid),
    .outport_rdata_i    (outport_rdata),
    .outport_rresp_i    (outport_rresp),
    .outport_rid_i      (outport_rid),
    .outport_rlast_i    (outport_rlast),
    
    // Outputs
    .intr_o             (intr),
    .dvi_red_o          (dvi_red),
    .dvi_green_o        (dvi_green),
    .dvi_blue_o         (dvi_blue),
    .dvi_clock_o        (dvi_clock)
);

//-----------------------------------------------------------------
// Test Stimulus
//-----------------------------------------------------------------
initial
begin
    // Waveform dump for viewing
    `ifdef VCD_DUMP
        $dumpfile("dump.vcd");
        $dumpvars(0, tb_dvi_framebuffer);
    `endif
    `ifdef FSDB_DUMP
        $fsdbDumpfile("dump.fsdb");
        $fsdbDumpvars(0, tb_dvi_framebuffer);
    `endif
    
    // Initialize AXI-Lite signals
    cfg_awvalid = 1'b0;
    cfg_awaddr  = 32'b0;
    cfg_wvalid  = 1'b0;
    cfg_wdata   = 32'b0;
    cfg_wstrb   = 4'b0;
    cfg_bready  = 1'b1;
    cfg_arvalid = 1'b0;
    cfg_araddr  = 32'b0;
    cfg_rready  = 1'b1;
    
    // Wait for reset deassertion
    wait(!rst);
    #(CLK_PERIOD * 10);
    
    $display("Starting DVI Framebuffer Test");
    
    // Test 1: Read status register
    axi_lite_read(8'h4);
    
    // Test 2: Configure frame buffer address
    axi_lite_write(8'h8, VIDEO_FB_RAM);
    
    // Test 3: Enable framebuffer
    axi_lite_write(8'h0, 32'h1);
    
    // Let it run for at least one complete frame
    // 640x480@60Hz: 800*525 = 420,000 pixels * 40ns = 16.8ms
    // Run for ~20ms to see at least one frame
    #(CLK_PERIOD * 500000);
    
    $display("Test completed successfully");
    $finish;
end

//-----------------------------------------------------------------
// AXI-Lite Tasks
//-----------------------------------------------------------------
task axi_lite_write;
    input [7:0]  addr;
    input [31:0] data;
begin
    @(posedge clk);
    cfg_awvalid <= 1'b1;
    cfg_awaddr  <= {24'b0, addr};
    cfg_wvalid  <= 1'b1;
    cfg_wdata   <= data;
    cfg_wstrb   <= 4'hF;
    
    wait(cfg_awready && cfg_wready);
    @(posedge clk);
    cfg_awvalid <= 1'b0;
    cfg_wvalid  <= 1'b0;
    
    wait(cfg_bvalid);
    @(posedge clk);
    $display("AXI-Lite Write: Addr=0x%02x, Data=0x%08x", addr, data);
end
endtask

task axi_lite_read;
    input [7:0] addr;
begin
    @(posedge clk);
    cfg_arvalid <= 1'b1;
    cfg_araddr  <= {24'b0, addr};
    
    wait(cfg_arready);
    @(posedge clk);
    cfg_arvalid <= 1'b0;
    
    wait(cfg_rvalid);
    @(posedge clk);
    $display("AXI-Lite Read: Addr=0x%02x, Data=0x%08x", addr, cfg_rdata);
end
endtask

//-----------------------------------------------------------------
// Monitoring
//-----------------------------------------------------------------
integer frame_count = 0;
reg prev_intr = 1'b0;

always @(posedge clk)
begin
    prev_intr <= intr;
    if (intr && !prev_intr)
    begin
        frame_count <= frame_count + 1;
        $display("Frame %0d completed at time %0t", frame_count, $time);
    end
end

// Monitor AXI transactions
always @(posedge clk)
begin
    if (outport_arvalid && outport_arready)
        $display("Time %0t: AXI Read Request: Addr=0x%08x, Len=%0d", $time, outport_araddr, outport_arlen + 1);
    if (outport_rvalid && outport_rready)
        $display("Time %0t: AXI Read Data: Data=0x%08x, Last=%0b", $time, outport_rdata, outport_rlast);
end

// Monitor video timing
always @(posedge clk)
begin
    if (u_dut.h_pos_q == 0 && u_dut.v_pos_q == 0)
        $display("Time %0t: Frame start (h=0, v=0)", $time);
    if (u_dut.active_q && !$past(u_dut.active_q))
        $display("Time %0t: Active region started", $time);
end

endmodule