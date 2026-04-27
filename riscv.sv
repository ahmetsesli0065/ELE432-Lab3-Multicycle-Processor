module riscv(input  logic        clk, reset,
             output logic [31:0] Adr, WriteData,
             output logic        MemWrite,
             input  logic [31:0] ReadData);

  // Internal Wires between Controller and Datapath 
  logic        Zero, PCWrite, AdrSrc, IRWrite, RegWrite;
  logic [1:0]  ResultSrc, ALUSrcA, ALUSrcB, ImmSrc;
  logic [2:0]  ALUControl;
  logic [6:0]  op;
  logic [2:0]  funct3;
  logic        funct7b5;

  // Instantiate Controller 
  controller c (.clk(clk), .reset(reset), 
                .op(op), .funct3(funct3), .funct7b5(funct7b5), .zero(Zero),
                .immsrc(ImmSrc), .alusrca(ALUSrcA), .alusrcb(ALUSrcB), 
                .resultsrc(ResultSrc), .adrsrc(AdrSrc), .alucontrol(ALUControl), 
                .irwrite(IRWrite), .pcwrite(PCWrite), .regwrite(RegWrite), 
                .memwrite(MemWrite));

  // Instantiate Datapath 
  datapath dp (.clk(clk), .reset(reset), 
               .ResultSrc(ResultSrc), .ALUControl(ALUControl),
               .ALUSrcA(ALUSrcA), .ALUSrcB(ALUSrcB), .ImmSrc(ImmSrc), 
               .RegWrite(RegWrite), .PCWrite(PCWrite), .AdrSrc(AdrSrc), .IRWrite(IRWrite),
               .ReadData(ReadData), .Zero(Zero), 
               .op(op), .funct3(funct3), .funct7b5(funct7b5),
               .Adr(Adr), .WriteData(WriteData));

endmodule
