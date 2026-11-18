<#
.SYNOPSIS
    Verifica se serviços do Windows estão rodando, sobem no boot e em quais portas escutam.

.DESCRIPTION
    Para cada serviço mostra estado, tipo de inicialização, portas TCP em escuta do
    processo dono e há quanto tempo está ativo. Conta como ponto de atenção o serviço
    ausente, parado ou que não inicia automaticamente.

    Retorna exit code 0 quando está tudo certo e 1 quando há algum ponto de atenção,
    o que permite usar o script em monitoramento ou tarefa agendada.

.PARAMETER Servicos
    Nomes dos serviços a verificar. Padrão: W32Time, Spooler, Dnscache, LanmanWorkstation.

.EXAMPLE
    .\verificar-servicos.ps1

.EXAMPLE
    .\verificar-servicos.ps1 W32Time,Spooler
#>

param([string[]]$Servicos)

if (-not $Servicos) {
    $Servicos = @("W32Time", "Spooler", "Dnscache", "LanmanWorkstation")
}

$problemas = 0
$linhas = @()

foreach ($nome in $Servicos) {

    $svc = Get-Service -Name $nome -ErrorAction SilentlyContinue

    if (-not $svc) {
        $linhas += [PSCustomObject]@{
            Servico  = $nome
            Estado   = "ausente"
            NoBoot   = "-"
            Portas   = "-"
            AtivoHa  = "nao instalado"
        }
        $problemas++
        continue
    }

    # rodando?
    if ($svc.Status -eq "Running") {
        $estado = "ativo"
    } else {
        $estado = "PARADO"
        $problemas++
    }

    # sobe no boot?
    $wmi = Get-CimInstance Win32_Service -Filter "Name='$($svc.Name)'" -ErrorAction SilentlyContinue
    $boot = if ($wmi) { $wmi.StartMode } else { "?" }
    if ($boot -notin @("Auto", "Automatic")) { $problemas++ }

    # tempo de atividade (via processo dono)
    $tempo = "-"
    $portas = "-"
    $procId = if ($wmi) { $wmi.ProcessId } else { 0 }

    if ($procId -and $procId -ne 0) {
        $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
        if ($proc) {
            $inicio = $null
            try { $inicio = $proc.StartTime } catch { $inicio = $null }

            if ($inicio) {
                $seg = [int]((New-TimeSpan -Start $inicio -End (Get-Date)).TotalSeconds)
                $tempo = if     ($seg -ge 86400) { "$([int]($seg/86400))d" }
                         elseif ($seg -ge 3600)  { "$([int]($seg/3600))h" }
                         elseif ($seg -ge 60)    { "$([int]($seg/60))min" }
                         else                    { "${seg}s" }
            } else {
                $tempo = "sem acesso"
            }
        }

        $p = Get-NetTCPConnection -State Listen -OwningProcess $procId -ErrorAction SilentlyContinue |
             ForEach-Object { $_.LocalPort } | Sort-Object -Unique
        if ($p) { $portas = $p -join "," }
    }

    $linhas += [PSCustomObject]@{
        Servico  = $svc.Name
        Estado   = $estado
        NoBoot   = $boot
        Portas   = $portas
        AtivoHa  = $tempo
    }
}

$linhas | Format-Table -AutoSize

if ($problemas -eq 0) {
    Write-Host "Tudo certo: todos ativos e com inicio automatico."
    exit 0
} else {
    Write-Host "$problemas ponto(s) de atencao acima (PARADO, ausente ou fora do boot)."
    exit 1
}