`timescale 1ns / 1ps

module uart_dynamic_tb;

    // Parameters
    parameter CLK_MHz = 50;
    
    // Testbench signals
    reg clk;
    reg reset;
    
    // Dynamic Baudrate input
    reg [31:0] baundrate;
    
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
    uart_dynamic #(
        .CLK_MHz(CLK_MHz)
    ) uut (
        .clk(clk),
        .reset(reset),
        .baundrate(baundrate),
        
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
        baundrate = 9600; // Default to 9600

        // Wait 100 ns for global reset to finish
        #100;
        reset = 0;
        
        // Wait some time
        #200;
        
        // --- Test Case 1: Send byte 'A' at 9600 baud ---
        $display("[%0t] Starting Test 1: Sending byte 0x41 at 9600 baud", $time);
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
        
        // Wait before next test
        #500000; 
        
        // --- Test Case 2: Change baudrate to 115200 and send 'Z' ---
        $display("[%0t] Changing baudrate to 115200", $time);
        baundrate = 115200;
        #1000; // Wait for logic to settle
        
        $display("[%0t] Starting Test 2: Sending byte 0x5A at 115200 baud", $time);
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
        
        // End simulation
        #100000;
        $display("Simulation Finished.");
        $finish;
    end

endmodule
