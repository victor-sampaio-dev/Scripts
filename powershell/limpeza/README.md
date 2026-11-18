# Limpeza

Liberação de espaço e remoção de resíduos com segurança.

## Exemplos do que entra aqui

- Arquivos temporários
- Lixeira e cache de perfil
- Logs antigos

## Scripts

- [`limpar-logs-temporarios.ps1`](limpar-logs-temporarios.ps1): mostra o espaço em disco e encontra arquivos antigos em `%TEMP%`, `Windows\Temp` e `Windows\Logs`. Por padrão só lista; apaga apenas com `-Apagar` e confirmação digitando `SIM`.

```powershell
.\limpar-logs-temporarios.ps1 -Dias 30          # só lista
.\limpar-logs-temporarios.ps1 -Dias 30 -Apagar  # remove após confirmação
```
