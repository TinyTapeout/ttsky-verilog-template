import cpuPkg::*;

module datapath (
    input logic RegImm,
    input logic [2:0] ALUsel,
    input logic [1:0] ShiftMode,
    input logic [7:0] Imm,
    input logic res,
    input logic clock,
    input logic write_enable,
    input regIdxAddr regIndex1,
    input regIdxAddr regIndex2,
    input regIdxAddr regWriteIndex
);

    logic [7:0] regReadData1, regReadData2;
    logic [7:0] ALUdata2;
    logic [7:0] ALUout;

    regFile register_file (
        .outData1(regReadData1),
        .outData2(regReadData2),
        .writeData(ALUout),
        .wEnable(write_enable),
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
