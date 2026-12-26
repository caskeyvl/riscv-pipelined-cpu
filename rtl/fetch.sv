/**
    * fetch.sv
    * 
    * This module represents the fetch stage of a pipelined processor.
    * It fetches instructions from instruction memory based on the program counter (PC)
    * and passes the fetched instruction and PC to the next stage.
    */

module fetch (
    input logic clk, 
    input logic reset, 

    // To/from the instruction memory (assumed combinational)    
    input logic [31:0] instruction_data,
    input enum_defines_pkg::pc_src_t  s_pc_src,
    input logic [31:0] branch_target_address,


    output logic [31:0] instruction_address,
    output logic        s_flush_pipeline,

    // passing to the next stage
    output logic [31:0] ifid_pc,
    output logic [31:0] ifid_instr

    );
    // Program Counter 
    logic [31:0] pc;
    // Instruction 
    logic [31:0] s_id_instr;

    logic [31:0] next_pc;

    assign s_flush_pipeline = (s_pc_src == enum_defines_pkg::PC_TARGET) ? 1'b1 : 1'b0;

    /** Your code here **/
    // Main three things it needs to do:
    // increment the program counter
    // assign to the instruction address to fetch the instruction
    // register the outputs to pass to the next stage
    
    /* ------------- SECTION 1: Fetch Stage ------------- */
    always_comb begin
        if(s_pc_src == enum_defines_pkg::PC_TARGET) next_pc = branch_target_address;
        else                                        next_pc = pc + 4; 
        instruction_address = pc; 
        s_id_instr = instruction_data; 
    end

    // Set pc = pc + 4, or reset
    always_ff @(posedge clk) begin
        if (reset) begin
            pc          <= 32'b0;
            ifid_pc     <= 32'b0;
            ifid_instr  <= 32'h00000013; 
        end else if (s_flush_pipeline) begin
            pc          <= next_pc;
            ifid_pc     <= 32'b0;
            ifid_instr  <= 32'h00000013; 
        end else begin
            pc          <= next_pc; 
            ifid_pc     <= pc;
            ifid_instr  <= s_id_instr;  
        end
    end

endmodule
