`timescale 1ns / 1ps

module uart_checksum_tb;

    // Parameters
    parameter CLK_MHz = 50;
    parameter BAUNDRATE = 9600;
    
    // Testbench signals
    reg clk;
    reg reset;
    
    // Receiver interface
    wire rxd;
    wire rxvalid;
    wire [7:0] rxbyte;
    
    // Transmitter interface
    wire txd;
    reg txvalid;
    reg [7:0] txbyte;

    // Loopback connection (TX to RX)
    assign rxd = txd;

    // Instantiate the module under test (MUT)
    uart_checksum #(
        .CLK_MHz(CLK_MHz),
        .BAUNDRATE(BAUNDRATE)
    ) uut (
        .clk(clk),
        .reset(reset),
        
        .rxd(rxd),
        .rxvalid(rxvalid),
        .rxbyte(rxbyte),
        
        .txd(txd),
        .txvalid(txvalid),
        .txbyte(txbyte)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #10 clk = ~clk; // 50 MHz clock -> 20ns period
    end
    
    // Test stimulus
    initial begin
        // Initialize Inputs
        reset = 1;
        txvalid = 0;
        txbyte = 0;

        // Wait 100 ns for global reset to finish
        #100;
        reset = 0;
        
        // Wait some time
        #200;
        
        // --- Test Case 1: Send a single byte 'A' (8'h41) ---
        // 8'h41 = 01000001 in binary -> 2 ones -> Even Parity bit should be 0
        $display("[%0t] Starting Test 1: Sending byte 0x41", $time);
        @(posedge clk);
        txbyte = 8'h41;
        txvalid = 1;
        @(posedge clk);
        txvalid = 0;
        
        // Wait for receiver to get the valid data
        @(posedge rxvalid);
        $display("[%0t] Received valid signal. Data = 0x%h", $time, rxbyte);
        if (rxbyte === 8'h41) begin
            $display("Test 1 PASSED!");
        end else begin
            $display("Test 1 FAILED! Expected 0x41, got 0x%h", rxbyte);
        end
        
        // Wait a bit before next test
        #500000; 
        
        // --- Test Case 2: Send byte 'Z' (8'h5A) ---
        // 8'h5A = 01011010 in binary -> 4 ones -> Even Parity bit should be 0
        $display("[%0t] Starting Test 2: Sending byte 0x5A", $time);
        @(posedge clk);
        txbyte = 8'h5A;
        txvalid = 1;
        @(posedge clk);
        txvalid = 0;
        
        @(posedge rxvalid);
        $display("[%0t] Received valid signal. Data = 0x%h", $time, rxbyte);
        if (rxbyte === 8'h5A) begin
            $display("Test 2 PASSED!");
        end else begin
            $display("Test 2 FAILED! Expected 0x5A, got 0x%h", rxbyte);
        end
        
        // --- Test Case 3: Send odd-parity byte 'C' (8'h43) ---
        // 8'h43 = 01000011 in binary -> 3 ones -> Even Parity bit should be 1
        #500000;
        $display("[%0t] Starting Test 3: Sending byte 0x43", $time);
        @(posedge clk);
        txbyte = 8'h43;
        txvalid = 1;
        @(posedge clk);
        txvalid = 0;
        
        @(posedge rxvalid);
        $display("[%0t] Received valid signal. Data = 0x%h", $time, rxbyte);
        if (rxbyte === 8'h43) begin
            $display("Test 3 PASSED!");
        end else begin
            $display("Test 3 FAILED! Expected 0x43, got 0x%h", rxbyte);
        end

        // End simulation
        #100000;
        $display("Simulation Finished.");
        $finish;
    end

endmodule
