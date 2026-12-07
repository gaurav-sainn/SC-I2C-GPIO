
`timescale 1ns/1ps

module sc584_i2c_dgpio #(
    parameter [6:0] I2C_SLAVE_ADDR = 7'h20
)(
    input  wire clk_100mhz,
    input  wire rst_n,
    // I2C interface from SC584
    input  wire i2c_scl,
    inout  wire i2c_sda,
    // FOUR INDEPENDENT 1-BIT DGPIO OUTPUTS
    output wire dgpio0,
    output wire dgpio1,
    output wire dgpio2,
    output wire dgpio3
);
    // DGPIO registers
    reg dgpio0_reg;
    reg dgpio1_reg;
    reg dgpio2_reg;
    reg dgpio3_reg;

    assign dgpio0 = dgpio0_reg;
    assign dgpio1 = dgpio1_reg;
    assign dgpio2 = dgpio2_reg;
    assign dgpio3 = dgpio3_reg;

    
    // Synchronizers , taken 100 MHz FPGA clock
    // and  SC584 I2C clock = 400 kHz
    // 100 MHz / 400 kHz = 250 clocks/I2C period

    reg scl_ff1;
    reg scl_ff2;
    reg scl_ff2_d;

    reg sda_ff1;
    reg sda_ff2;
    reg sda_ff2_d;

    // schronize teh data to avoid metastablity
    always @(posedge clk_100mhz or negedge rst_n) begin
        if (!rst_n) begin
            scl_ff1   <= 1'b1;
            scl_ff2   <= 1'b1;
            scl_ff2_d <= 1'b1;
            sda_ff1   <= 1'b1;
            sda_ff2   <= 1'b1;
            sda_ff2_d <= 1'b1;
        end
        else begin
            scl_ff1   <= i2c_scl;
            scl_ff2   <= scl_ff1;
            scl_ff2_d <= scl_ff2;

            sda_ff1   <= i2c_sda;
            sda_ff2   <= sda_ff1;
            sda_ff2_d <= sda_ff2;
        end
    end
    // SCL edges
    wire scl_rising;
    wire scl_falling;

    assign scl_rising  =  scl_ff2 & ~scl_ff2_d;
    assign scl_falling = ~scl_ff2 &  scl_ff2_d;

    // START / STOP condition wires
    wire start_condition;
    wire stop_condition;

    assign start_condition = scl_ff2 && sda_ff2_d && !sda_ff2;
    assign stop_condition = scl_ff2 && !sda_ff2_d && sda_ff2;

    reg sda_drive_low;

    assign i2c_sda = sda_drive_low ? 1'b0 : 1'bz;

    // State machine
    localparam STATE_IDLE       = 4'd0;
    localparam STATE_ADDRESS    = 4'd1;
    localparam STATE_ADDR_ACK   = 4'd2;
    localparam STATE_REGISTER   = 4'd3;
    localparam STATE_REG_ACK    = 4'd4;
    localparam STATE_DATA       = 4'd5;
    localparam STATE_DATA_ACK   = 4'd6;

    // Registers
    reg [3:0] state;

    reg [7:0] rx_shift;
    reg [7:0] register_addr;
	wire[7:0] addr_byte;
    reg [2:0] bit_count;
    reg address_valid;
    reg rw_bit;
	wire [7:0] data_byte;

	assign addr_byte  = {rx_shift[6:0],sda_ff2};
	assign data_byte  = {rx_shift[6:0],sda_ff2};
	
    
    // state machine is in progress/ started
    always @(posedge clk_100mhz or negedge rst_n) begin
        if (!rst_n) begin
            state          <= STATE_IDLE;
            rx_shift       <= 8'h00;
            register_addr  <= 8'h00;
            bit_count      <= 3'd0;
            address_valid  <= 1'b0;
            rw_bit         <= 1'b0;
            sda_drive_low  <= 1'b0;
            dgpio0_reg     <= 1'b0;
            dgpio1_reg     <= 1'b0;
            dgpio2_reg     <= 1'b0;
            dgpio3_reg     <= 1'b0;
        end
        else begin
            // STOP will always returns bus to IDLE
            if (stop_condition) begin
                state         <= STATE_IDLE;
                bit_count     <= 3'd0;
                sda_drive_low <= 1'b0;
            end
            // START condition for check address 
            else if (start_condition) begin
                state         <= STATE_ADDRESS;
                bit_count     <= 3'd0;
                rx_shift      <= 8'h00;
                address_valid <= 1'b0;
                sda_drive_low <= 1'b0;
            end
            else begin
                case (state)
                    STATE_IDLE: begin
                        sda_drive_low <= 1'b0;
                        bit_count     <= 3'd0;
                    end
                    // RECEIVE ADDRESS + R/W
                    // 8 bits:bit 7..1 = slave address
                    // bit 0    = R/W
                    STATE_ADDRESS: begin
                        if (scl_rising) begin
                            rx_shift <= {rx_shift[6:0],sda_ff2};
                            if (bit_count == 3'd7) begin
								//addr_byte  = {rx_shift[6:0],sda_ff2};
                                if (addr_byte[7:1] == I2C_SLAVE_ADDR) begin
                                    address_valid <= 1'b1;
                                    rw_bit        <= addr_byte[0];
									if (addr_byte[0] == 1'b0) begin
										state <= STATE_ADDR_ACK;
									end
									else begin
										// Read not supported/ not included
										state         <= STATE_IDLE;
										sda_drive_low <= 1'b0;
									end
                                end
                                 else begin
									address_valid <= 1'b0;
									state         <= STATE_IDLE;
									sda_drive_low <= 1'b0;
								end
                                bit_count <= 3'd0;
                            end
                            else begin
                                bit_count <= bit_count + 1'b1;
                            end
                        end
                    end
                    // ADDRESS ACK
                    // Drive SDA LOW during ACK bit
					STATE_ADDR_ACK: begin
						// First falling edge: prepare ACK by pulling SDA LOW.
						if (scl_falling && !sda_drive_low) begin
							sda_drive_low <= 1'b1;
						end
						// Second falling edge:ACK clock is complete.
						// Release SDA and move to register reception.
						else if (scl_falling && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							state     <= STATE_REGISTER;
							bit_count <= 3'd0;
							rx_shift  <= 8'h00;
						end
					end
                    // RECEIVE REGISTER ADDRESS
                    STATE_REGISTER: begin
                        if (scl_rising) begin
                            rx_shift <= {rx_shift[6:0],sda_ff2};
                            if (bit_count == 3'd7) begin
                                register_addr <= {rx_shift[6:0],sda_ff2};
                                bit_count <= 3'd0;
                                state     <= STATE_REG_ACK;
                            end
                            else begin
                                bit_count <= bit_count + 1'b1;
                            end
                        end
                    end

                    // REGISTER ACK
					STATE_REG_ACK: begin
						// First falling edge:pull SDA LOW for ACK.
						if (scl_falling && !sda_drive_low) begin
							sda_drive_low <= 1'b1;
						end
						// Second falling edge:
						// ACK is complete. Release SDA and receive DATA.
						else if (scl_falling && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							state     <= STATE_DATA;
							bit_count <= 3'd0;
							rx_shift  <= 8'h00;
						end
					end
                    
					STATE_DATA: begin
						if (scl_rising) begin
							if (bit_count == 3'd7) begin
								// One I2C data byte that controls all four DGPIOs toggle of data
								dgpio0_reg <= data_byte[0];
								dgpio1_reg <= data_byte[1];
								dgpio2_reg <= data_byte[2];
								dgpio3_reg <= data_byte[3];
								bit_count <= 3'd0;
								rx_shift  <= 8'h00;
								state <= STATE_DATA_ACK;
							end
							else begin
								rx_shift <= {rx_shift[6:0],sda_ff2};
								bit_count <= bit_count + 1'b1;
							end
						end
					end
                    // DATA ACK
					STATE_DATA_ACK: begin
						// First falling edge:pull SDA LOW for ACK.
						if (scl_falling && !sda_drive_low) begin
							sda_drive_low <= 1'b1;
						end
						// Second falling edge:
						// ACK is complete.Release SDA.
						else if (scl_falling && sda_drive_low) begin
							sda_drive_low <= 1'b0;
							state     <= STATE_IDLE;
							bit_count <= 3'd0;
						end
					end
                    default: begin
                        state         <= STATE_IDLE;
                        bit_count     <= 3'd0;
                        sda_drive_low <= 1'b0;
                    end
                endcase
            end
        end
    end

endmodule