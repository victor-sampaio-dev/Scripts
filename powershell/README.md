# PowerShell

Scripts para administração e diagnóstico de Windows. A maior parte nasce de atendimento de suporte N1.

## Scripts disponíveis

### [`diagnostico-maquina.ps1`](diagnostico-maquina.ps1)

Levanta sistema, disco, memória, pagefile, CPU, bateria, inicialização e rede, classifica cada área como `OK` / `ATENCAO` / `CRITICO` e devolve uma nota de 0 a 100.

Somente leitura, sem necessidade de administrador na máquina local.

```powershell
# Relatório da máquina local
.\diagnostico-maquina.ps1

# Incluindo atualizações pendentes (mais lento)
.\diagnostico-maquina.ps1 -IncluirAtualizacoes

# Máquina remota (exige WinRM no destino)
.\diagnostico-maquina.ps1 -ComputerName "PC-FINANCEIRO-02"

# Saída em JSON para anexar em chamado
.\diagnostico-maquina.ps1 -Json | Out-File diagnostico.json -Encoding utf8
```

## O que vive aqui

- Diagnóstico de máquina: memória, disco, CPU, uptime, pagefile
- Inventário: software instalado, itens de inicialização, serviços
- Rede: teste de conectividade, DNS, configuração de adaptador
- Limpeza: arquivos temporários, lixeira, cache de perfil
- Active Directory: consulta de usuário, grupo, bloqueio de conta
- Logs: leitura e filtro do Visualizador de Eventos

## Como rodar

```powershell
# Executar um script no diretório atual
.\nome-do-script.ps1

# Com parâmetros
.\nome-do-script.ps1 -Computador "PC-FINANCEIRO-02"
```

## Política de execução

O Windows bloqueia scripts não assinados por padrão. Para liberar apenas na sessão atual, sem alterar a configuração da máquina:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

O escopo `Process` vale só para aquele terminal e expira quando você fecha. Evite `Set-ExecutionPolicy -Scope LocalMachine Unrestricted` — baixa a guarda da máquina inteira, permanentemente.

## Nota sobre CIM e WMI

Prefira `Get-CimInstance` a `Get-WmiObject`. Entregam a mesma informação, mas o CIM usa WinRM em vez de DCOM, funciona melhor em consulta remota, e o `Get-WmiObject` está depreciado desde o PowerShell 3.

```powershell
# Preferir
Get-CimInstance Win32_OperatingSystem

# Evitar (depreciado)
Get-WmiObject Win32_OperatingSystem
```

## Cuidado com unidades

Várias classes CIM devolvem valores em **KB**, não em bytes — `FreePhysicalMemory`, `TotalVisibleMemorySize` e `MaxCapacityEx`, entre outras. Para converter em GB, divida por `1MB`:

```powershell
$os = Get-CimInstance Win32_OperatingSystem
'{0:N1} GB livre' -f ($os.FreePhysicalMemory / 1MB)
```

Dividir por `1GB` achando que são bytes é o erro mais comum e devolve um número absurdamente pequeno.
