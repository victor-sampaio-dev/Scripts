# Scripts

Coleção pessoal de scripts organizados por linguagem e finalidade.

Mantido por [Victor Hugo Sampaio Rufo](https://github.com/victor-sampaio-dev) — desenvolvedor de sistemas e suporte técnico.

## Organização

| Pasta | Conteúdo |
|---|---|
| [`powershell/`](powershell/) | Administração Windows, diagnóstico de máquina, suporte N1 |
| [`bash/`](bash/) | Linux, servidores, manutenção e deploy |
| [`python/`](python/) | Automação, manipulação de arquivos, integrações e APIs |
| [`sql/`](sql/) | MySQL — manutenção, backup, consultas de diagnóstico |
| [`batch/`](batch/) | Scripts `.bat` / `.cmd` para ambientes Windows legados |
| [`nodejs/`](nodejs/) | Utilitários em JavaScript e TypeScript |
| [`docker/`](docker/) | Compose, imagens e rotinas de container |

Dentro de cada linguagem, os scripts ficam separados por finalidade, por exemplo [`powershell/redes/`](powershell/redes/) e [`powershell/diagnostico/`](powershell/diagnostico/). Cada pasta e subpasta tem um `README.md` próprio descrevendo o que vive ali e como rodar.

## Convenções

Para que o repositório continue útil com o tempo, cada script segue três regras:

1. **Cabeçalho obrigatório** — todo script abre com um comentário dizendo o que faz, quais parâmetros aceita e um exemplo de uso.
2. **Nome descritivo** em `kebab-case` — `limpar-logs-iis.ps1`, não `script2.ps1`.
3. **Sem segredos no código** — senhas, tokens, strings de conexão e IPs internos ficam em variáveis de ambiente ou em um arquivo `.env` que o `.gitignore` já bloqueia.

Modelo de cabeçalho:

```powershell
<#
.SYNOPSIS
    Uma linha dizendo o que o script faz.
.PARAMETER Caminho
    Para que serve cada parâmetro.
.EXAMPLE
    .\meu-script.ps1 -Caminho "C:\logs"
#>
```

## Aviso

Scripts que alteram estado — remover arquivos, mexer em serviço, aplicar mudança em banco — devem ser lidos antes de executados. Teste em ambiente de homologação primeiro.

## Licença

[MIT](LICENSE)
