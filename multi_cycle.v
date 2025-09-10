
module MulticycleMIPS (
    input wire clk,
    input wire reset
);



    wire [31:0] PC, IR, MDR, A, B, ALUOut, HI_LO_out;
    wire [31:0] alu_result, data_mem_out, instr_mem_out;
    wire [31:0] sign_ext_imm, shifted_imm;
    wire [31:0] reg_read_data1, reg_read_data2, reg_write_data;
    wire [4:0] reg_write_addr;

    wire alu_zero;



    wire ir_write, reg_write, fp_reg_write;
    wire mem_read, mem_write, alu_src_a;
    wire exception , invalid_instr;
    wire [1:0] alu_src_b, reg_dst, mem_to_reg, pc_src, fp_alu_op;
    wire [2:0] alu_op;
    wire maso_enable;

    wire pc_write_control;
    wire branch;



    wire Zero;


    wire pc_write_enable;

    wire [31:0] pc_next;


    wire [5:0] opcode, funct;
    assign opcode = IR[31:26];
    assign funct  = IR[5:0];
    wire [4:0] rs = IR[25:21], rt = IR[20:16], rd = IR[15:11], shamt = IR[10:6];
    wire [4:0] fmt  = IR[25:21];








    reg [31:0] PC_reg;
    always @(posedge clk or posedge reset)
        if (reset)
            PC_reg <= 32'b0;
        else if (pc_write_enable)
            PC_reg <= pc_next;
    assign PC = PC_reg;

    reg [31:0] IR_reg;
    always @(posedge clk)
        if (ir_write) IR_reg <= instr_mem_out;
    assign IR = IR_reg;

    reg [31:0] A_reg, B_reg;
    always @(posedge clk) begin
        A_reg <= reg_read_data1;
        B_reg <= reg_read_data2;
    end
    assign A = A_reg;
    assign B = B_reg;

    reg [31:0] ALUOut_reg;
    always @(posedge clk) ALUOut_reg <= alu_result;
    assign ALUOut = ALUOut_reg;

    reg [31:0] MDR_reg;
    always @(posedge clk)
        if (mem_read) MDR_reg <= data_mem_out;
    assign MDR = MDR_reg;



    InstructionMemory instr_mem (
        .clk(clk),
        .Address(PC),
        .Instruction(instr_mem_out),
        .InvalidAddressError(invalid_instr)
    );



    SignExtend sign_ext (
        .Input16(IR[15:0]),
        .Output32(sign_ext_imm)
    );

    ShiftLeft2 shifter (
        .Input(sign_ext_imm),
        .Output(shifted_imm)
    );



    RegisterFile reg_file (
        .Clk(clk),
        .RegWrite(reg_write),
        .ReadReg1(rs),
        .ReadReg2(rt),
        .WriteReg(reg_write_addr),
        .WriteData(reg_write_data),
        .ReadData1(reg_read_data1),
        .ReadData2(reg_read_data2)
    );



    wire [31:0] alu_in_a, alu_in_b;
    MUX_32bit_2to1 alu_src_a_mux (
        .Enable(1'b1),
        .In0(PC),
        .In1(A),
        .Sel(alu_src_a),
        .Out(alu_in_a)
    );

    MUX_32bit_4to1 alu_src_b_mux (
        .Enable(1'b1),
        .In0(B),
        .In1(32'd4),
        .In2(sign_ext_imm),
        .In3(shifted_imm),
        .Sel(alu_src_b),
        .Out(alu_in_b)
    );

    wire alu_overflow;

    ALU alu (
        .A(alu_in_a),
        .B(alu_in_b),
        .ALUOp(alu_op),
        .Result(alu_result),
        .Zero(alu_zero),
        .Overflow(alu_overflow)
    );

    assign Zero = alu_zero;



    DataMemory data_mem (
        .Clk(clk),
        .MemRead(mem_read),
        .MemWrite(mem_write),
        .Address(ALUOut),
        .WriteData(B),
        .ReadData(data_mem_out)
    );



    wire [31:0] fp_out;

    wire [3:0] fp_src_reg2 = IR[19:16];

    wire [3:0] fp_src_reg1 = IR[14:11];

    wire [3:0] fp_dst_reg  = IR[9:6];


    floating_point_unit fpu (
        .clk(clk),
        .reset(reset),
        .fp_reg_write(fp_reg_write),
        .fp_alu_op(fp_alu_op),
        .fp_src_reg1(fp_src_reg1),
        .fp_src_reg2(fp_src_reg2),
        .fp_dst_reg(fp_dst_reg),
        .fp_result_out(fp_out)
    );



    reg [63:0] HI_LO;
    reg [1:0] maso_step;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            HI_LO <= 64'b0;
            maso_step <= 2'b00;
        end else if (maso_enable) begin
            case (maso_step)
                2'b00: begin HI_LO <= A * B; maso_step <= 2'b01; end
                2'b01: begin HI_LO[31:0] <= HI_LO[63:32] & HI_LO[31:0]; maso_step <= 2'b10; end
                2'b10: begin HI_LO[31:0] <= HI_LO[31:0] << shamt; maso_step <= 2'b11; end
                2'b11: begin HI_LO[31:0] <= HI_LO[31:0] | A; maso_step <= 2'b00; end
            endcase
        end else begin
            maso_step <= 2'b00;
        end
    end
    assign HI_LO_out = HI_LO[31:0];



    control_unit control (
        .clk(clk),
        .reset(reset),
        .opcode(opcode),
        .funct(funct),
        .exception(exception),
        .alu_op(alu_op),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .reg_write(reg_write),
        .fp_reg_write(fp_reg_write),
        .ir_write(ir_write),
        .pc_write(pc_write_control),
        .alu_src_b(alu_src_b),
        .alu_src_a(alu_src_a),
        .reg_dst(reg_dst),
        .mem_to_reg(mem_to_reg),
        .pc_src(pc_src),
        .fp_alu_op(fp_alu_op),
        .maso_enable(maso_enable),
        .branch(branch),
        .fmt(fmt),
        .state_out()
    );
    assign pc_write_enable = (branch & Zero) | pc_write_control;


    wire [31:0] EPC, Cause;
    exception_handler exception_unit (
        .clk(clk),
        .reset(reset),
        .overflow(alu_overflow),
        .invalid_instr(invalid_instr),
        .current_PC(PC),
        .EPC(EPC),
        .Cause(Cause),
        .exception(exception)
    );



    MUX_32bit_4to1 write_data_mux (
        .Enable(1'b1),
        .In0(ALUOut),
        .In1(MDR),
        .In2(HI_LO_out),
        .In3(32'b0),
        .Sel(mem_to_reg),
        .Out(reg_write_data)
    );

    assign reg_write_addr = (reg_dst == 2'b00) ? rt :
                            (reg_dst == 2'b01) ? rd :
                            5'd0;

    MUX_32bit_4to1 pc_src_mux (
        .Enable(1'b1),
        .In0(alu_result),
        .In1(ALUOut),
        .In2({PC[31:28], IR[25:0], 2'b00}),
        .In3(32'h80000180),
        .Sel(pc_src),
        .Out(pc_next)
    );

endmodule




module InstructionMemory (
    input  wire       clk,
    input  wire [31:0] Address,
    output reg  [31:0] Instruction,
    output reg        InvalidAddressError
);
    (* keep *) reg [31:0] Mem[0:1023];

    always @(*) begin
        if (Address[31:2] > 1023 | Address == 32'hFFFFFFFF) begin
            Instruction          <= 32'h00000000;
            InvalidAddressError  <= 1;
        end else begin
            Instruction          <= Mem[Address[31:2]];
            InvalidAddressError  <= 0;
        end
    end


endmodule



module DataMemory (
    input       Clk,
    input       MemRead,
    input       MemWrite,
    input  [31:0] Address,
    input  [31:0] WriteData,
    output reg [31:0] ReadData
);
    (* keep *) reg [31:0] Mem[0:255];

    always @(*) begin
        if (MemRead && Address[31:2] <= 255)
            ReadData = Mem[Address[31:2]];
        else
            ReadData = 32'b0;
    end

    always @(posedge Clk) begin
        if (MemWrite && Address[31:2] <= 255)
            Mem[Address[31:2]] <= WriteData;
    end


endmodule



module ALU (
    input  wire [31:0] A,
    input  wire [31:0] B,
    input  wire [2:0]  ALUOp,
    output reg  [31:0] Result,
    output wire        Zero,
    output reg         Overflow
);


    assign Zero = (Result == 32'b0);


    reg [31:0] add_sub_res;



    always @(*) begin

        Overflow    = 1'b0;
        add_sub_res = 32'b0;
        Result      = 32'b0;

        case (ALUOp)



            3'b000: begin

                add_sub_res = A + B;
                Result      = add_sub_res;






                Overflow = ( A[31] & B[31] & ~add_sub_res[31] ) |
                           ( ~A[31] & ~B[31] &  add_sub_res[31] );
            end




            3'b001: begin

                add_sub_res = A - B;
                Result      = add_sub_res;








                Overflow = ( ~A[31] &  B[31] &  add_sub_res[31] ) |
                           (  A[31] & ~B[31] & ~add_sub_res[31] );
            end




            3'b010: begin
                Result   = A & B;
                Overflow = 1'b0;
            end

            3'b011: begin
                Result   = A | B;
                Overflow = 1'b0;
            end

            3'b100: begin
                Result   = ~(A | B);
                Overflow = 1'b0;
            end

            3'b101: begin


                Result   = ($signed(A) < $signed(B)) ? 32'd1 : 32'd0;
                Overflow = 1'b0;
            end




            default: begin
                Result   = 32'b0;
                Overflow = 1'b0;
            end
        endcase
    end

endmodule



module fp_alu (
    input  [31:0] float_operand_a,
    input  [31:0] float_operand_b,
    input  [1:0]  operation_code,
    output reg [31:0] result
);


    wire sign_a         = float_operand_a[31];
    wire sign_b         = float_operand_b[31];
    wire [7:0] exponent_a = float_operand_a[30:23];
    wire [7:0] exponent_b = float_operand_b[30:23];
    wire [23:0] mantissa_a = {1'b1, float_operand_a[22:0]};
    wire [23:0] mantissa_b = {1'b1, float_operand_b[22:0]};


    wire [47:0] mantissa_product = mantissa_a * mantissa_b;
    wire multiplication_sign = sign_a ^ sign_b;
    wire [7:0] multiplication_exponent = exponent_a + exponent_b - 8'd127;


    reg result_sign;
    reg [7:0] result_exponent;
    reg [23:0] result_mantissa;

    reg adjusted_sign_b;
    reg [23:0] aligned_mantissa_a, aligned_mantissa_b;
    reg [7:0] common_exponent;
    reg [24:0] mantissa_sum;

    always @(*) begin
        case (operation_code)

            2'b00, 2'b01: begin
                adjusted_sign_b = (operation_code == 2'b01) ? ~sign_b : sign_b;


                if (exponent_a > exponent_b) begin
                    common_exponent    = exponent_a;
                    aligned_mantissa_a = mantissa_a;
                    aligned_mantissa_b = mantissa_b >> (exponent_a - exponent_b);
                end else begin
                    common_exponent    = exponent_b;
                    aligned_mantissa_a = mantissa_a >> (exponent_b - exponent_a);
                    aligned_mantissa_b = mantissa_b;
                end


                if (sign_a == adjusted_sign_b) begin
                    mantissa_sum = aligned_mantissa_a + aligned_mantissa_b;
                    result_sign = sign_a;
                end else begin
                    if (aligned_mantissa_a >= aligned_mantissa_b) begin
                        mantissa_sum = aligned_mantissa_a - aligned_mantissa_b;
                        result_sign = sign_a;
                    end else begin
                        mantissa_sum = aligned_mantissa_b - aligned_mantissa_a;
                        result_sign = adjusted_sign_b;
                    end
                end



                if (mantissa_sum[24]) begin

                    result_exponent = common_exponent + 1;
                    result_mantissa = mantissa_sum[24:1];
                end else begin

                    result_exponent = common_exponent;
                    result_mantissa = mantissa_sum[23:0];

                    while (result_mantissa[23] == 0 && result_exponent > 0) begin
                        result_mantissa = result_mantissa << 1;
                        result_exponent = result_exponent - 1;
                    end
                end


                result = { result_sign, result_exponent, result_mantissa[22:0] };

            end


            2'b10: begin
                result_sign = multiplication_sign;
                result_exponent = multiplication_exponent + (mantissa_product[47] ? 1 : 0);
                result_mantissa = mantissa_product[47] ? mantissa_product[46:24] : mantissa_product[45:23];
                result = {result_sign, result_exponent, result_mantissa[22:0]};
            end

            default: begin
                result = 32'b0;
            end
        endcase
    end

endmodule


module fp_register_file (
    input clk,
    input fp_reg_write,
    input [3:0] read_fp_reg1,
    input [3:0] read_fp_reg2,
    input [3:0] write_fp_reg,
    input [31:0] write_data,
    output [31:0] read_data1,
    output [31:0] read_data2
);
    reg [31:0] fp_registers [0:15];


    assign read_data1 = fp_registers[read_fp_reg1];
    assign read_data2 = fp_registers[read_fp_reg2];


    always @(posedge clk) begin
        if (fp_reg_write)
            fp_registers[write_fp_reg] <= write_data;
    end
endmodule


module floating_point_unit (
    input clk,
    input reset,
    input fp_reg_write,
    input [1:0] fp_alu_op,
    input [3:0] fp_src_reg1,
    input [3:0] fp_src_reg2,
    input [3:0] fp_dst_reg,
    output [31:0] fp_result_out
);

    wire [31:0] operand_a, operand_b;
    wire [31:0] fp_alu_result;


    fp_register_file fp_rf (
        .clk(clk),
        .fp_reg_write(fp_reg_write),
        .read_fp_reg1(fp_src_reg1),
        .read_fp_reg2(fp_src_reg2),
        .write_fp_reg(fp_dst_reg),
        .write_data(fp_alu_result),
        .read_data1(operand_a),
        .read_data2(operand_b)
    );


    fp_alu fp_alu_unit (
        .float_operand_a(operand_a),
        .float_operand_b(operand_b),
        .operation_code(fp_alu_op),
        .result(fp_alu_result)
    );


    assign fp_result_out = fp_alu_result;

endmodule





module RegisterFile (
    input Clk,
    input RegWrite,
    input [4:0] ReadReg1,
    input [4:0] ReadReg2,
    input [4:0] WriteReg,
    input [31:0] WriteData,
    output reg [31:0] ReadData1,
    output reg [31:0] ReadData2
);


    reg [31:0] Registers [0:31];


    integer i;
    initial begin
        for (i = 0; i < 32; i = i + 1)
            Registers[i] = 32'b0;
    end


    always @(*) begin
        ReadData1 = (ReadReg1 == 0) ? 32'b0 : Registers[ReadReg1];
        ReadData2 = (ReadReg2 == 0) ? 32'b0 : Registers[ReadReg2];
    end


    always @(posedge Clk) begin
        if (RegWrite && (WriteReg != 0))
            Registers[WriteReg] <= WriteData;
    end

endmodule

module SignExtend (
    input [15:0] Input16,
    output reg [31:0] Output32
);

    always @(*) begin

        Output32 = {{16{Input16[15]}}, Input16};
    end

endmodule

module ShiftLeft2 (
    input [31:0] Input,
    output [31:0] Output
);

    assign Output = {Input[29:0], 2'b00};

endmodule

module MUX_32bit_2to1 (
    input Enable,
    input [31:0] In0,
    input [31:0] In1,
    input Sel,
    output reg [31:0] Out
);

    always @(*) begin
        if (!Enable)
            Out = 32'b00000000000000000000000000000000;
        else
            Out = Sel ? In1 : In0;
    end

endmodule


module MUX_32bit_4to1 (
input Enable,
input [31:0] In0,
input [31:0] In1,
input [31:0] In2,
input [31:0] In3,
input [1:0] Sel,
output reg [31:0] Out
);

    always @(*) begin
        if (!Enable)
            Out = 32'b0;
        else begin
            case (Sel)
                2'b00: Out = In0;
                2'b01: Out = In1;
                2'b10: Out = In2;
                2'b11: Out = In3;
                default: Out = 32'b0;
            endcase
        end
    end

endmodule

module exception_handler (
    input  wire        clk,
    input  wire        reset,
    input  wire        overflow,
    input  wire        invalid_instr,
    input  wire [31:0] current_PC,

    output reg  [31:0] EPC,
    output reg  [31:0] Cause,
    output wire        exception
);


    assign exception = overflow | invalid_instr;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            EPC   <= 32'b0;
            Cause <= 32'b0;
        end
        else if (exception) begin

            EPC   <= current_PC;
            Cause <= overflow ? 32'h1 : 32'h2;
        end

    end

endmodule




module maso_unit (
input clk,
input reset,
input enable,
input [31:0] src1,
input [31:0] src2,
input [4:0] shamt,
output reg [31:0] result
);

reg [63:0] mult_result;
reg [31:0] hi, lo;
reg [31:0] and_result;
reg [31:0] shifted_result;

always @(posedge clk or posedge reset) begin
    if (reset) begin
        result <= 32'b0;
        mult_result <= 64'b0;
    end else if (enable) begin

        mult_result <= src1 * src2;
        hi <= mult_result[63:32];
        lo <= mult_result[31:0];


        and_result <= hi & lo;


        shifted_result <= and_result << shamt;


        result <= shifted_result | src1;
    end
end
endmodule


module control_unit (
    input  wire        clk,
    input  wire        reset,
    input  wire [5:0]  opcode,
    input  wire [5:0]  funct,
    input  wire        exception,


    output reg  [2:0]  alu_op,
    output reg         mem_read,
    output reg         mem_write,
    output reg         reg_write,
    output reg         fp_reg_write,
    output reg         ir_write,
    output reg         pc_write,
    output reg  [1:0]  alu_src_b,
    output reg         alu_src_a,
    output reg  [1:0]  reg_dst,
    output reg  [1:0]  mem_to_reg,
    output reg  [1:0]  pc_src,
    output reg  [1:0]  fp_alu_op,
    output reg         maso_enable,
    output reg         branch,
    input  wire [4:0]  fmt,
    output reg  [4:0]  state_out
);





    localparam

        FETCH         = 5'd0,
        DECODE        = 5'd1,


        EXEC_R        = 5'd2,
        WB_R          = 5'd3,


        EX_LOAD       = 5'd4,
        MEM_READ      = 5'd5,
        WB_LOAD       = 5'd6,


        EX_STORE      = 5'd7,
        MEM_WRITE     = 5'd8,


        BRANCH_EXEC   = 5'd9,


        JUMP_EXEC     = 5'd10,


        FP_EXEC       = 5'd11,
        FP_WRITE      = 5'd12,
        FP_WB         = 5'd13,


        FP_MUL_EXEC1  = 5'd14,
        FP_MUL_EXEC2  = 5'd15,


        MASO_MULT     = 5'd16,
        MASO_AND      = 5'd17,
        MASO_SHL      = 5'd18,
        MASO_OR       = 5'd19,
        MASO_WB       = 5'd20,


        EXCEPTION     = 5'd21;

    reg [4:0] state, next_state;


    localparam R_TYPE       = 6'b000000;
    localparam LW           = 6'b100011;
    localparam SW           = 6'b101011;
    localparam BEQ          = 6'b000100;
    localparam J            = 6'b000010;
    localparam COP          = 6'b010001;


    localparam FMT_S        = 5'b10000;
    localparam FUNCT_ADD_S  = 6'b000000;
    localparam FUNCT_SUB_S  = 6'b000001;
    localparam FUNCT_MUL_S  = 6'b000010;



    localparam FUNCT_MASO   = 6'b101011;



    always @(posedge clk or posedge reset) begin
        if (reset)
            state <= FETCH;
        else
            state <= next_state;
    end



    always @(*) begin
        case (state)

            FETCH:       next_state = DECODE;


            DECODE: begin
                if (exception) begin
                    next_state = EXCEPTION;
                end else begin
                    case (opcode)
                        R_TYPE: begin
                            if (funct == FUNCT_MASO)
                                next_state = MASO_MULT;
                            else
                                next_state = EXEC_R;
                        end

                        LW:        next_state = EX_LOAD;
                        SW:        next_state = EX_STORE;
                        BEQ:       next_state = BRANCH_EXEC;
                        J:         next_state = JUMP_EXEC;

                        COP : begin
                            if (fmt == FMT_S) begin
                                case (funct)
                                    FUNCT_ADD_S:  next_state = FP_EXEC;
                                    FUNCT_SUB_S:  next_state = FP_EXEC;
                                    FUNCT_MUL_S:  next_state = FP_MUL_EXEC1;
                                    default:      next_state = EXCEPTION;
                                endcase
                            end else begin
                                next_state = EXCEPTION;
                            end
                        end

                        default:   next_state = EXCEPTION;
                    endcase
                end
            end


            EXEC_R:      next_state = WB_R;
            WB_R:        next_state = FETCH;


            EX_LOAD:     next_state = MEM_READ;
            MEM_READ:    next_state = WB_LOAD;
            WB_LOAD:     next_state = FETCH;


            EX_STORE:    next_state = MEM_WRITE;
            MEM_WRITE:   next_state = FETCH;


            BRANCH_EXEC: next_state = FETCH;


            JUMP_EXEC:   next_state = FETCH;


            FP_MUL_EXEC1: next_state = FP_MUL_EXEC2;
            FP_MUL_EXEC2: next_state = FP_EXEC;

            FP_EXEC:      next_state = FP_WRITE;
            FP_WRITE:     next_state = FP_WB;
            FP_WB:        next_state = FETCH;


            MASO_MULT:    next_state = MASO_AND;
            MASO_AND:     next_state = MASO_SHL;
            MASO_SHL:     next_state = MASO_OR;
            MASO_OR:      next_state = MASO_WB;
            MASO_WB:      next_state = FETCH;


            EXCEPTION:    next_state = FETCH;

            default:      next_state = FETCH;
        endcase
    end



    always @(*) begin

        alu_op        = 3'b000;
        mem_read      = 1'b0;
        mem_write     = 1'b0;
        reg_write     = 1'b0;
        fp_reg_write  = 1'b0;
        ir_write      = 1'b0;
        pc_write      = 1'b0;
        alu_src_a     = 1'b0;
        alu_src_b     = 2'b00;
        reg_dst       = 2'b00;
        mem_to_reg    = 2'b00;
        pc_src        = 2'b00;
        fp_alu_op     = 2'b00;
        maso_enable   = 1'b0;
        branch        = 1'b0;
        state_out     = state;

        case (state)

            FETCH: begin
                ir_write   = 1'b1;
                pc_write   = 1'b1;
                alu_src_b  = 2'b01;
                alu_op     = 3'b000;
            end


            DECODE: begin



                alu_src_b  = 2'b11;
                alu_op     = 3'b000;
            end


            EXEC_R: begin
                alu_src_a  = 1'b1;
                alu_src_b  = 2'b00;

                case (funct)
                    6'b100000: alu_op = 3'b000;
                    6'b100010: alu_op = 3'b001;
                    6'b100100: alu_op = 3'b010;
                    6'b100101: alu_op = 3'b011;
                    6'b101010: alu_op = 3'b101;
                    default:    alu_op = 3'b000;
                endcase
            end

            WB_R: begin
                reg_write   = 1'b1;
                reg_dst     = 2'b01;
                mem_to_reg  = 2'b00;
            end


            EX_LOAD: begin
                alu_src_a  = 1'b1;
                alu_src_b  = 2'b10;
                alu_op     = 3'b000;
            end

            MEM_READ: begin
                mem_read  = 1'b1;
            end

            WB_LOAD: begin
                reg_write   = 1'b1;
                reg_dst     = 2'b00;
                mem_to_reg  = 2'b01;
            end


            EX_STORE: begin
                alu_src_a  = 1'b1;
                alu_src_b  = 2'b10;
                alu_op     = 3'b000;
            end

            MEM_WRITE: begin
                mem_write  = 1'b1;
            end


            BRANCH_EXEC: begin
                alu_src_a  = 1'b1;
                alu_src_b  = 2'b00;
                alu_op     = 3'b001;

                pc_src     = 2'b01;
                branch     = 1'b1;
                pc_write   = 1'b0;
            end


            JUMP_EXEC: begin
                pc_src    = 2'b10;
                pc_write  = 1'b1;
            end



            FP_EXEC: begin

                case (funct)
                    FUNCT_ADD_S:  fp_alu_op = 2'b00;
                    FUNCT_SUB_S:  fp_alu_op = 2'b01;
                    FUNCT_MUL_S:  fp_alu_op = 2'b10;
                    default:      fp_alu_op = 2'b00;
                endcase


            end


            FP_WRITE: begin
                fp_reg_write = 1'b1;



                case (funct)
                    FUNCT_ADD_S: fp_alu_op = 2'b00;
                    FUNCT_SUB_S: fp_alu_op = 2'b01;
                    FUNCT_MUL_S: fp_alu_op = 2'b10;
                    default:     fp_alu_op = 2'b00;
                endcase
            end


            FP_WB: begin


            end

            MASO_MULT: begin
            maso_enable = 1'b1;

            end

            MASO_AND: begin

            maso_enable = 1'b1;
            end

            MASO_SHL: begin

            maso_enable = 1'b1;
            end

            MASO_OR: begin

            maso_enable = 1'b1;
            end

            MASO_WB: begin
            reg_write  = 1'b1;
            reg_dst    = 2'b01;
            mem_to_reg = 2'b10;
            end


            EXCEPTION: begin

                pc_src    = 2'b11;
                pc_write  = 1'b1;
            end

            default: begin

            end
        endcase
    end

endmodule
