`timescale 1ns / 1ps

module uart_checksum #(
    parameter CLK_MHz = 50,
    parameter BAUNDRATE = 9600
)(
    input wire clk,
    input wire reset,
    
    // UART Receiver Interface
    input wire rxd,
    output reg rxvalid,
    output reg [7:0] rxbyte,

    // UART Transmitter Interface
    output reg txd,
    input wire txvalid,
    input wire [7:0] txbyte
);

    localparam BAUD_LIMIT = (CLK_MHz * 1000000) / BAUNDRATE;
    
    // --- UART Receiver ---
    reg [2:0] rx_state;
    // States: IDLE, START, DATA, PARITY, STOP
    localparam RX_IDLE = 3'd0, RX_START = 3'd1, RX_DATA = 3'd2, RX_PARITY = 3'd3, RX_STOP = 3'd4;
    
    reg [31:0] rx_baud_count;
    reg [3:0] rx_bit_idx;
    reg [7:0] rx_shift_reg;
    reg rx_parity_calc;
    reg rxd_sync1, rxd_sync2;
    
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            rxd_sync1 <= 1'b1;
            rxd_sync2 <= 1'b1;
        end else begin
            rxd_sync1 <= rxd;
            rxd_sync2 <= rxd_sync1;
        end
    end

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_state <= RX_IDLE;
            rx_baud_count <= 0;
            rx_bit_idx <= 0;
            rxvalid <= 1'b0;
            rxbyte <= 8'h00;
            rx_shift_reg <= 8'h00;
            rx_parity_calc <= 1'b0;
        end else begin
            rxvalid <= 1'b0; // Default to 0
            
            case (rx_state)
                RX_IDLE: begin
                    if (rxd_sync2 == 1'b0) begin
                        rx_state <= RX_START;
                        rx_baud_count <= BAUD_LIMIT / 2;
                    end
                end
                
                RX_START: begin
                    if (rx_baud_count == 0) begin
                        if (rxd_sync2 == 1'b0) begin
                            rx_state <= RX_DATA;
                            rx_baud_count <= BAUD_LIMIT - 1;
                            rx_bit_idx <= 0;
                            rx_parity_calc <= 1'b0;
                        end else begin
                            rx_state <= RX_IDLE;
                        end
                    end else begin
                        rx_baud_count <= rx_baud_count - 1;
                    end
                end
                
                RX_DATA: begin
                    if (rx_baud_count == 0) begin
                        rx_shift_reg <= {rxd_sync2, rx_shift_reg[7:1]};
                        rx_parity_calc <= rx_parity_calc ^ rxd_sync2; // Calculate Even Parity
                        rx_baud_count <= BAUD_LIMIT - 1;
                        if (rx_bit_idx == 7) begin
                            rx_state <= RX_PARITY;
                        end else begin
                            rx_bit_idx <= rx_bit_idx + 1;
                        end
                    end else begin
                        rx_baud_count <= rx_baud_count - 1;
                    end
                end
                
                RX_PARITY: begin
                    if (rx_baud_count == 0) begin
                        // Check parity. received parity should equal rx_parity_calc (Even Parity)
                        if (rxd_sync2 == rx_parity_calc) begin
                            rx_state <= RX_STOP;
                        end else begin
                            rx_state <= RX_IDLE; // Parity Error! Drop the packet
                        end
                        rx_baud_count <= BAUD_LIMIT - 1;
                    end else begin
                        rx_baud_count <= rx_baud_count - 1;
                    end
                end
                
                RX_STOP: begin
                    if (rx_baud_count == 0) begin
                        rx_state <= RX_IDLE;
                        if (rxd_sync2 == 1'b1) begin
                            rxvalid <= 1'b1;
                            rxbyte <= rx_shift_reg;
                        end
                    end else begin
                        rx_baud_count <= rx_baud_count - 1;
                    end
                end
                
                default: rx_state <= RX_IDLE;
            endcase
        end
    end

    // --- UART Transmitter ---
    reg [2:0] tx_state;
    localparam TX_IDLE = 3'd0, TX_START = 3'd1, TX_DATA = 3'd2, TX_PARITY = 3'd3, TX_STOP = 3'd4;
    
    reg [31:0] tx_baud_count;
    reg [3:0] tx_bit_idx;
    reg [7:0] tx_shift_reg;
    reg tx_parity_calc;
    
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            tx_state <= TX_IDLE;
            txd <= 1'b1;
            tx_baud_count <= 0;
            tx_bit_idx <= 0;
            tx_shift_reg <= 8'h00;
            tx_parity_calc <= 1'b0;
        end else begin
            case (tx_state)
                TX_IDLE: begin
                    txd <= 1'b1;
                    if (txvalid) begin
                        tx_shift_reg <= txbyte;
                        tx_state <= TX_START;
                        tx_baud_count <= BAUD_LIMIT - 1;
                        txd <= 1'b0;
                        tx_parity_calc <= ^txbyte; // Calculate Even Parity using reduction XOR
                    end
                end
                
                TX_START: begin
                    if (tx_baud_count == 0) begin
                        tx_state <= TX_DATA;
                        tx_baud_count <= BAUD_LIMIT - 1;
                        txd <= tx_shift_reg[0];
                        tx_shift_reg <= {1'b0, tx_shift_reg[7:1]};
                        tx_bit_idx <= 1;
                    end else begin
                        tx_baud_count <= tx_baud_count - 1;
                    end
                end
                
                TX_DATA: begin
                    if (tx_baud_count == 0) begin
                        if (tx_bit_idx == 8) begin
                            tx_state <= TX_PARITY;
                            tx_baud_count <= BAUD_LIMIT - 1;
                            txd <= tx_parity_calc; // Send Parity bit
                        end else begin
                            tx_baud_count <= BAUD_LIMIT - 1;
                            txd <= tx_shift_reg[0];
                            tx_shift_reg <= {1'b0, tx_shift_reg[7:1]};
                            tx_bit_idx <= tx_bit_idx + 1;
                        end
                    end else begin
                        tx_baud_count <= tx_baud_count - 1;
                    end
                end
                
                TX_PARITY: begin
                    if (tx_baud_count == 0) begin
                        tx_state <= TX_STOP;
                        tx_baud_count <= BAUD_LIMIT - 1;
                        txd <= 1'b1; // Send stop bit
                    end else begin
                        tx_baud_count <= tx_baud_count - 1;
                    end
                end
                
                TX_STOP: begin
                    if (tx_baud_count == 0) begin
                        tx_state <= TX_IDLE;
                    end else begin
                        tx_baud_count <= tx_baud_count - 1;
                    end
                end
                
                default: tx_state <= TX_IDLE;
            endcase
        end
    end

endmodule
