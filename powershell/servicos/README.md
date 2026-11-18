# Serviços

Consulta e reinício de serviços do Windows que mais geram chamado.

## Exemplos do que entra aqui

- Reinício do spooler de impressão
- Status de serviços críticos
- Serviços automáticos que estão parados

## Scripts

- [`verificar-servicos.ps1`](verificar-servicos.ps1): mostra estado, tipo de inicialização, portas em escuta e tempo ativo de cada serviço. Retorna exit code `1` se algum estiver parado, ausente ou fora do boot, então serve para monitoramento e tarefa agendada.

```powershell
.\verificar-servicos.ps1                    # W32Time, Spooler, Dnscache, LanmanWorkstation
.\verificar-servicos.ps1 W32Time,Spooler
```
