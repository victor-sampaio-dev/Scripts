# Batch (.bat / .cmd)

Scripts para ambientes Windows onde PowerShell não é opção.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`diagnostico/`](diagnostico/) | Levantamento rápido da máquina sem depender de PowerShell. |
| [`redes/`](redes/) | Rotinas de rede por duplo clique. |
| [`manutencao/`](manutencao/) | Limpeza e rotinas para Windows legado. |
| [`instalacao/`](instalacao/) | Pontos de entrada de instaladores e configurações iniciais. |

## Quando usar isto em vez de PowerShell

Batch é mais limitado e mais feio, mas ganha em três situações reais de suporte:

- Máquina com política de execução travada e sem permissão para liberar
- Windows antigo, sem PowerShell moderno disponível
- Script que precisa rodar por duplo clique, sem terminal
- Atalho de inicialização, tarefa agendada legada ou ponto de entrada de instalador

Fora desses casos, prefira PowerShell.

## Padrão de script

```batch
@echo off
setlocal enabledelayedexpansion
chcp 65001 >nul

REM nome-do-script.bat - o que ele faz
REM Uso: nome-do-script.bat <argumento>

...

endlocal
```

Linha por linha, porque cada uma resolve um problema concreto:

- `@echo off` esconde os comandos e deixa só a saída
- `setlocal` isola as variáveis do script, para não vazarem para o ambiente do usuário
- `enabledelayedexpansion` permite ler variável alterada dentro de laço com `!var!` em vez de `%var%` — sem isso, variável dentro de `for` não atualiza e o script parece enlouquecer
- `chcp 65001` muda o terminal para UTF-8, para acento não virar caractere quebrado

## Armadilha de acentuação

Salve o arquivo em **ANSI** ou em **UTF-8 sem BOM**. Com BOM, o `cmd` tenta interpretar os três bytes iniciais como comando e a primeira linha falha com erro incompreensível.

## Caminho com espaço

Sempre entre aspas:

```batch
REM Correto
copy "%USERPROFILE%\Meus Documentos\arquivo.txt" "D:\backup\"

REM Quebra no primeiro espaço
copy %USERPROFILE%\Meus Documentos\arquivo.txt D:\backup\
```

## Código de saída

Para encadear com outra ferramenta ou tarefa agendada, sinalize sucesso e falha:

```batch
if errorlevel 1 (
    echo Falhou.
    exit /b 1
)
exit /b 0
```

`if errorlevel 1` significa "código maior ou igual a 1", não "igual a 1" — detalhe que confunde muita gente.
