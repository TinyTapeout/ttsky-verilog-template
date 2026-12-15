import cpuPkg::*;

module datapath (
    // Clock and active-low reset
    input logic clock,
    input logic res,

    // Program counter controls
    input logic pc_freeze,
    input logic pc_branch,
    input logic signed [3:0] branch_offset,

    // Register file controls
    input logic reg_write_enable,
    input regIdxAddr regIndex1,
    input regIdxAddr regIndex2,
    input regIdxAddr regWriteIndex,

    // ALU and operand controls
    input logic RegImm,
    input logic [2:0] ALUsel,
    input logic [1:0] ShiftMode,
    input logic [7:0] Imm,

    // Memory and writeback controls
    input logic mem_write_enable,
    input logic selRegInput,

    // Flag control
    input logic flag_write_enable,

    // Outputs
    output logic EQ,
    output logic LT,
    output logic [7:0] program_count
);

    // Internal data signals
    logic [7:0] regReadData1, regReadData2;
    logic [7:0] ALUdata2;
    logic [7:0] ALUout;
    logic [7:0] memRead_data;
    logic [7:0] writeBack_data;
    logic sub_overflow;

    // Program counter
    program_counter pc (
        .clk(clock),
        .rst_n(res),
        .freeze(pc_freeze),
        .take_branch(pc_branch),
        .offset(branch_offset),
        .current(program_count)
    );

    // Register file
    regFile register_file (
        .clk(clock),
        .reset(res),
        .wEnable(reg_write_enable),
        .regIdx1(regIndex1),
        .regIdx2(regIndex2),
        .writeIdx(regWriteIndex),
        .writeData(writeBack_data),
        .outData1(regReadData1),
        .outData2(regReadData2)
    );

    // ALU operand selection
    assign ALUdata2 = RegImm ? regReadData2 : Imm;

    // ALU
    alu alunit (
        .src1(regReadData1),
        .src2(ALUdata2),
        .sel(ALUsel),
        .mode(ShiftMode),
        .result(ALUout)
    );

    // Data memory
    memFile memory_file (
        .clk(clock),
        .reset(res),
        .wEnable(mem_write_enable),
        .idx(regReadData2[1:0]),
        .wData(regReadData1),
        .rData(memRead_data)
    );

    // Writeback selection
    assign writeBack_data = selRegInput ? ALUout : memRead_data;

    // Comparison flags: valid when the ALU performs subtraction
    assign sub_overflow = (regReadData1[7] ^ ALUdata2[7])
                        & (ALUout[7] ^ regReadData1[7]);

    always_ff @(posedge clock or negedge res) begin
        if (!res) begin
            EQ <= 1'b0;
            LT <= 1'b0;
        end
        else if (flag_write_enable) begin
            EQ <= (ALUout == 8'h00);
            LT <= ALUout[7] ^ sub_overflow;
        end
    end

endmodule
