import cpuPkg::*;

module datapath (
    input logic selRegInput,
    input logic RegImm,
    input logic [2:0] ALUsel,
    input logic [1:0] ShiftMode,
    input logic [7:0] Imm,
    input logic res,
    input logic clock,
    input logic reg_write_enable,
    input logic mem_write_enable,
    input regIdxAddr regIndex1,
    input regIdxAddr regIndex2,
    input regIdxAddr regWriteIndex
);

    logic [7:0] regReadData1, regReadData2;
    logic [7:0] ALUdata2;
    logic [7:0] ALUout;
    logic [7:0] memRead_data;
    logic [7:0] writeBack_data;

    assign writeBack_data = selRegInput ? ALUout : memRead_data;
    
    memFile memory_file (
        .clk(clock),
        .reset(res),
        .wEnable(mem_write_enable),
        .wData(regReadData1),
        .idx(regReadData2[1:0]),
        .rData(memRead_data)
    );

    regFile register_file (
        .outData1(regReadData1),
        .outData2(regReadData2),
        .writeData(writeBack_data),
        .wEnable(reg_write_enable),
        .clk(clock),
        .reset(res),
        .regIdx1(regIndex1),
        .regIdx2(regIndex2),
        .writeIdx(regWriteIndex)
    );

    assign ALUdata2 = RegImm ? regReadData2 : Imm;

    alu alunit (
        .src1(regReadData1),
        .src2(ALUdata2),
        .result(ALUout),
        .sel(ALUsel),
        .mode(ShiftMode)
    );

endmodule
