module top(input  logic        clk, reset,
           output logic [31:0] WriteData, DataAdr,
           output logic        MemWrite);

  // Internal wire for data coming from memory to processor
  logic [31:0] ReadData;

  // Instantiate RISC-V Processor 
  riscv rv (.clk(clk), .reset(reset), 
            .Adr(DataAdr), .WriteData(WriteData),
            .MemWrite(MemWrite), .ReadData(ReadData));

  // Instantiate Unified Memory 
  mem memory (.clk(clk), .we(MemWrite), 
              .a(DataAdr), .wd(WriteData), .rd(ReadData));

endmodule

// MEMORY MODULE (Unified Instruction & Data Memory)

module mem(input  logic        clk, we,
           input  logic [31:0] a, wd,
           output logic [31:0] rd);

  // Memory array: 64 words, each 32-bit wide
  logic [31:0] RAM[63:0]; 

  // Initialize memory with the test instructions at startup
  initial
    $readmemh("riscvtest.txt", RAM);

  // Read asynchronously (Word aligned by discarding bottom 2 bits)
  assign rd = RAM[a[31:2]]; 

  // Write synchronously on positive edge of clock
  always_ff @(posedge clk)
    if (we) RAM[a[31:2]] <= wd;

endmodule
