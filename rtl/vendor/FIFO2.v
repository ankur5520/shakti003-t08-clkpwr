
`ifdef BSV_ASSIGNMENT_DELAY
`else
  `define BSV_ASSIGNMENT_DELAY
`endif

`ifdef BSV_POSITIVE_RESET
  `define BSV_RESET_VALUE 1'b1
  `define BSV_RESET_EDGE posedge
`else
  `define BSV_RESET_VALUE 1'b0
  `define BSV_RESET_EDGE negedge
`endif

`ifdef BSV_ASYNC_RESET
 `define BSV_ARESET_EDGE_META or `BSV_RESET_EDGE RST
`else
 `define BSV_ARESET_EDGE_META
`endif

`ifdef BSV_RESET_FIFO_HEAD
 `define BSV_ARESET_EDGE_HEAD `BSV_ARESET_EDGE_META
`else
 `define BSV_ARESET_EDGE_HEAD
`endif

// Temporary depth-one replacement; conservative ready, no bypass.
// Same ports and reset conventions as FIFO2. One bubble when draining a full
// queue reduces throughput but preserves legal guarded enqueue/dequeue order.
module FIFO2(CLK,RST,D_IN,ENQ,FULL_N,D_OUT,DEQ,EMPTY_N,CLR);
 parameter width=1,guarded=1'b1;
 input CLK,RST,ENQ,DEQ,CLR;
 input [width-1:0] D_IN;
 output FULL_N,EMPTY_N;
 output reg [width-1:0] D_OUT;
 reg full;
 assign FULL_N=!full;
 assign EMPTY_N=full;
 always @(posedge CLK `BSV_ARESET_EDGE_META) begin
  if(RST==`BSV_RESET_VALUE) full<=1'b0;
  else if(CLR) full<=1'b0;
  else if(ENQ) full<=1'b1;
  else if(DEQ) full<=1'b0;
 end
 always @(posedge CLK) if(ENQ) D_OUT<=D_IN;
endmodule
