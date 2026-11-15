# Bash

Scripts para Linux — servidores, WSL e manutenção de ambiente.

## O que vive aqui

- Diagnóstico: uso de disco, memória, carga, processos
- Backup e rotação de arquivos
- Deploy e restart de serviço via `systemctl`
- Manutenção de log e limpeza de pacote
- Rotinas de rede: portas abertas, teste de conectividade, DNS

## Como rodar

```bash
# Dar permissão de execução na primeira vez
chmod +x nome-do-script.sh

# Executar
./nome-do-script.sh
```

## Cabeçalho padrão

Todo script começa assim:

```bash
#!/usr/bin/env bash
set -euo pipefail

# nome-do-script.sh — o que ele faz
# Uso: ./nome-do-script.sh <argumento>
```

O `set -euo pipefail` vale mais que parece:

- `-e` aborta no primeiro comando que falha, em vez de seguir adiante com estado quebrado
- `-u` trata variável não definida como erro, o que pega erro de digitação antes dele virar `rm -rf /`
- `-o pipefail` faz o pipe falhar se qualquer etapa falhar, não só a última

Sem isso, um script de limpeza pode apagar a coisa errada silenciosamente.

## Portabilidade

Use `#!/usr/bin/env bash` em vez de `#!/bin/bash`. Em alguns sistemas o bash não está em `/bin`, e o `env` resolve pelo `PATH`.

Se o script precisar rodar em `sh` puro (Alpine, container enxuto), evite recurso específico de bash: arrays, `[[ ]]`, `local`. Nesse caso declare `#!/bin/sh` e teste com `shellcheck -s sh`.

## Antes de commitar

```bash
shellcheck nome-do-script.sh
```

Pega quoting errado, variável não usada e condicional frágil. Vale a instalação.
