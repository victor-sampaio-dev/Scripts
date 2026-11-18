# SQL

Scripts para MySQL — manutenção, diagnóstico e rotina de banco.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`consultas/`](consultas/) | Somente leitura: seguro rodar em produção. |
| [`manutencao/`](manutencao/) | Altera o estado do servidor, mas não os dados. |
| [`migracoes/`](migracoes/) | Alteram o schema. Sempre numeradas e com backup antes. |
| [`rotinas-backup/`](rotinas-backup/) | Backup e restauração de bancos MySQL. |

## O que vive aqui

- Diagnóstico: consultas lentas, tamanho de tabela, índice não usado, conexões ativas
- Manutenção: `ANALYZE`, `OPTIMIZE`, verificação de integridade
- Backup e restauração
- Scripts de migração de schema
- Consultas de relatório reaproveitáveis

## Organização por tipo

Separe por intenção, porque o risco de cada um é diferente:

- [`consultas/`](consultas/) — somente leitura, seguro rodar em produção
- [`manutencao/`](manutencao/) — altera estado do servidor, mas não os dados
- [`migracoes/`](migracoes/) — altera schema, sempre numeradas e irreversíveis sem backup

## Regra de ouro

**Todo script que escreve começa comentado.** Deixe o `UPDATE` ou `DELETE` inerte e o `SELECT` equivalente ativo, para você ver o que seria afetado antes de afetar:

```sql
-- Confira primeiro o que será atingido
SELECT id, nome, status FROM produtos WHERE status = 'INATIVO';

-- Só então descomente
-- UPDATE produtos SET status = 'ARQUIVADO' WHERE status = 'INATIVO';
```

Um `UPDATE` sem `WHERE` colado por engano no terminal de produção é o tipo de erro que não tem desfazer.

## Transação em tudo que altera dados

```sql
START TRANSACTION;

UPDATE pedidos SET situacao = 'CANCELADO' WHERE id = 1042;

-- Confira o resultado antes de decidir
SELECT id, situacao FROM pedidos WHERE id = 1042;

COMMIT;   -- ou ROLLBACK; se algo estiver errado
```

Isso só funciona em tabelas **InnoDB**. MyISAM não suporta transação — o `ROLLBACK` não reverte nada e falha em silêncio. Confira o engine antes de confiar:

```sql
SELECT table_name, engine
FROM information_schema.tables
WHERE table_schema = DATABASE();
```

## DDL não volta atrás

`ALTER TABLE`, `DROP TABLE` e `TRUNCATE` fazem commit implícito no MySQL. Transação não protege contra eles. Antes de qualquer migração de schema:

```bash
mysqldump -u usuario -p --single-transaction nome_do_banco > backup.sql
```

## Credenciais

Nunca no `.sql`. Use um arquivo de opções do cliente:

```ini
# ~/.my.cnf  (permissão 600)
[client]
user=seu_usuario
password=sua_senha
```

Assim o `mysql` e o `mysqldump` autenticam sem a senha aparecer no histórico do shell nem na lista de processos.
