addi x2, x0, 10     # Carrega o valor imediato 10 no registrador x2
addi x3, x0, 20     # Carrega o valor imediato 20 no registrador x3
add x4, x2, x3      # Soma x2 + x3 e armazena o resultado (30) em x4
xor x5, x2, x4      # Realiza uma operacao XOR bit a bit entre x2 e x4, salvando em x5
sll x6, x3, x2      # Desloca os bits de x3 a esquerda pela quantidade em x2, salvando em x6
sw x5, 0(x2)        # Salva o valor contido em x5 na memoria RAM usando x2 como endereco base
lw x7, 0(x2)        # Le o valor recem-salvo na memoria RAM e armazena no registrador x7
bne x3, x7, 16      # Compara x3 e x7. Se forem diferentes, desvia o fluxo do PC
