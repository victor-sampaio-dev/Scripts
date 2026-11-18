# PowerShell

Scripts para administração e diagnóstico de Windows. A maior parte nasce de atendimento de suporte N1.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| [`diagnostico/`](diagnostico/) | Saúde geral da máquina: memória, disco, CPU, uptime, pagefile e bateria. |
| [`redes/`](redes/) | Conectividade, DNS e configuração de adaptadores de rede. |
| [`servicos/`](servicos/) | Consulta e reinício de serviços do Windows que mais geram chamado. |
| [`inventario/`](inventario/) | Levantamento do que está instalado e configurado na máquina. |
| [`limpeza/`](limpeza/) | Liberação de espaço e remoção de resíduos com segurança. |
| [`active-directory/`](active-directory/) | Consultas e rotinas de usuários e grupos do domínio. |
| [`eventos/`](eventos/) | Leitura e filtro do Visualizador de Eventos. |

## Scripts disponíveis

### [`diagnostico/diagnostico-maquina.ps1`](diagnostico/diagnostico-maquina.ps1)

Levanta sistema, disco, memória, pagefile, CPU, bateria, inicialização e rede, classifica cada área como `OK` / `ATENCAO` / `CRITICO` e devolve uma nota de 0 a 100.

Somente leitura, sem necessidade de administrador na máquina local.

```powershell
# Relatório da máquina local
.\diagnostico\diagnostico-maquina.ps1

# Incluindo atualizações pendentes (mais lento)
.\diagnostico\diagnostico-maquina.ps1 -IncluirAtualizacoes

# Máquina remota (exige WinRM no destino)
.\diagnostico\diagnostico-maquina.ps1 -ComputerName "PC-FINANCEIRO-02"

# Saída em JSON para anexar em chamado
.\diagnostico\diagnostico-maquina.ps1 -Json | Out-File diagnostico.json -Encoding utf8
```

### [`redes/coleta-diagnostico-rede.ps1`](redes/coleta-diagnostico-rede.ps1)

Gera um relatório `.txt` de rede para anexar em chamado: adaptadores, `ipconfig /all`, IP/gateway/DNS com alertas, rotas, testes de gateway, internet, DNS e TCP 443, proxy WinHTTP x WinINET, firewall, portas em escuta, cache DNS e unidades mapeadas. Somente leitura.

```powershell
.\redes\coleta-diagnostico-rede.ps1 -Chamado "1041" -Destino "D:\coletas"
```

### [`redes/portas-em-escuta.ps1`](redes/portas-em-escuta.ps1)

Lista as portas TCP em escuta e o processo dono de cada uma.

```powershell
.\redes\portas-em-escuta.ps1 -Porta 3306
```

### [`servicos/verificar-servicos.ps1`](servicos/verificar-servicos.ps1)

Verifica se os serviços estão rodando, sobem no boot e em quais portas escutam. Exit code `1` quando há ponto de atenção.

```powershell
.\servicos\verificar-servicos.ps1 W32Time,Spooler
```

### [`limpeza/limpar-logs-temporarios.ps1`](limpeza/limpar-logs-temporarios.ps1)

Encontra logs e temporários antigos e mostra os 10 maiores. Só apaga com `-Apagar` e confirmação.

```powershell
.\limpeza\limpar-logs-temporarios.ps1 -Dias 30 -Apagar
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
