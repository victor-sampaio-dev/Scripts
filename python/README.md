# Python

Scripts de automação, manipulação de dados e integração com APIs.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`arquivos/`](arquivos/) | Automação de arquivos e pastas. |
| [`planilhas-relatorios/`](planilhas-relatorios/) | Leitura e geração de `.xlsx` e `.csv`. |
| [`apis/`](apis/) | Consumo e teste de APIs REST. |
| [`banco-de-dados/`](banco-de-dados/) | Carga, migração e extração de dados. |
| [`utilitarios/`](utilitarios/) | Pequenas ferramentas de linha de comando. |

## O que vive aqui

- Automação de arquivo: renomear em lote, organizar pasta, converter formato
- Planilhas e relatórios: leitura e geração de `.xlsx` e `.csv`
- Consumo de API REST
- Rotinas de banco: carga, migração e extração de dados
- Pequenos utilitários de linha de comando

## Ambiente

Use ambiente virtual por projeto, nunca instale dependência global:

```bash
python -m venv .venv

# Windows
.venv\Scripts\activate

# Linux / WSL
source .venv/bin/activate

pip install -r requirements.txt
```

O `.gitignore` da raiz já bloqueia `.venv/`, `__pycache__/` e `.env`.

## Dependências

Cada script que precisa de biblioteca externa traz um `requirements.txt` na mesma pasta. Scripts que rodam só com a biblioteca padrão não precisam de nada — e vale preferir essa opção quando dá, porque script de suporte costuma rodar em máquina que não é a sua.

## Padrão de script

```python
#!/usr/bin/env python3
"""
nome-do-script.py — o que ele faz.

Uso:
    python nome-do-script.py <caminho>
"""

import argparse


def main() -> None:
    parser = argparse.ArgumentParser(description="O que o script faz")
    parser.add_argument("caminho", help="Caminho do arquivo de entrada")
    args = parser.parse_args()
    ...


if __name__ == "__main__":
    main()
```

O bloco `if __name__ == "__main__"` garante que o script não execute nada ao ser importado por outro módulo. Use `argparse` em vez de ler `sys.argv` na mão: você ganha `--help`, validação e mensagem de erro de graça.

## Credenciais

Nunca no código. Leia de variável de ambiente:

```python
import os

senha = os.environ["DB_PASSWORD"]  # falha alto se não existir
```

`os.environ[...]` em vez de `os.getenv(...)` é intencional aqui: se a variável não estiver definida, é melhor o script morrer na hora do que conectar com `None` e falhar de forma confusa três passos depois.
