/**
    * mem.sv
    * 
    * This module represents the memory stage of a pipelined processor.
    *
    * For now, it just prints out the PC and instruction at the memory stage.
    */

module mem (
    input logic clk,
    input logic reset,

    // input and output the pc and instr
    input logic [31:0]  exme_pc,
    input logic [31:0]  exme_instr,

    // phase 4 inputs
    input logic [31:0]  exme_alu_result,
    input logic [4:0]   exme_rd, 
    input logic         exme_regwrite,

    input logic         exme_alu_zero,

    input enum_defines_pkg::branch_op_t     exme_branch_op,
    input enum_defines_pkg::rfwt_sel_t      exme_rfwt_sel,

    // pass out the pc and instruction (registered)
    output logic [31:0] mewb_pc,
    output logic [31:0] mewb_instr,

    // phase 4 outputs
    output logic [31:0] mewb_alu_result,
    output logic [4:0]  mewb_rd,
    output logic        mewb_regwrite,

    output enum_defines_pkg::pc_src_t   s_pc_src,
    output enum_defines_pkg::rfwt_sel_t mewb_rfwt_sel
    );

    always_comb begin
        if (exme_branch_op == enum_defines_pkg::BRANCHOP_TRUE) s_pc_src = enum_defines_pkg::PC_TARGET;
        else if (exme_branch_op == enum_defines_pkg::BRANCHOP_FALSE) s_pc_src = enum_defines_pkg::PC_PC4;
        else if (exme_branch_op == enum_defines_pkg::BRANCHOP_COND_TRUE) begin
            if (exme_alu_zero == 1'b1) s_pc_src = enum_defines_pkg::PC_TARGET;
                else                   s_pc_src = enum_defines_pkg::PC_PC4;
        end
        else if (exme_branch_op == enum_defines_pkg::BRANCHOP_COND_FALSE) begin
            if (exme_alu_zero == 1'b0) s_pc_src = enum_defines_pkg::PC_TARGET; 
            else                       s_pc_src = enum_defines_pkg::PC_PC4;
        end
    end

    // register pc and instr (to pass to next stage)
    always_ff @(posedge clk) begin
        if (reset) begin
            mewb_pc         <= 32'h0;
            mewb_instr      <= 32'h0;
            mewb_alu_result <= 32'h0; 
            mewb_rd         <= 5'b0; 
            mewb_regwrite   <= 1'b0; 
            mewb_rfwt_sel   <= enum_defines_pkg::RFWT_ALU;
        end else begin
            mewb_pc         <= exme_pc;
            mewb_instr      <= exme_instr;
            mewb_alu_result <= exme_alu_result; 
            mewb_rd         <= exme_rd; 
            mewb_regwrite   <= exme_regwrite; 
            mewb_rfwt_sel   <= exme_rfwt_sel;
        end
    end

    // print out the pc and instruction at the memory stage
    // always_ff @(posedge clk) begin
    //     if (!reset) begin
    //         $display("(%0d) Memory Stage: PC = %h, Instruction = %h", $time, exme_pc, exme_instr);
    //     end
    // end
endmodule
