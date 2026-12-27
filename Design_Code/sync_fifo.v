module sync_fifo(clk,rst,data_i,data_o,wr_valid,rd_valid,fifo_full,fifo_empty,wr_error,rd_error);

parameter DEPTH = 16;
parameter WIDTH = 8;
parameter PTR_SIZE = $clog2(DEPTH);

input clk,rst;
input [WIDTH-1:0] data_i;
output reg [WIDTH-1:0] data_o;
input wr_valid,rd_valid;
output fifo_full,fifo_empty;
output wr_error,rd_error;

//internal variables
reg [WIDTH-1:0] mem [DEPTH-1:0];
reg [PTR_SIZE:0] wr_ptr,rd_ptr;
integer i;
//fifo full and empty logic
assign fifo_full = (wr_ptr[PTR_SIZE-1:0] == rd_ptr[PTR_SIZE-1:0]) && (wr_ptr[PTR_SIZE] != rd_ptr[PTR_SIZE]);
assign fifo_empty = wr_ptr == rd_ptr ;
// write and read error logic
assign wr_error = wr_valid && fifo_full;
assign rd_error = rd_valid && fifo_empty;

//fifo logic
always @(posedge clk) begin
	if (rst) begin
		wr_ptr <= 0;
		rd_ptr <= 0;
		data_o <= 0;
		for (i=0;i<DEPTH;i=i+1) begin
			mem[i] <= 0;
		end
	end
	else begin
		//write to fifo
		if(wr_valid && !fifo_full) begin
			mem[wr_ptr[PTR_SIZE-1:0]] <= data_i;
			if (wr_ptr[PTR_SIZE-1:0] == DEPTH -1)begin
				wr_ptr[PTR_SIZE-1:0] <= 0;
				wr_ptr[PTR_SIZE] <= ~wr_ptr[PTR_SIZE];
			end
			else begin
				wr_ptr <= wr_ptr + 1'b1;
			end
		end
		//read from fifo
		if(rd_valid && !fifo_empty)begin
			data_o <= mem[rd_ptr[PTR_SIZE-1:0]];
			if(rd_ptr[PTR_SIZE-1:0] == DEPTH-1)begin
				rd_ptr[PTR_SIZE-1:0] <= 0;
				rd_ptr[PTR_SIZE] <= ~rd_ptr[PTR_SIZE];
			end
			else begin
				rd_ptr <= rd_ptr + 1'b1;
			end
		end
	end
end

endmodule

