`timescale 1ns/1ps

module tb_processador;

    logic clk;
    logic reset;
    logic [31:0] pc;

    // Instanciação da Unidade Sob Teste (UUT)
    processador_rv32 uut (
        .clk(clk),
        .reset(reset),
        .pc_atual(pc)
    );

    // Oscilador de Clock Automático (Período total de 10ns)
    always #5 clk = ~clk;

    initial begin
        clk = 0;
        reset = 1;
        
        // 1. Carrega o programa de teste montado em binário
        $readmemb("programa_teste.bin", uut.rom_instrucoes); 
        
        // 2. Carrega o estado inicial dos registradores
        $readmemh("registradores_inicial.txt", uut.registradores); 
        
        // 3. Carrega o estado inicial da memória de dados RAM
        $readmemh("memoria_inicial.txt", uut.ram_dados); 

        #15;
        reset = 0; // Desativa o reset para iniciar o fluxo de execução

        // Tempo suficiente para rodar as instruções de teste
        #200;

        $display("                       STATUS DO BANCO DE REGISTRADORES                   ");
        for (int i = 0; i < 32; i = i + 4) begin
            $display("Register [%2d]: %8h    Register [%2d]: %8h    Register [%2d]: %8h    Register [%2d]: %8h", 
                     i,   uut.registradores[i], 
                     i+1, uut.registradores[i+1], 
                     i+2, uut.registradores[i+2], 
                     i+3, uut.registradores[i+3]);
        end
        $display("==========================================================================================\n");
        
        $finish;
    end

endmodule