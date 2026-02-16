module uart_rx #(
	parameter CLK = 50_000_000,						// System clock in Hz
	parameter BAUD_RATE = 9600							// Target baud rate 
)(
	input clk,												// System clock
	
	//Rx Hardware Interface
	input tx_line,											// Serial data input
	input rst_n,											// Asynchronous reset (active low)
	
	//Rx Hardware Output
	output reg [7:0] rx_data,							// 8-bit data output
	output reg data_valid								// Output data ready
);

	localparam CLK_PER_BIT = CLK / BAUD_RATE;		//	Number of clock cycles per bit

	//FSM states
	localparam s_IDLE 	= 3'b000;					// Waiting for tx_start	low 
	localparam s_START 	= 3'b001;					// Clock offset to sample at bit center
	localparam s_DATA 	= 3'b010;					// Captures serial data
	localparam s_STOP 	= 3'b011;					// Set the data_valid flag
	localparam s_CLEAN 	= 3'b100;					// Cleanup state 
	
	//Local parameters 
	reg [2:0] 	current_state, next_state;
	reg [15:0] 	clk_count, next_clk_count;
	reg [2:0] 	bit_index, next_bit_index;
	reg [7:0] 	next_rx_data;
	reg 			next_data_valid;
	
	
	always @(posedge clk or negedge rst_n) begin // FSM block for state update
		if(!rst_n) begin
			current_state <= s_IDLE;
			clk_count     <= 0;
         bit_index     <= 0;
         rx_data       <= 0;
         data_valid    <= 0;
		end else begin
			current_state <= next_state;
			clk_count     <= next_clk_count;
			bit_index     <= next_bit_index;
			rx_data       <= next_rx_data;
			data_valid    <= next_data_valid;
		end
	end
	
	
	always @(*) begin										// FSM block for state transitions
		next_state = current_state;
		
		case (current_state)
			s_IDLE: begin
				if(tx_line == 0) begin					// Wait for tx_line = low
					next_state = s_START;
				end
			end
	
			s_START: begin									// Offset clock to sample at bit center
				if(clk_count >= CLK_PER_BIT/2) begin
					next_state = s_DATA;
				end
			end
				
			s_DATA: begin									// Store the received byte
				if((clk_count == CLK_PER_BIT-1) && (bit_index == 7)) begin
					next_state = s_STOP;
				end
			end
			
			s_STOP: begin									// Indicate the byte is ready
				if((clk_count >= CLK_PER_BIT/2) && (tx_line == 1)) begin
					next_state = s_CLEAN;
				end
			end
		
			s_CLEAN: begin									// Cleanup state 
				next_state = s_IDLE;
			end
		endcase
	end
		
		always @(*) begin									// FSM block for state outputs
			next_clk_count  = clk_count;
			next_bit_index  = bit_index;
			next_rx_data    = rx_data;
			next_data_valid = 1'b0;
			
			case(current_state)
			
				s_IDLE: begin
					next_clk_count  = 0;
					next_bit_index  = 0;
				end
				
				s_START: begin
					if(clk_count < CLK_PER_BIT/2) begin		// Offset the original clock
						next_clk_count = clk_count + 1;
					end else begin
						next_clk_count = 0;
					end
				end
				
				s_DATA: begin
					if(clk_count < CLK_PER_BIT-1) begin
						next_clk_count = clk_count + 1;	
					end else begin
						next_clk_count = 0;
						next_rx_data   = {tx_line, rx_data[7:1]};
						
						if (bit_index < 3'd7) begin			// Count the 8 bits 
							next_bit_index = bit_index + 1;
						end else begin
							next_bit_index = 0;
						end
					
					end
				end
			
				s_STOP: begin
					if(tx_line == 1) begin
						next_data_valid = 1'b1;
						
						if(clk_count < CLK_PER_BIT/2) begin
							next_clk_count = clk_count + 1;
						end else begin
							next_clk_count = 0;
						end
					end
				end
				
				s_CLEAN: begin
					next_data_valid = 1'b0;
					next_rx_data = 8'b00000000;
				end		
			endcase
		end
		
			
endmodule