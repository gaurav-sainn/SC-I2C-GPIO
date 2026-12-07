`timescale 1ns/1ps

module tb_sc584_i2c_dgpio;

    // Clock / Reset
    reg clk_100mhz;
    reg rst_n;

    // 100 MHz = 10 ns period
    initial begin
        clk_100mhz = 1'b0;
        forever #5 clk_100mhz = ~clk_100mhz;
    end
    // I2C bus
    reg scl_master;

    // SDA is open drain
    // 0 = drive LOW
    // 1 = release bus
    reg sda_master_drive_low;

    wire i2c_sda;
    wire i2c_scl;
	
    pullup(i2c_sda);
    
	assign i2c_scl = scl_master;

    assign i2c_sda = sda_master_drive_low ? 1'b0 : 1'bz;
    // DGPIO outputs
    wire dgpio0;
    wire dgpio1;
    wire dgpio2;
    wire dgpio3;
    // DUT instiation
    sc584_i2c_dgpio #(
        .I2C_SLAVE_ADDR(7'h20)
    )
    DUT (
        .clk_100mhz (clk_100mhz),
        .rst_n      (rst_n),
        .i2c_scl    (i2c_scl),
        .i2c_sda    (i2c_sda),
        .dgpio0     (dgpio0),
        .dgpio1     (dgpio1),
        .dgpio2     (dgpio2),
        .dgpio3     (dgpio3)
    );

    // I2C timing: 400 kHz
    // Period = 2.5 us
    // Half period = 1.25 us
   
    parameter I2C_HALF_PERIOD = 1250;
    
	// Test counters
    integer errors;
    integer tests;
    // I2C START
    task i2c_start;
    begin
        // Bus idle
        scl_master = 1'b1;
        sda_master_drive_low = 1'b0;
        #I2C_HALF_PERIOD;
        // SDA HIGH -> LOW while SCL HIGH
        sda_master_drive_low = 1'b1;
        #I2C_HALF_PERIOD;
        scl_master = 1'b0;
        #I2C_HALF_PERIOD;
    end
    endtask

    // I2C STOP
    task i2c_stop;
    begin
        // Ensure SCL LOW
        scl_master = 1'b0;
        // SDA LOW
        sda_master_drive_low = 1'b1;
        #I2C_HALF_PERIOD;
        // SCL HIGH
        scl_master = 1'b1;
        #I2C_HALF_PERIOD;
        // Release SDA -> HIGH
        sda_master_drive_low = 1'b0;
        #I2C_HALF_PERIOD;
    end
    endtask


    // Write one I2C bit
    task i2c_write_bit;
        input bit_value;
        begin
            scl_master = 1'b0;
            if (bit_value)
                sda_master_drive_low = 1'b0;
            else
                sda_master_drive_low = 1'b1;
            #I2C_HALF_PERIOD;
            scl_master = 1'b1;
            #I2C_HALF_PERIOD;
            scl_master = 1'b0;
            #I2C_HALF_PERIOD;
        end
    endtask


    // Write one I2C byte:MSB first
    // Returns ACK from slave
    task i2c_write_byte;
        input [7:0] data_byte;
        integer i;
        begin
            // Send 8 bits MSB first
            for (i = 7; i >= 0; i = i - 1) begin
                i2c_write_bit(data_byte[i]);
            end
            // ACK clock,Slave controls SDA
            // Master releases SDA
            scl_master = 1'b0;
            sda_master_drive_low = 1'b0;
            #I2C_HALF_PERIOD;
            scl_master = 1'b1;
            #I2C_HALF_PERIOD;
            if (i2c_sda !== 1'b0) begin
                $display("ERROR: No ACK received for byte %02h at time %0t",data_byte,$time);
                errors = errors + 1;
            end
            else begin
                $display("ACK received for byte %02h at time %0t",data_byte,$time);
            end
            scl_master = 1'b0;
            #I2C_HALF_PERIOD;
        end
    endtask
   
    // SC584 WRITE TRANSACTION
    // Format:START,Slave Address + WRITE,Register Address,Data,STOP
    task sc584_write;
        input [7:0] register_address;
        input [7:0] data_byte;
        begin
            $display("");
            $display("----------------------------------------");
            $display("SC584 WRITE: REG=%02h DATA=%02h",register_address,data_byte);
            $display("----------------------------------------");

            i2c_start();

            // 7-bit address = 0x20
            // Write bit = 0
            //
            // 0x20 << 1 = 0x40
            i2c_write_byte(8'h40);
            // Register
            i2c_write_byte(register_address);
            // Data
            i2c_write_byte(data_byte);
            i2c_stop();
            // Give FPGA time to settle
            #1000;
        end
    endtask


    //==============================================================
    // Check DGPIO0
    //==============================================================
    task check_dgpio0;
        input expected;
        begin
            tests = tests + 1;
            if (dgpio0 !== expected) begin
                $display("ERROR: DGPIO0 expected=%b actual=%b",expected,dgpio0);
                errors = errors + 1;
            end
            else begin
                $display("PASS: DGPIO0 = %b",dgpio0);
            end
        end
    endtask


    //==============================================================
    // Check DGPIO1
    //==============================================================
    task check_dgpio1;
        input expected;
        begin
            tests = tests + 1;
            if (dgpio1 !== expected) begin
                $display("ERROR: DGPIO1 expected=%b actual=%b",expected,dgpio1);
                errors = errors + 1;
            end
            else begin
                $display("PASS: DGPIO1 = %b",dgpio1);
            end
        end
    endtask


    //==============================================================
    // Check DGPIO2
    //==============================================================
    task check_dgpio2;
        input expected;
        begin
            tests = tests + 1;
            if (dgpio2 !== expected) begin
                $display("ERROR: DGPIO2 expected=%b actual=%b",expected,dgpio2);
                errors = errors + 1;
            end
            else begin
                $display("PASS: DGPIO2 = %b",dgpio2);
            end
        end
    endtask


    //==============================================================
    // Check DGPIO3
    //==============================================================
    task check_dgpio3;
        input expected;
        begin
            tests = tests + 1;
            if (dgpio3 !== expected) begin
                $display("ERROR: DGPIO3 expected=%b actual=%b",expected,dgpio3);
                errors = errors + 1;
            end
            else begin
                $display("PASS: DGPIO3 = %b",dgpio3);
            end
        end
    endtask


    //==============================================================
    // MAIN TEST
    //==============================================================
    initial begin

        errors = 0;
        tests  = 0;

        //==========================================================
        // Initial bus state
        //==========================================================
        scl_master = 1'b1;
        sda_master_drive_low = 1'b0;

        rst_n = 1'b0;
        #1000;
        rst_n = 1'b1;
        #2000;

        //==========================================================
        // TEST 1
        // All DGPIO should initially be LOW
        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 1: RESET STATE");
        $display("========================================");

        check_dgpio0(1'b0);
        check_dgpio1(1'b0);
        check_dgpio2(1'b0);
        check_dgpio3(1'b0);


        //==========================================================
        // TEST 2
        // DGPIO0 = HIGH
        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 2: DGPIO0 HIGH");
        $display("========================================");

        sc584_write(8'h00,8'h01);

        check_dgpio0(1'b1);
        check_dgpio1(1'b0);
        check_dgpio2(1'b0);
        check_dgpio3(1'b0);

        //==========================================================
        // TEST 3
        // DGPIO1 = HIGH
        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 3: DGPIO HIGH");
        $display("========================================");

        sc584_write(8'h01,8'h0F);

        check_dgpio0(1'b1);
        check_dgpio1(1'b1);
        check_dgpio2(1'b1);
        check_dgpio3(1'b1);

        //==========================================================
        // TEST 4
        // DGPIO2 = HIGH
        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 4: DGPIO HIGH-LOW-HIGH-LOW");
        $display("========================================");

        sc584_write(8'h02,8'h0A);

        check_dgpio0(1'b0);
        check_dgpio1(1'b1);
        check_dgpio2(1'b0);
        check_dgpio3(1'b1);

        //==========================================================
        // TEST 5
        // DGPIO3 = HIGH
        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 5: DGPIO3 HIGH-LOW-HIGH-HIGH");
        $display("========================================");

        sc584_write(8'h03,8'h0B);

        check_dgpio0(1'b1);
        check_dgpio1(1'b1);
        check_dgpio2(1'b0);
        check_dgpio3(1'b1);

        //==========================================================
        // TEST 6
        // DGPIO0 LOW
        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 6: DGPIO0 LOW");
        $display("========================================");

        sc584_write(8'h00,8'h07);

        check_dgpio0(1'b1);
        check_dgpio1(1'b1);
        check_dgpio2(1'b1);
        check_dgpio3(1'b0);

//        //==========================================================
//        // TEST 7
//        // DGPIO1 LOW
//        //==========================================================
        $display("");
        $display("========================================");
        $display("TEST 7: DGPIO1 LOW");
        $display("========================================");

        sc584_write(8'h01,8'h00);

        check_dgpio0(1'b0);
        check_dgpio1(1'b0);
        check_dgpio2(1'b0);
        check_dgpio3(1'b0);


	/// explore and all combinational (if you need to observe )
//        //==========================================================
//        // TEST 8
//        // DGPIO2 LOW
//        //==========================================================
//        $display("");
//        $display("========================================");
//        $display("TEST 8: DGPIO2 LOW");
//        $display("========================================");

//        sc584_write(8'h02,8'h00);

//        check_dgpio0(1'b0);
//        check_dgpio1(1'b0);
//        check_dgpio2(1'b0);
//        check_dgpio3(1'b1);


//        //==========================================================
//        // TEST 9
//        // DGPIO3 LOW
//        //==========================================================
//        $display("");
//        $display("========================================");
//        $display("TEST 9: DGPIO3 LOW");
//        $display("========================================");

//        sc584_write(8'h03,8'h00);

//        check_dgpio0(1'b0);
//        check_dgpio1(1'b0);
//        check_dgpio2(1'b0);
//        check_dgpio3(1'b0);


//        //==========================================================
//        // TEST 10
//        // Check independent operation
//        //
//        // DGPIO0 = 1
//        // DGPIO1 = 0
//        // DGPIO2 = 1
//        // DGPIO3 = 0
//        //==========================================================
//        $display("");
//        $display("========================================");
//        $display("TEST 10: INDEPENDENT GPIO OPERATION");
//        $display("========================================");

//        sc584_write(8'h00, 8'h01);
//        sc584_write(8'h01, 8'h00);
//        sc584_write(8'h02, 8'h01);
//        sc584_write(8'h03, 8'h00);

//        check_dgpio0(1'b1);
//        check_dgpio1(1'b0);
//        check_dgpio2(1'b1);
//        check_dgpio3(1'b0);


        //==========================================================
        // Final result
        //==========================================================
        $display("");
        $display("========================================");
        $display("SIMULATION COMPLETE");
        $display("========================================");
        $display("TOTAL TESTS  = %0d", tests);
        $display("TOTAL ERRORS = %0d", errors);

        if (errors == 0) begin
            $display("");
            $display("*** ALL TESTS PASSED ***");
            $display("");
        end
        else begin
            $display("");
            $display("*** TEST FAILED ***");
            $display("");
        end
        #5000;
        $finish;
    end
endmodule