# Node.js

Utilitários em JavaScript e TypeScript.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`automacao/`](automacao/) | Build e automação de projetos. |
| [`apis/`](apis/) | Consumo e teste de APIs REST. |
| [`arquivos/`](arquivos/) | Geração e transformação de arquivos. |
| [`cli/`](cli/) | Ferramentas de linha de comando. |

## O que vive aqui

- Scripts de build e automação de projeto
- Consumo e teste de API REST
- Geração e transformação de arquivo: JSON, CSV, relatório
- Ferramentas de linha de comando
- Rotinas de apoio aos projetos em Angular e .NET

## Como rodar

```bash
# JavaScript
node nome-do-script.js

# TypeScript, sem etapa de build
npx tsx nome-do-script.ts
```

## Dependências

Script que precisa de pacote externo fica em subpasta própria, com `package.json` isolado. Isso evita que uma dependência de um script quebre outro:

```
nodejs/arquivos/
├── README.md
├── renomear-lote.js          # só biblioteca nativa, roda direto
└── relatorio-vendas/
    ├── package.json
    ├── index.js
    └── README.md
```

Prefira a biblioteca padrão quando der. `node:fs`, `node:path` e o `fetch` nativo cobrem a maior parte de script utilitário, e script sem `node_modules` roda em qualquer máquina sem `npm install`.

## Padrão de script

```javascript
#!/usr/bin/env node
/**
 * nome-do-script.js — o que ele faz.
 *
 * Uso: node nome-do-script.js <caminho>
 */

import { readFile } from "node:fs/promises";
import { parseArgs } from "node:util";

async function main() {
  const { positionals } = parseArgs({ allowPositionals: true });
  const [caminho] = positionals;

  if (!caminho) {
    console.error("Uso: node nome-do-script.js <caminho>");
    process.exit(1);
  }
  ...
}

main().catch((erro) => {
  console.error(erro);
  process.exit(1);
});
```

O `.catch` no final não é enfeite: sem ele, uma promise rejeitada encerra o processo com código 0 em algumas versões, e sua tarefa agendada acha que deu tudo certo.

Use o prefixo `node:` ao importar módulo nativo. Deixa explícito que é biblioteca padrão e evita conflito com pacote de mesmo nome no npm.

## ESM ou CommonJS

Os exemplos acima usam ESM (`import`). Para isso funcionar, a subpasta precisa de `"type": "module"` no `package.json`, ou o arquivo precisa ter extensão `.mjs`. Sem um dos dois, o Node espera `require` e o `import` falha.
