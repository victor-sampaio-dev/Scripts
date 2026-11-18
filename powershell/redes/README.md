# Redes

Conectividade, DNS e configuração de adaptadores de rede.

## Exemplos do que entra aqui

- Teste de IP, gateway e DNS
- Teste de porta com `Test-NetConnection`
- Renovação de IP e limpeza de cache DNS

## Scripts

- [`coleta-diagnostico-rede.ps1`](coleta-diagnostico-rede.ps1): gera um relatório `.txt` completo de rede (IP, gateway, DNS, rotas, proxy, firewall, portas, cache DNS e unidades mapeadas) com testes de conectividade e alertas de APIPA, gateway ou DNS ausente. Somente leitura.
- [`portas-em-escuta.ps1`](portas-em-escuta.ps1): lista as portas TCP em escuta e o processo dono de cada uma, com filtro opcional por porta.

```powershell
.\coleta-diagnostico-rede.ps1 -Chamado "1041" -Destino "D:\coletas"
.\portas-em-escuta.ps1 -Porta 3306
```
