# Docker

Arquivos Compose, imagens e rotinas de container.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`stacks/`](stacks/) | Ambientes completos com Docker Compose, uma pasta por stack. |
| [`imagens/`](imagens/) | `Dockerfile` de aplicações. |
| [`rotinas/`](rotinas/) | Scripts de apoio para containers. |

## O que vive aqui

- `docker-compose.yml` de ambientes de desenvolvimento: MySQL, MongoDB, Redis
- `Dockerfile` de aplicações
- Scripts de apoio: backup de volume, limpeza, logs
- Stacks completas para subir ambiente local de um projeto

## Organização

Dentro de [`stacks/`](stacks/), uma pasta por stack, cada uma independente:

```
docker/stacks/
├── mysql-dev/
│   ├── docker-compose.yml
│   ├── .env.example
│   └── README.md
└── mongo-dev/
    ├── docker-compose.yml
    └── README.md
```

## Comandos do dia a dia

```bash
# Subir em background
docker compose up -d

# Acompanhar log
docker compose logs -f

# Derrubar mantendo os dados
docker compose down

# Derrubar APAGANDO os volumes — perde o banco
docker compose down -v
```

O `-v` é a diferença entre parar o ambiente e perder o banco de desenvolvimento inteiro. Vale decorar.

Note que é `docker compose` (subcomando), não `docker-compose` (binário separado). O segundo é a V1, fora de suporte.

## Dados que precisam sobreviver

Use volume nomeado, nunca dependa do sistema de arquivos do container:

```yaml
services:
  mysql:
    image: mysql:8.4
    environment:
      MYSQL_ROOT_PASSWORD: ${MYSQL_ROOT_PASSWORD}
    ports:
      - "3306:3306"
    volumes:
      - mysql-dados:/var/lib/mysql

volumes:
  mysql-dados:
```

Sem o volume, todo `docker compose down` zera o banco.

## Credenciais

Use `${VARIAVEL}` no Compose e mantenha os valores em `.env` ao lado do arquivo. Versione apenas o `.env.example`, com as chaves e valores de exemplo — o `.gitignore` da raiz já bloqueia o `.env` real.

## Porta ocupada

Erro frequente ao subir banco em container na mesma máquina que já tem o serviço instalado nativo:

```
Error: bind: address already in use
```

Significa que algo já escuta naquela porta — tipicamente o MySQL ou MongoDB instalado no Windows. Duas saídas: parar o serviço nativo, ou mapear outra porta no host:

```yaml
ports:
  - "3307:3306"   # host:container
```

Para descobrir o que está ocupando:

```powershell
Get-NetTCPConnection -LocalPort 3306 | Select-Object OwningProcess
Get-Process -Id <id>
```

## Espaço em disco

Imagem e volume órfão acumulam rápido. Para ver o quanto:

```bash
docker system df
```

Para limpar o que não está em uso:

```bash
docker system prune        # remove container parado, rede e imagem órfã
docker system prune -a     # remove TODA imagem não usada — vai baixar tudo de novo depois
```

Cuidado com `prune --volumes`: apaga volume que nenhum container usa no momento, o que inclui o banco de um projeto que você só não subiu hoje.
