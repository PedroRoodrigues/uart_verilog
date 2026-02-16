module uart_tx #(											
	parameter CLK = 50_000_000,						// System clock in Hz
	parameter BAUD_RATE = 9600							// Target baud rate 
)(
	input clk,												// System clock
	input rst_n,											// Asynchronous reset (active low)
	
	//Tx Hardware Interface
	input tx_start,										// Pulse high to initiate transmission
	input [0:7] tx_data,									// 8-bit data byte to transmit
	
	//Tx Hardware Output
	output reg tx_line,									// Serial data output
	output reg tx_busy									// Busy tx signal
);

	localparam CLK_PER_BIT = CLK / BAUD_RATE;		//	Number of clock cycles per bit

	//FSM states
	localparam s_IDLE 	= 3'b000;					// Waiting for tx_start				
	localparam s_START 	= 3'b001;					// Send start bit (Low)
	localparam s_DATA 	= 3'b010;					// Send 8 Data bits
	localparam s_STOP 	= 3'b011;					// Send stop bit (High)
	localparam s_CLEAN 	= 3'b100;					// Cleanup state
	
	//Local parameters 
	reg [2:0] 	current_state, next_state;			// FSM current state
	reg [15:0] 	clk_count, 		next_clk_count;		// Clock count for sync with clk_per_bit
	reg [2:0] 	bit_index, 		next_bit_index;		// Index for data array
	reg [7:0] 	data_temp, 		next_data_temp;		// Carry the original data
	reg 			next_tx_line, 	next_tx_busy;	// Tx output and tx busy signals
	
	
	always @(posedge clk or negedge rst_n) begin	// fsm block for state update
		if(!rst_n) begin
			current_state 	<= s_IDLE;
			tx_line 			<= 1'b1;						// UART line idles High
			tx_busy 			<= 1'b0;
			clk_count 		<= 0;
			bit_index 		<= 0;
			data_temp 		<= 0;
		end else begin	
			current_state 	<= next_state;
			tx_line 			<= next_tx_line;
			tx_busy 			<= next_tx_busy;
			clk_count 		<= next_clk_count;
			bit_index 		<= next_bit_index;
			data_temp 		<= next_data_temp;
		end
	end
	
	always @(*) begin											// FSM block for state transitions
		next_state = current_state;

		case(current_state)
			
			s_IDLE: begin										// Wait for the start bit
				if(tx_start == 1'b1) begin
					next_state = s_START;
				end
			end
			
			s_START: begin										// Holds start bit for the duration of CLK_PER_BIT
				if(clk_count >= CLK_PER_BIT - 1) begin
					next_state = s_DATA;
				end
			end
			
			s_DATA: begin										// Transition to s_stop after 8-bits are sent
				if((clk_count >= CLK_PER_BIT - 1) && (bit_index == 7)) begin
					next_state = s_STOP;
				end
			end
			
			s_STOP: begin						
				if(clk_count >= CLK_PER_BIT - 1) begin
					next_state = s_CLEAN;
				end
			end
			
			s_CLEAN: begin					
				next_state = s_IDLE;
			end
			
		endcase
	
	end
	
	always @(*) begin											// FSM block for state outputs
			// Default assigments to previne latches
			next_clk_count = clk_count;
			next_bit_index = bit_index;
			next_data_temp = data_temp;
			next_tx_line = tx_line;
			next_tx_busy = tx_busy;
		
	
		case(current_state)
			s_IDLE: begin									// Default bit values awaiting to transmit
				next_tx_line 		= 1'b1;				
				next_tx_busy 		= 1'b0;
				next_clk_count 	= 1'b0;
				next_bit_index 	= 1'b0;
			end
			
			s_START: begin									
				next_data_temp = tx_data;				// Sample data at start
				next_tx_busy 	= 1'b1;
				next_tx_line 	= 1'b0;
				
				if(clk_count < CLK_PER_BIT-1) begin	// Wait for UART bit width
						next_clk_count = clk_count + 1;	
					end else begin
						next_clk_count = 0;
					end
			end
			
			s_DATA: begin
				next_tx_line = data_temp[bit_index]; //Send LSB first
				
				if(clk_count < CLK_PER_BIT - 1) begin
						next_clk_count = clk_count + 1;
					end else begin
						next_clk_count = 0;
						if(bit_index < 7) begin			
							next_bit_index = bit_index + 1;
						end else begin
							next_bit_index = 0;
						end
					end
				
			end 
			
			s_STOP: begin
				next_tx_line = 1'b1;						// Stop bit is High
					
				if(clk_count < CLK_PER_BIT - 1) begin
					next_clk_count = clk_count + 1;
				end else begin
					next_clk_count = 0;
				end
			end
			
			s_CLEAN: begin
				next_tx_busy = 1'b0;						// Release busy flag
			end
		
		endcase
	end

				
endmodule
