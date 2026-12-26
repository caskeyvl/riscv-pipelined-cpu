/**
    * execute.sv
    * 
    * This module represents the execute stage of a pipelined processor.
    *
    * For now, it just prints out the PC and instruction at the execute stage,
    * along with the values of reg1 and reg2 read from the register file,
    * and the immediate value extracted from the instruction.
    * It also prints out the instruction as a string (e.g., "add", "sub", etc.).
    */

module execute (
    input logic clk,
    input logic reset,

    // input the pc and instr
    input logic [31:0]      idex_pc,
    input logic [31:0]      idex_instr,

    // pass out the pc and instruction (registered)
    output logic [31:0]     exme_pc,
    output logic [31:0]     exme_instr,


    // inputs from decode stage (including phase 4)
    input logic [31:0]      idex_reg1,          // value read from rs1
    input logic [31:0]      idex_reg2,          // value read from rs2
    input logic [31:0]      idex_immed,         // value of immediate extracted from instruction
    input logic [31:0]      mewb_alu_result,    // mem wb alu
    input logic [4:0]       idex_rd,            // value of rd 
    input logic [4:0]       idex_rs1,           // decode -> ex rs1 forwarding
    input logic [4:0]       idex_rs2,           // decode -> ex rs2 forwarding
    input logic [4:0]       mewb_rd,            // rd forwarding
    input logic             idex_regwrite,      // value for regwrite
    input logic             mewb_regwrite,      // regwrite ctrl bit forwardin
    input logic             s_flush_pipeline,

    input enum_defines_pkg::alu_op_t        idex_alu_op,        // alu operation to complete
    input enum_defines_pkg::alu_src1_sel_t  idex_alu_src1_sel,
    input enum_defines_pkg::alu_src2_sel_t  idex_alu_src2_sel,  // alu src (imm or rs2) 
    input enum_defines_pkg::branch_sel_t    idex_branch_sel,
    input enum_defines_pkg::rfwt_sel_t      idex_rfwt_sel,
    input enum_defines_pkg::branch_op_t     idex_branch_op,


    // outputs
    output logic [31:0]     exme_alu_result,
    output logic [4:0]      exme_rd,
    output logic            exme_regwrite,
    output logic [31:0]     exme_target_address,
    output logic            exme_alu_zero,
    output enum_defines_pkg::rfwt_sel_t     exme_rfwt_sel,
    output enum_defines_pkg::branch_op_t    exme_branch_op
    );

    //internal signals (for assigning at output)
    logic [31:0]            alu_in2; 
    logic [31:0]            alu_result; 
    logic [31:0]            s_ex_fwdA; 
    logic [31:0]            s_ex_fwdB; 
    logic [31:0]            s_ex_alu_src1;
    logic [31:0]            s_ex_target_address;
    logic                   s_ex_alu_zero;
    enum_defines_pkg::alu_fwd_sel_t   s_ex_fwdA_sel;
    enum_defines_pkg::alu_fwd_sel_t   s_ex_fwdB_sel;

    // CTRL A
    always_comb begin
        if(exme_regwrite && (exme_rd != 5'd0) && (exme_rd == idex_rs1))
            s_ex_fwdA_sel = enum_defines_pkg::FWD_EXME;
        else if (mewb_regwrite && (mewb_rd != 5'd0) && (mewb_rd == idex_rs1))
            s_ex_fwdA_sel = enum_defines_pkg::FWD_MEWB;
        else
            s_ex_fwdA_sel = enum_defines_pkg::FWD_IDEX;
    end

    // CTRL B 
    always_comb begin
        if(exme_regwrite && (exme_rd != 5'd0) && (exme_rd == idex_rs2))
            s_ex_fwdB_sel = enum_defines_pkg::FWD_EXME;
        else if (mewb_regwrite && (mewb_rd != 5'd0) && (mewb_rd == idex_rs2))
            s_ex_fwdB_sel = enum_defines_pkg::FWD_MEWB;
        else
            s_ex_fwdB_sel = enum_defines_pkg::FWD_IDEX;
    end

    // alu_src1_sel (mux)
    always_comb begin
        unique case (idex_alu_src1_sel)
            enum_defines_pkg::ALU1_REG:     s_ex_alu_src1 = s_ex_fwdA;
            enum_defines_pkg::ALU1_ZERO:    s_ex_alu_src1 = 32'd0;
            enum_defines_pkg::ALU1_PC:      s_ex_alu_src1 = idex_pc;
        endcase
    end
    // CTRL A s_ex_fwdA (mux)
    always_comb begin 
        unique case(s_ex_fwdA_sel)
            enum_defines_pkg::FWD_IDEX: s_ex_fwdA = idex_reg1; 
            enum_defines_pkg::FWD_MEWB: s_ex_fwdA = mewb_alu_result; 
            enum_defines_pkg::FWD_EXME: s_ex_fwdA = exme_alu_result;
        endcase
    end

    // CTRL B s_ex_fwdA (mux)
    always_comb begin 
        unique case(s_ex_fwdB_sel)
            enum_defines_pkg::FWD_IDEX: s_ex_fwdB = idex_reg2; 
            enum_defines_pkg::FWD_MEWB: s_ex_fwdB = mewb_alu_result; 
            enum_defines_pkg::FWD_EXME: s_ex_fwdB = exme_alu_result;
        endcase
    end

    // alusrc2 mux
    always_comb begin
        unique case (idex_alu_src2_sel)
            enum_defines_pkg::ALU2_REG: alu_in2 = s_ex_fwdB;
            enum_defines_pkg::ALU2_IMM: alu_in2 = idex_immed;
            default:                    alu_in2 = 32'd0; 
        endcase
    end

    // branch sel
    always_comb begin
        unique case (idex_branch_sel)
            enum_defines_pkg::BRADDR_ALU: s_ex_target_address = alu_result;
            enum_defines_pkg::BRADDR_ADDR: s_ex_target_address = idex_pc + idex_immed;
        endcase
    end

    // ALU
    logic [4:0] s_ex_alu_src2_slice40;
    assign s_ex_alu_src2_slice40 = alu_in2[4:0];
    assign s_ex_alu_zero = (alu_result == 0) ? 1'b1 : 1'b0; 
    always_comb begin
        unique case (idex_alu_op)
            enum_defines_pkg::ALU_NOP:  alu_result = 32'd0; 
            enum_defines_pkg::ALU_ADD:  alu_result = s_ex_alu_src1 + alu_in2; 
            enum_defines_pkg::ALU_AND:  alu_result = s_ex_alu_src1 & alu_in2;
            enum_defines_pkg::ALU_OR:   alu_result = s_ex_alu_src1 | alu_in2;
            enum_defines_pkg::ALU_XOR:  alu_result = s_ex_alu_src1 ^ alu_in2; 
            enum_defines_pkg::ALU_SUB:  alu_result = s_ex_alu_src1 - alu_in2;
            enum_defines_pkg::ALU_SLT:  alu_result = ($signed(s_ex_alu_src1) < $signed(alu_in2)) ? 32'd1 : 32'd0;
            enum_defines_pkg::ALU_SRL:  alu_result = s_ex_alu_src1 >> s_ex_alu_src2_slice40;
            enum_defines_pkg::ALU_SRA:  alu_result = $signed(s_ex_alu_src1) >>> s_ex_alu_src2_slice40;
            enum_defines_pkg::ALU_SLL:  alu_result = s_ex_alu_src1 << s_ex_alu_src2_slice40;
            enum_defines_pkg::ALU_SLTU: alu_result = (s_ex_alu_src1 < alu_in2) ? 1 : 0;
            default:                    alu_result = 32'd0; 
        endcase
    end

    // This package defines the instr_op_t enum and the get_instr_string function
    // import instr_strings_pkg::*;

    // register pc and instr (to pass to next stage)
    always_ff @(posedge clk) begin
        if (reset || s_flush_pipeline) begin
            exme_pc             <= 32'd0;
            exme_instr          <= 32'd0;
            exme_alu_result     <= 32'd0; 
            exme_rd             <= 5'b0; 
            exme_regwrite       <= 1'b0; 
            exme_target_address <= 32'd0;
            exme_rfwt_sel       <= enum_defines_pkg::RFWT_ALU;
            exme_alu_zero       <= 1'b0;
            exme_branch_op      <= enum_defines_pkg::BRANCHOP_FALSE;
        end else begin
            exme_pc             <= idex_pc;
            exme_instr          <= idex_instr;
            exme_alu_result     <= alu_result; 
            exme_regwrite       <= idex_regwrite; 
            exme_rd             <= idex_rd; 
            exme_target_address <= s_ex_target_address;
            exme_rfwt_sel       <= idex_rfwt_sel;
            exme_alu_zero       <= s_ex_alu_zero;
            exme_branch_op      <= idex_branch_op;
        end
    end


    // print out the pc and instruction at the execute stage (and reg1, reg2, and immed)
    //always_ff @(posedge clk) begin
    //    if (!reset) begin
    //        $display("(%0d) Execute Stage: PC = %h, Instruction = %h, Reg1 = %h, Reg2 = %h, Immediate = %h, Instruction String = %s", 
    //                 $time, idex_pc, idex_instr, idex_reg1, idex_reg2, idex_immed, get_instr_string(idex_instr_str));
    //    end
    //end


endmodule
