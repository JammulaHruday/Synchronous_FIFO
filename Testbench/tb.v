`include "../Design_Code/sync_fifo.v"
module tb;

parameter DEPTH = 16;
parameter WIDTH = 8;
parameter PTR_SIZE = $clog2(DEPTH);

reg clk,rst;
reg [WIDTH-1:0] data_i;
wire [WIDTH-1:0] data_o;
reg wr_valid,rd_valid;
wire fifo_full,fifo_empty;
wire wr_error,rd_error;

integer i,j;

reg [8*25:1] testname;

sync_fifo #(.DEPTH(DEPTH),.WIDTH(WIDTH),.PTR_SIZE(PTR_SIZE)) dut (clk,rst,data_i,data_o,wr_valid,rd_valid,fifo_full,fifo_empty,wr_error,rd_error);

initial begin
	clk = 0;
	forever #5 clk = ~clk;
end

initial begin
	$value$plusargs("testname=%s",testname);
	rst = 0;
	wr_valid = 0;
	rd_valid = 0;
	data_i = 0;
	//resetting fifo
	reset_fifo();
	case(testname) 
		"test_full" : begin
					write_fifo(DEPTH);
					end
		"test_empty" : begin
					write_fifo(DEPTH);
					read_fifo(DEPTH);
					end
		"test_overflow" : begin
					write_fifo(DEPTH+1);
					end
		"test_underflow" : begin
					write_fifo(DEPTH);
					read_fifo(DEPTH+1);
					end
		"test_concurrent_wr_rd" : begin
					fork
						write_fifo(DEPTH);
						read_fifo(DEPTH);
					join
					end
	endcase
	$finish;
end
//task for reseting fifo
task reset_fifo();
begin
	rst = 1;
	repeat(2) @(negedge clk);
	rst = 0;
end
endtask
//task to write to fifo
task write_fifo(input integer num_writes);
begin
	for(i=0;i<num_writes;i=i+1)begin
		@(negedge clk);
		wr_valid = 1;
		data_i = $random;
		$display("write mem[%0d]=%0d",i,data_i);
	end
	@(negedge clk);
	wr_valid = 0;
	data_i = 0;
	@(posedge clk);
end
endtask
//task to read from fifo
task read_fifo(input integer num_reads);
begin
	for(j=0;j<num_reads;j=j+1)begin
		@(negedge clk);
		rd_valid = 1;
		@(posedge clk);
		#1 $display("read mem[%0d]=%0d",j,data_o);
	end
	@(negedge clk);
	rd_valid = 0;
	@(posedge clk);
end
endtask

endmodule

