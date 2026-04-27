module datapath(input  logic        clk, reset,
                input  logic [1:0]  ResultSrc, 
                input  logic [2:0]  ALUControl,
                input  logic [1:0]  ALUSrcA,
                input  logic [1:0]  ALUSrcB,
                input  logic [1:0]  ImmSrc,
                input  logic        RegWrite,
                input  logic        PCWrite,
                input  logic        AdrSrc,
                input  logic        IRWrite,
                input  logic [31:0] ReadData,
                output logic        Zero,
                output logic [6:0]  op,
                output logic [2:0]  funct3,
                output logic        funct7b5,
                output logic [31:0] Adr, WriteData);

  // Internal Signals 
  logic [31:0] PCNext, PC, OldPC, Instr, Data;
  logic [31:0] ImmExt;
  logic [31:0] RD1, RD2, A;
  logic [31:0] SrcA, SrcB;
  logic [31:0] ALUResult, ALUOut;
  logic [31:0] Result;

  // Extract instruction fields for the controller
  assign op       = Instr[6:0];
  assign funct3   = Instr[14:12];
  assign funct7b5 = Instr[30];

  // 1. Program Counter (PC) Logic 
  // Update PC with Result when PCWrite is asserted
  flopenr #(32) pcreg (.clk(clk), .reset(reset), .en(PCWrite), .d(Result), .q(PC));

  // Address MUX: Selects between PC (for Fetch) and ALUOut (for Memory access)
  mux2 #(32)    adrmux (.d0(PC), .d1(Result), .s(AdrSrc), .y(Adr));

  // 2. Instruction and Data Registers 
  // Save ReadData to Instr and PC to OldPC when IRWrite is asserted
  flopenr #(32) oldpcreg (.clk(clk), .reset(reset), .en(IRWrite), .d(PC), .q(OldPC));
  flopenr #(32) instrreg (.clk(clk), .reset(reset), .en(IRWrite), .d(ReadData), .q(Instr));
  
  // ReadData is continuously sampled into Data register (no enable signal needed)
  flopr #(32)   datareg (.clk(clk), .reset(reset), .d(ReadData), .q(Data));

  // 3. Register File and Sign Extension -
  // Register File (32x32-bit)
  regfile       rf (.clk(clk), .we3(RegWrite), .a1(Instr[19:15]), .a2(Instr[24:20]), 
                    .a3(Instr[11:7]), .wd3(Result), .rd1(RD1), .rd2(RD2));
  
  // Sign Extension unit
  extend        ext (.instr(Instr[31:7]), .immsrc(ImmSrc), .immext(ImmExt));

  // Registers A and B to buffer RD1 and RD2 for one clock cycle
  flopr #(32)   areg (.clk(clk), .reset(reset), .d(RD1), .q(A));
  flopr #(32)   breg (.clk(clk), .reset(reset), .d(RD2), .q(WriteData)); // B output is WriteData

  // 4. ALU and Input MUXes 
  // ALUSrcA MUX (3-to-1)
  mux3 #(32)    srcamux (.d0(PC), .d1(OldPC), .d2(A), .s(ALUSrcA), .y(SrcA));
  
  // ALUSrcB MUX (3-to-1, last input is constant 4 for PC+4 operation)
  mux3 #(32)    srcbmux (.d0(WriteData), .d1(ImmExt), .d2(32'd4), .s(ALUSrcB), .y(SrcB));
  
  // ALU Unit (Pure RISC-V compliant)
  alu           alu_unit (.a(SrcA), .b(SrcB), .alucontrol(ALUControl), .result(ALUResult), .zero(Zero));

  // ALU output buffer register
  flopr #(32)   aluoutreg (.clk(clk), .reset(reset), .d(ALUResult), .q(ALUOut));

  // 5. Result MUX 
  // Selects data to be written to Register File or PC
  mux3 #(32)    resmux (.d0(ALUOut), .d1(Data), .d2(ALUResult), .s(ResultSrc), .y(Result));

endmodule


// SUBMODULES (BUILDING BLOCKS)

// 1. Flip-Flop with Enable (used for PC, OldPC, Instr)
module flopenr #(parameter WIDTH = 8)
                (input  logic             clk, reset, en,
                 input  logic [WIDTH-1:0] d, 
                 output logic [WIDTH-1:0] q);
  always_ff @(posedge clk, posedge reset)
    if (reset)   q <= 0;
    else if (en) q <= d;
endmodule

// 2. Standard D Flip-Flop (used for Data, A, B, ALUOut)
module flopr #(parameter WIDTH = 8)
              (input  logic             clk, reset,
               input  logic [WIDTH-1:0] d, 
               output logic [WIDTH-1:0] q);
  always_ff @(posedge clk, posedge reset)
    if (reset) q <= 0;
    else       q <= d;
endmodule

// 3. 2-to-1 Multiplexer
module mux2 #(parameter WIDTH = 8)
             (input  logic [WIDTH-1:0] d0, d1, 
              input  logic             s, 
              output logic [WIDTH-1:0] y);
  assign y = s ? d1 : d0;
endmodule

// 4. 3-to-1 Multiplexer
module mux3 #(parameter WIDTH = 8)
             (input  logic [WIDTH-1:0] d0, d1, d2,
              input  logic [1:0]       s, 
              output logic [WIDTH-1:0] y);
  assign y = s[1] ? d2 : (s[0] ? d1 : d0);
endmodule

// 5. Register File (32 registers, 32-bit each)
module regfile(input  logic        clk, 
               input  logic        we3, 
               input  logic [ 4:0] a1, a2, a3, 
               input  logic [31:0] wd3, 
               output logic [31:0] rd1, rd2);
  logic [31:0] rf[31:0];
  
  // Write operation occurs on the falling edge of the clock (RISC-V standard)
  always_ff @(negedge clk) 
    if (we3 && a3 != 0) rf[a3] <= wd3;
    
  // Read operations are asynchronous
  assign rd1 = (a1 != 0) ? rf[a1] : 0;
  assign rd2 = (a2 != 0) ? rf[a2] : 0;
endmodule

// 6. Sign Extension Unit
module extend(input  logic [31:7] instr,
              input  logic [1:0]  immsrc,
              output logic [31:0] immext);
  always_comb
    case(immsrc)
      2'b00:   immext = {{20{instr[31]}}, instr[31:20]};                             // I-type
      2'b01:   immext = {{20{instr[31]}}, instr[31:25], instr[11:7]};                // S-type
      2'b10:   immext = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0}; // B-type
      2'b11:   immext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0}; // J-type
      default: immext = 32'bx; // Undefined
    endcase
endmodule

// 7. ALU Unit (Pure RISC-V Implementation)
module alu(input  logic [31:0] a, b,
           input  logic [2:0]  alucontrol,
           output logic [31:0] result,
           output logic        zero);
           
  logic [31:0] condinvb, sum;
  
  // If alucontrol[0] is 1, invert B for Subtraction and SLT operations
  assign condinvb = alucontrol[0] ? ~b : b; 
  assign sum = a + condinvb + alucontrol[0];

  always_comb
    case (alucontrol)
      3'b000: result = sum;         // ADD
      3'b001: result = sum;         // SUB
      3'b010: result = a & b;       // AND
      3'b011: result = a | b;       // OR
      3'b101: result = {31'b0, sum[31]}; // SLT (Set Less Than)
      default: result = 32'bx;
    endcase

  assign zero = (result == 32'b0);
endmodule
