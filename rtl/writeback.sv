/**
    * writeback.sv
    * 
    * This module represents the writeback stage of a pipelined processor.
    *
    * For now, it just prints out the PC and instruction at the writeback stage.
    * It also provides placeholder outputs for the register file writeback signals.
    */
module writeback (
    input logic clk,
    input logic reset,

    // input and output the pc and instr
    input logic [31:0] mewb_pc,
    input logic [31:0] mewb_instr,

    // phase 4 additional inputs
    input logic [31:0]  mewb_alu_result,
    input logic [4:0]   mewb_rd,
    input logic         mewb_regwrite,

    input enum_defines_pkg::rfwt_sel_t  mewb_rfwt_sel,




    // Output control signals (signals not registers since they'll be registered in the reg file) 
    // these are just passed to the decode stage to then use as input for the regfile
    output logic [4:0] s_wb_rd,         // destination register address
    output logic [31:0] s_wb_writedata, // data to write to destination register
    output logic s_wb_regwrite          // write enable

    );

    always_comb begin
        s_wb_rd = mewb_rd; 
        if (mewb_rfwt_sel == enum_defines_pkg::RFWT_ALU) s_wb_writedata = mewb_alu_result;
        else if (mewb_rfwt_sel == enum_defines_pkg::RFWT_PC) s_wb_writedata = mewb_pc + 4; 

        if(reset) begin
            s_wb_regwrite = 1'b0;
        end else if (mewb_rd == 5'd0) begin
            s_wb_regwrite = 1'b0; 
        end else begin
            s_wb_regwrite = mewb_regwrite; 
        end
    end

    // logic [4:0] idwb_rd; 
    // logic [31:0] idwb_writedata;
    // logic idwb_regwrite; 

    //assign s_wb_rd = 5'b00000; // Placeholder assignment
    //assign s_wb_writedata = 32'h00000000; // Placeholder assignment
    //assign s_wb_regwrite = 1'b0; // Placeholder assignment
    // print out the pc and instruction at the writeback stage
    
    always_ff @(posedge clk) begin
        if (!reset) begin
            $display("(%0d) Writeback Stage: PC = %h, Instruction = %h", $time, mewb_pc, mewb_instr);
        end
    end
endmodule
