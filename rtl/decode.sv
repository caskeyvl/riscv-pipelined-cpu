/**
    * decode.sv
    * 
    * This module represents the decode stage of a pipelined processor.
    * It decodes the instruction, reads from the register file, extracts immediate values,
    * and passes necessary information to the next stage
    *
    * For Phase 3, it also determines the instruction type as an enum for printing.
    */
module decode (
    input logic clk,
    input logic reset,


    // from previous stage
    input logic [31:0]  ifid_pc,
    input logic [31:0]  ifid_instr,

    // write back signals
    input logic         wb_regwrite,                             // write enable signal
    input logic [4:0]   wb_rd,                                   // destination register address
    input logic [31:0]  wb_writedata,                            // data to write back
    input logic         s_flush_pipeline,


    // to next stage

    // pass out the pc and instruction (registered)
    output logic [31:0]     idex_pc,
    output logic [31:0]     idex_instr,

    // register outputs and immediate values 
    output logic [31:0]     idex_reg1,                          // value read from rs1
    output logic [31:0]     idex_reg2,                          // value read from rs2
    output logic [31:0]     idex_immed,                         // immediate value extracted from instruction

    // phase 4 outputs 
    output enum_defines_pkg::alu_op_t idex_alu_op,              // selects what operation ALU should perform
    output enum_defines_pkg::alu_src2_sel_t idex_alu_src2_sel,  // selects what the ALU input should be
    output logic idex_regwrite,                                 // set to 1 for instructions that write to the regfile
    output logic [4:0]      idex_rd,                            // destination register
    // phase 5 outputs
    output logic [4:0]      idex_rs1,
    output logic [4:0]      idex_rs2,

    output enum_defines_pkg::branch_sel_t   idex_branch_sel,
    output enum_defines_pkg::rfwt_sel_t     idex_rfwt_sel,
    output enum_defines_pkg::branch_op_t    idex_branch_op,
    output enum_defines_pkg::alu_src1_sel_t idex_alu_src1_sel

    // Phase 3: just pass the string of the op (as an enum) to the next stage for printing
       // e.g., OP_ADD, OP_SUB, etc.  (which translate to "add", "sub", etc. for printing
       //       using the get_instr_string function in instr_strings_pkg)
    // Phase 4 control signals will be :  aluop, alusrc2, regwrite, halt
    // output instr_strings_pkg::instr_op_t idex_instr_str
    );

    // This package defines the instr_op_t enum and the get_instr_string function
    import instr_strings_pkg::*;


    logic [6:0]                         s_id_opc;
    logic [4:0]                         s_id_rd;
    logic [2:0]                         s_id_fun3;
    logic [4:0]                         s_id_rs1;
    logic [4:0]                         s_id_rs2;
    logic [6:0]                         s_id_fun7;
    logic [31:0]                        s_id_immedi;
    logic [31:0]                        s_id_immedb;
    logic [31:0]                        s_id_immeds;
    logic [31:0]                        s_id_immedj;
    logic [31:0]                        s_id_immedu;
    logic [31:0]                        s_id_immed;
    logic                               s_id_regwrite;
    enum_defines_pkg::alu_op_t          s_id_alu_op;
    enum_defines_pkg::alu_src1_sel_t    s_id_alu_src1_sel;
    enum_defines_pkg::alu_src2_sel_t    s_id_alu_src2_sel;
    enum_defines_pkg::branch_sel_t      s_id_branch_sel;
    enum_defines_pkg::branch_op_t       s_id_branch_op;
    enum_defines_pkg::rfwt_sel_t        s_id_rfwt_sel;
    
    // New signals for Phase 3: register file outputs (the data read from rs1 and rs2)
    // (hint: you'll then need to assign these to the outputs in an always_ff block)
    logic [31:0] s_id_reg1;
    logic [31:0] s_id_reg2;    


    // instantiate the register file
    regfile regfile_inst (
        .clk(clk),
        .reset(reset),
        .we(wb_regwrite),
        .w_addr(wb_rd),
        .w_data(wb_writedata),
        .r_addr1(s_id_rs1),
        .r_addr2(s_id_rs2),
        .r_data1(s_id_reg1),
        .r_data2(s_id_reg2)
    );


    typedef enum  logic [6:0] {
        R_TYPE=7'b0110011, 
        I_TYPE_ALU=7'b0010011, 
        I_TYPE_LOAD=7'b0000011, 
        I_TYPE_ECALL=7'b1110011,
        I_TYPE_JUMP=7'b1100111, 
        S_TYPE=7'b0100011,
        B_TYPE=7'b1100011,
        J_TYPE=7'b1101111,
        U_TYPE_LUI=7'b0110111,
        U_TYPE_AUIPC=7'b0010111} opcodes_t;

    // to use this enum in a case statement, convert the logic vector (s_id_opc) to an opcode type
    // you'll assign s_id_opc below based on s_id_instr
    opcodes_t opc;

    instr_op_t instr_string; // note updated type for Phase 3

    /* -- Slice instruction bits for decoding ---------- */
    assign s_id_opc 	= ifid_instr[6:0];
    assign s_id_fun3 	= ifid_instr[14:12];
    assign s_id_fun7 	= ifid_instr[31:25]; 
    assign s_id_rd 	    = ifid_instr[11:7];
    assign s_id_rs1 	= ifid_instr[19:15]; 
    assign s_id_rs2 	= ifid_instr[24:20]; 

    /* -- Immediate assignments ------------------------- */
    assign s_id_immedi 	= {{20{ifid_instr[31]}}, ifid_instr[31:20]};
    assign s_id_immedb  = {{
        19{ifid_instr[31]}}, 
	    ifid_instr[31],
	    ifid_instr[7], 
	    ifid_instr[30:25], 
	    ifid_instr[11:8],
	    1'b0 
    };
    assign s_id_immeds 	= {{ 
	    20{ifid_instr[31]}},
	    ifid_instr[31:25],
	    ifid_instr[11:7]
    };
    assign s_id_immedj 	= {{
	    11{ifid_instr[31]}},
	    ifid_instr[31],
	    ifid_instr[19:12],
	    ifid_instr[20],
	    ifid_instr[30:21],
	    1'b0 
    };
    assign s_id_immedu 	= { ifid_instr[31:12], 12'b0 };
    
    // ECALL slice
    logic [11:0] s_id_funct12slice;
    assign s_id_funct12slice = ifid_instr[31:20];

    // SRAI shift amount
    logic [4:0] s_id_shamt;
    assign s_id_shamt = ifid_instr [24:20]; 


    // Decode instructions
    always_comb begin
        // Defaults
        instr_string = OP_UNKNOWN;
        s_id_immed   = 32'sd0; 
        
        // phase 4 defaults
        s_id_alu_op         = enum_defines_pkg::ALU_NOP;
        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
        s_id_regwrite       = 1'b0; 

        // phase 6 default
        s_id_alu_src1_sel   = enum_defines_pkg::ALU1_REG;
        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU;
        s_id_branch_sel     = enum_defines_pkg::BRADDR_ALU;
        s_id_branch_op      = enum_defines_pkg::BRANCHOP_FALSE;

        // assign opc
        opc = opcodes_t'(s_id_opc); 

	    unique case (opc)

	        R_TYPE: begin
	            s_id_immed = 32'sd0;
	            unique case (s_id_fun3)
                    3'b000: begin 
                        if (s_id_fun7 == 7'b0100000) begin
                            instr_string = OP_SUB; 
                            s_id_alu_op = enum_defines_pkg::ALU_SUB;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                            s_id_regwrite = 1'b1;
                        end else begin
                            instr_string = OP_ADD;
                            s_id_alu_op = enum_defines_pkg::ALU_ADD;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG; 
                            s_id_regwrite = 1'b1; 
                        end
                    end
                    3'b101: begin 
                        if (s_id_fun7 == 7'b0100000) begin
                            instr_string = OP_SRA; 
                            s_id_alu_op = enum_defines_pkg::ALU_SRA;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                            s_id_regwrite = 1'b1; 
                        end else begin 
                            instr_string = OP_SRL;
                            s_id_alu_op = enum_defines_pkg::ALU_SRL;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                            s_id_regwrite = 1'b1; 
                        end
                    end
                    3'b100: begin 
                        instr_string = OP_XOR;
                        s_id_alu_op = enum_defines_pkg::ALU_XOR;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite = 1'b1; 
                    end
	        	    3'b110: begin 
                        instr_string = OP_OR;
                        s_id_alu_op = enum_defines_pkg::ALU_OR;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite = 1'b1; 
                    end
	        	    3'b111: begin 
                        instr_string = OP_AND; 
                        s_id_alu_op = enum_defines_pkg::ALU_AND;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite = 1'b1; 
                    end
                    3'b001: begin
                        instr_string = OP_SLL; 
                        s_id_alu_op = enum_defines_pkg::ALU_SLL;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite = 1'b1; 
                    end
                    3'b010: begin
                        instr_string = OP_SLT;
                        s_id_alu_op = enum_defines_pkg::ALU_SLT;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite = 1'b1; 
                    end
                    3'b011: begin
                        instr_string = OP_SLTU; 
                        s_id_alu_op = enum_defines_pkg::ALU_SLTU;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite = 1'b1; 
                    end
	    	        default: instr_string = OP_UNKNOWN; 
	            endcase
            end
            I_TYPE_ALU: begin
                s_id_immed = s_id_immedi; 
                unique case (s_id_fun3)
                    3'b000: begin
                        instr_string = OP_ADDI;
                        s_id_alu_op = enum_defines_pkg::ALU_ADD;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                        s_id_regwrite = 1'b1; 
                    end
                    3'b100: begin
                        instr_string = OP_XORI;
                        s_id_alu_op = enum_defines_pkg::ALU_XOR;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                        s_id_regwrite = 1'b1; 
                    end
                    3'b110: begin
                        instr_string = OP_ORI; 
                        s_id_alu_op = enum_defines_pkg::ALU_OR;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                        s_id_regwrite = 1'b1; 
                    end
                    3'b111: begin
                        instr_string = OP_ANDI;
                        s_id_alu_op = enum_defines_pkg::ALU_AND;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                        s_id_regwrite = 1'b1; 
                    end
                    3'b010: begin
                        instr_string = OP_SLTI;
                        s_id_alu_op = enum_defines_pkg::ALU_SLT;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                        s_id_regwrite = 1'b1; 
                    end
                    3'b011: begin
                        instr_string = OP_SLTIU;
                        s_id_alu_op = enum_defines_pkg::ALU_SLTU;
                        s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                        s_id_regwrite = 1'b1; 
                    end
                    3'b001: begin 
                        s_id_immed   = {{27{1'b0}}, s_id_shamt};
                        if (s_id_fun7 == 7'b0000000) begin 
                            instr_string = OP_SLLI;
                            s_id_alu_op = enum_defines_pkg::ALU_SLL;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                            s_id_regwrite = 1'b1; 
                        end else begin
                            instr_string = OP_UNKNOWN; 
                        end
                    end
	    	        3'b101: begin 
                        s_id_immed = {{27{1'b0}}, s_id_shamt};
                        if (s_id_fun7 == 7'b0100000) begin
                            instr_string = OP_SRAI;
                            s_id_alu_op = enum_defines_pkg::ALU_SRA;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                            s_id_regwrite = 1'b1; 
                        end else if (s_id_fun7 == 7'b0000000) begin
                            instr_string = OP_SRLI; 
                            s_id_alu_op = enum_defines_pkg::ALU_SRL;
                            s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM; 
                            s_id_regwrite = 1'b1; 
                        end else instr_string = OP_UNKNOWN; 
	    	        end
	    	        default: instr_string = OP_UNKNOWN;
                endcase
	        end

	        I_TYPE_LOAD: begin
	    	    s_id_immed = s_id_immedi;
	    	    unique case (s_id_fun3)
	    	       3'b000: instr_string = OP_LB; 
	    	       3'b001: instr_string = OP_LH; 
	    	       3'b010: instr_string = OP_LW; 
	    	       3'b100: instr_string = OP_LBU;
	    	       3'b101: instr_string = OP_LHU;
	    	       default: instr_string = OP_UNKNOWN;
                endcase
            end

	        S_TYPE: begin
	    	    s_id_immed = s_id_immeds;
	    	    unique case (s_id_fun3)
	    	        3'b000: instr_string = OP_SB;
	    	        3'b001: instr_string = OP_SH;
	    	        3'b010: instr_string = OP_SW;
	    	        default: instr_string = OP_UNKNOWN;
	        	endcase
        	end

	        B_TYPE: begin
	    	    s_id_immed = s_id_immedb; 
	    	    unique case (s_id_fun3)
                    3'b000: begin
                        instr_string        = OP_BEQ;
                        s_id_alu_op         = enum_defines_pkg::ALU_SUB; 
                        s_id_branch_sel     = enum_defines_pkg::BRADDR_ADDR; 
                        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU; 
                        s_id_branch_op      = enum_defines_pkg::BRANCHOP_COND_TRUE;
                        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite       = 1'b0; 
                    end
                    3'b001: begin 
                        instr_string        = OP_BNE; 
                        s_id_alu_op         = enum_defines_pkg::ALU_SUB; 
                        s_id_branch_sel     = enum_defines_pkg::BRADDR_ADDR; 
                        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU; 
                        s_id_branch_op      = enum_defines_pkg::BRANCHOP_COND_FALSE;
                        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite       = 1'b0; 
                    end
                    3'b100: begin
                        instr_string        = OP_BLT;
                        s_id_alu_op         = enum_defines_pkg::ALU_SLT; 
                        s_id_branch_sel     = enum_defines_pkg::BRADDR_ADDR; 
                        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU; 
                        s_id_branch_op      = enum_defines_pkg::BRANCHOP_COND_FALSE;
                        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite       = 1'b0; 
                    end
                    3'b101: begin
                        instr_string        = OP_BGE; 
                        s_id_alu_op         = enum_defines_pkg::ALU_SLT; 
                        s_id_branch_sel     = enum_defines_pkg::BRADDR_ADDR; 
                        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU; 
                        s_id_branch_op      = enum_defines_pkg::BRANCHOP_COND_TRUE;
                        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite       = 1'b0; 
                    end
                    3'b110: begin
                        instr_string        = OP_BLTU; 
                        s_id_alu_op         = enum_defines_pkg::ALU_SLTU; 
                        s_id_branch_sel     = enum_defines_pkg::BRADDR_ADDR; 
                        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU; 
                        s_id_branch_op      = enum_defines_pkg::BRANCHOP_COND_FALSE;
                        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite       = 1'b0; 
                    end
                    3'b111: begin
                        instr_string        = OP_BGEU; 
                        s_id_alu_op         = enum_defines_pkg::ALU_SLTU; 
                        s_id_branch_sel     = enum_defines_pkg::BRADDR_ADDR; 
                        s_id_rfwt_sel       = enum_defines_pkg::RFWT_ALU; 
                        s_id_branch_op      = enum_defines_pkg::BRANCHOP_COND_TRUE;
                        s_id_alu_src2_sel   = enum_defines_pkg::ALU2_REG;
                        s_id_regwrite       = 1'b0; 
                    end
	    	        default: instr_string = OP_UNKNOWN;
	        	endcase
	        end

	        J_TYPE: begin
	    	    s_id_immed      = s_id_immedj;
	    	    instr_string    = OP_JAL;
                s_id_branch_op  = enum_defines_pkg::BRANCHOP_TRUE;
                s_id_branch_sel = enum_defines_pkg::BRADDR_ADDR;
                s_id_rfwt_sel   = enum_defines_pkg::RFWT_PC;
                s_id_regwrite   = 1'b1;
	        end

	        I_TYPE_JUMP: begin
	    	    s_id_immed = s_id_immedi;
                if (s_id_fun3 == 3'b000) begin
                    instr_string        = OP_JALR;
                    s_id_branch_op      = enum_defines_pkg::BRANCHOP_TRUE;
                    s_id_branch_sel     = enum_defines_pkg::BRADDR_ALU;
                    s_id_rfwt_sel       = enum_defines_pkg::RFWT_PC;
                    s_id_alu_op         = enum_defines_pkg::ALU_ADD;
                    s_id_alu_src2_sel   = enum_defines_pkg::ALU2_IMM;
                    s_id_regwrite       = 1'b1;
                end else instr_string = OP_UNKNOWN; 
            end
	        
	        U_TYPE_LUI: begin
	    	    instr_string = OP_LUI;
	    	    s_id_immed = s_id_immedu;
                s_id_alu_op = enum_defines_pkg::ALU_ADD;
                s_id_alu_src1_sel = enum_defines_pkg::ALU1_ZERO;
                s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM;
                s_id_regwrite = 1'b1;
	        end

	        U_TYPE_AUIPC: begin
	    	    instr_string = OP_AUIPC;
	    	    s_id_immed = s_id_immedu;
                s_id_alu_op = enum_defines_pkg::ALU_ADD;
                s_id_alu_src1_sel = enum_defines_pkg::ALU1_PC;
                s_id_alu_src2_sel = enum_defines_pkg::ALU2_IMM;
                s_id_regwrite = 1'b1;
	        end

	        I_TYPE_ECALL: begin
	    	    s_id_immed = s_id_immedi;
	    	    if (s_id_fun3 == 3'b000) begin
	    	        unique case (s_id_funct12slice)
	    	            12'b000000000000: instr_string = OP_ECALL; 
	    		        12'b000000000001: instr_string = OP_EBREAK;
	    		        default: instr_string = OP_UNKNOWN;
	    	        endcase
	            end else begin
	    	        instr_string = OP_UNKNOWN;
	            end
	        end

            default: begin
                instr_string = OP_UNKNOWN;
                s_id_immed = 32'sd0;
            end
        endcase
        
        // disable regwrite if rd = x0 
        if (s_id_rd == 5'd0) s_id_regwrite = 1'b0; 
    end

    // Register outputs for next stage
    always_ff @(posedge clk) begin
        if (reset || s_flush_pipeline) begin
            idex_pc             <= 32'b0;
            idex_instr          <= 32'h00000013;        // no-op
            idex_reg1           <= 32'b0;
            idex_reg2           <= 32'b0;
            idex_immed          <= 32'b0;
            idex_alu_op         <= enum_defines_pkg::ALU_NOP;
            idex_alu_src1_sel   <= enum_defines_pkg::ALU1_REG; 
            idex_alu_src2_sel   <= enum_defines_pkg::ALU2_REG; 
            idex_regwrite       <= 1'b0; 
            idex_rd             <= 5'd0; 
            idex_rs1            <= 5'd0;
            idex_rs2            <= 5'd0;
            idex_branch_sel     <= enum_defines_pkg::BRADDR_ALU;
            idex_branch_op      <= enum_defines_pkg::BRANCHOP_FALSE;
            idex_rfwt_sel       <= enum_defines_pkg::RFWT_ALU;
            //idex_instr_str  <= OP_UNKNOWN; 
        end else begin
            idex_pc             <= ifid_pc; 
            idex_instr          <= ifid_instr; 
            idex_reg1           <= s_id_reg1; 
            idex_reg2           <= s_id_reg2; 
            idex_immed          <= s_id_immed; 
            idex_alu_op         <= s_id_alu_op;
            idex_alu_src1_sel   <= s_id_alu_src1_sel; 
            idex_alu_src2_sel   <= s_id_alu_src2_sel; 
            idex_regwrite       <= s_id_regwrite; 
            idex_rd             <= s_id_rd; 
            idex_rs1            <= s_id_rs1;
            idex_rs2            <= s_id_rs2;
            idex_branch_sel     <= s_id_branch_sel;
            idex_branch_op      <= s_id_branch_op;
            idex_rfwt_sel       <= s_id_rfwt_sel;
            //idex_instr_str  <= instr_string; 
        end
    end




/***** END YOUR CODE ******/

    // PROVIDED FOR PHASE 3 
    // Prints out the decoded instruction in human-readable format
    always_ff @(posedge reset or posedge clk ) begin : PrintDecodedInstructions
        if (reset) begin
            // Do nothing on reset
        end else begin
            // For R_TYPE 
            // pc=0x0000, instr=0x12345678: add x1, x2, x3  (where those correspond to rd, rs1, rs2) 
            // For I_TYPE_ALU 
            // pc=0x0000, instr=0x12345678: addi x1, x2, 13  (where those correspond to rd, rs1, imm in decimal)
            // Note: %0d prints signed decimal with zero padding. 
            case(opc) 
                R_TYPE:     $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (R-type):  %s x%0d, x%0d, x%0d", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_rs1, s_id_rs2);
                I_TYPE_ALU: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (I-type ALU):  %s x%0d, x%0d, %0d", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_rs1, s_id_immed);
                I_TYPE_LOAD: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (I-type LOAD):  %s x%0d, %0d(x%0d)", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_immed, s_id_rs1);
                I_TYPE_JUMP: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (I-type JUMP):  %s x%0d, x%0d, 0x%0h", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_rs1, s_id_immed);
                I_TYPE_ECALL: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (I-type ECALL/EBREAK):  %s", $time, ifid_pc, ifid_instr, get_instr_string(instr_string));
                S_TYPE: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (S-type):  %s x%0d, %0d(x%0d)", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rs2, s_id_immed,s_id_rs1);
                B_TYPE: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (B-type):  %s x%0d, x%0d, 0x%0h", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rs1, s_id_rs2, s_id_immed);
                J_TYPE: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (J-type):  %s x%0d, %0h", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_immed);
                U_TYPE_LUI: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (U-type LUI):  %s x%0d, 0x%0h", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_immed);
                U_TYPE_AUIPC: $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (U-type AUIPC):  %s x%0d, 0x%0h", $time, ifid_pc, ifid_instr, get_instr_string(instr_string), s_id_rd, s_id_immed);
                default:    $display("(%0d) Decode stage: pc=0x%h, instr=0x%h (other)", $time, ifid_pc, ifid_instr); 
            endcase
        end 
    end


endmodule

