# Ciclo de execução

Cada estado da FSM dura um ciclo de clock de 20 ns quando `ce=1`. A memória tem latência de um ciclo, então a busca separa o pedido da captura do byte.

## Busca

1. `S_MAR`: `MAR ← PC`.
2. `S_RD`: pede a leitura e incrementa `PC`.
3. `S_LD`: captura o byte em `IR`.
4. `S_DEC`: decide se há operando.
5. Se houver um byte, volta a `S_RD`; se houver dois, usa `S_MAR`, `S_RD` e `S_LD` para o segundo byte.
6. `S_EXEC`: executa ou inicia os estados extras.

Uma instrução simples de um byte leva cinco ciclos. `LDI A,n` leva sete. Um acesso direto ou salto de três bytes leva dez ciclos antes de considerar estados adicionais do acesso.

## Execuções longas

- `LDA`/`LDB`: prepara endereço, lê e carrega o registrador.
- `STA`: prepara endereço e grava.
- `PUSH`/`POP`: ajusta `SP` e acessa a RAM.
- `CALL`: empilha o PC alto e baixo e carrega o destino.
- `RET`: lê baixo e alto da pilha e recompõe o PC.
- `HLT`: entra em `S_HALT` e permanece ali até o reset.

## Passo a passo

No modo por ciclo, cada toque no botão `STEP` libera exatamente um ciclo de FSM. No modo por instrução, o controle continua liberando ciclos até a fronteira da próxima instrução. O debounce padrão é de 500000 ciclos, ou 10 ms em 50 MHz.

O autoteste em `sw/selftest/selftest_v2.asm` exercita as classes da ISA, incluindo chamadas para endereços acima de `0xFF`, pilha, `HL`, VRAM e E/S.
