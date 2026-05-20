module processador_rv32 (
    input  logic        clk,
    input  logic        reset,
    output logic [31:0] pc_atual
);

    // Sinais Internos do Caminho de Dados
    logic [31:0] pc;
    logic [31:0] instrucao;
    logic [31:0] dado_lido_reg1, dado_lido_reg2;
    logic [31:0] dado_escrita_reg;
    logic [31:0] imediato_estendido;
    logic [31:0] operando_b_alu;
    logic [31:0] resultado_alu;
    logic [31:0] dado_lido_memoria;
    
    // Linhas de Controle (Sinais gerados pela Unidade de Controle)
    logic        RegWrite;
    logic        ALUSrc;
    logic        MemRead;
    logic        MemWrite;
    logic        MemtoReg;
    logic        Branch_bne;
    logic [1:0]  ALUOp;
    logic [3:0]  ALUControl;
    logic        Zero;

    assign pc_atual = pc;

    // MEMÓRIA DE INSTRUÇÕES (ROM)

    logic [31:0] rom_instrucoes [0:31];
    
    // Atualização do PC (Program Counter)
    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            pc <= 32'b0;
        else if (Branch_bne && !Zero) // Salto condicional se não for igual (bne)
            pc <= pc + imediato_estendido;
        else
            pc <= pc + 4;
    end

    // Endereçamento por palavra (divisão por 4 em deslocamento de bits)
    assign instrucao = rom_instrucoes[pc[6:2]];

    // UNIDADE DE CONTROLE
    always_comb begin
        RegWrite   = 1'b0; 
        ALUSrc     = 1'b0; 
        MemRead    = 1'b0;
        MemWrite   = 1'b0; 
        MemtoReg   = 1'b0; 
        Branch_bne = 1'b0;
        ALUOp      = 2'b00;

        case (instrucao[6:0])
            7'b0110011: begin // Tipo-R: add, xor, sll
                RegWrite = 1'b1;
                ALUOp    = 2'b10;
            end
            7'b0010011: begin // Tipo-I: addi
                RegWrite = 1'b1;
                ALUSrc   = 1'b1;
                ALUOp    = 2'b11;
            end
            7'b0000011: begin // Tipo-I: lw
                RegWrite = 1'b1;
                ALUSrc   = 1'b1;
                MemRead  = 1'b1;
                MemtoReg = 1'b1;
            end
            7'b0100011: begin // Tipo-S: sw
                ALUSrc   = 1'b1;
                MemWrite = 1'b1;
            end
            7'b1100011: begin // Tipo-B: bne
                Branch_bne = 1'b1;
                ALUOp      = 2'b01;
            end
            default: ;
        endcase
    end

    // BANCO DE REGISTRADORES (32 registradores de 32 bits)
    logic [31:0] registradores [0:31];

    // O registrador x0 é fisicamente aterrado em zero no RISC-V
    assign dado_lido_reg1 = (instrucao[19:15] == 5'b0) ? 32'b0 : registradores[instrucao[19:15]];
    assign dado_lido_reg2 = (instrucao[24:20] == 5'b0) ? 32'b0 : registradores[instrucao[24:20]];

    always_ff @(posedge clk) begin
        if (RegWrite && (instrucao[11:7] != 5'b0)) begin
            registradores[instrucao[11:7]] <= dado_escrita_reg;
        end
    end

    // GERADOR DE IMEDIATOS (Imm Gen)
    always_comb begin
        case (instrucao[6:0])
            7'b0010011, 
            7'b0000011: // Formato Tipo-I (addi, lw)
                imediato_estendido = {{20{instrucao[31]}}, instrucao[31:20]};
            7'b0100011: // Formato Tipo-S (sw)
                imediato_estendido = {{20{instrucao[31]}}, instrucao[31:25], instrucao[11:7]};
            7'b1100011: // Formato Tipo-B (bne)
                imediato_estendido = {{20{instrucao[31]}}, instrucao[31], instrucao[7], instrucao[30:25], instrucao[11:8], 1'b0};
            default: 
                imediato_estendido = 32'b0;
        endcase
    end

    // UNIDADE DE CONTROLE DA ALU
    always_comb begin
        ALUControl = 4'b0000;
        case (ALUOp)
            2'b00: ALUControl = 4'b0010; // Operação ADD para cálculo de endereço em lw/sw
            2'b01: ALUControl = 4'b0110; // Operação SUB para comparação em bne
            2'b10: begin // Mapeamento Tipo-R baseado no funct3
                case (instrucao[14:12])
                    3'b000: ALUControl = 4'b0010; // add
                    3'b100: ALUControl = 4'b0100; // xor
                    3'b001: ALUControl = 4'b0011; // sll
                    default: ;
                endcase
            end
            2'b11: begin // Mapeamento Tipo-I
                if (instrucao[14:12] == 3'b000) ALUControl = 4'b0010; // addi
            end
            default: ;
        endcase
    end

    // Se ALUSrc for 1, a ALU recebe o imediato, caso contrário, recebe o Registrador 2
    assign operando_b_alu = (ALUSrc) ? imediato_estendido : dado_lido_reg2;

    // Execução física das operações na Unidade Lógica e Aritmética
    always_comb begin
        Zero = (resultado_alu == 32'b0);
        case (ALUControl)
            4'b0010: resultado_alu = dado_lido_reg1 + operando_b_alu;
            4'b0110: resultado_alu = dado_lido_reg1 - operando_b_alu;
            4'b0100: resultado_alu = dado_lido_reg1 ^ operando_b_alu;
            4'b0011: resultado_alu = dado_lido_reg1 << operando_b_alu[4:0];
            default: resultado_alu = 32'b0;
        endcase
    end

    // MEMÓRIA DE DADOS (RAM)
    logic [31:0] ram_dados [0:63];

    always_ff @(posedge clk) begin
        if (MemWrite)
            ram_dados[resultado_alu[7:2]] <= dado_lido_reg2;
    end

    assign dado_lido_memoria = (MemRead) ? ram_dados[resultado_alu[7:2]] : 32'b0;
    
    // MUX final: decide se grava no banco o dado vindo da RAM ou o resultado da ALU
    assign dado_escrita_reg  = (MemtoReg) ? dado_lido_memoria : resultado_alu;

endmodule