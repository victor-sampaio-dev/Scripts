<#
.SYNOPSIS
    Lista as portas TCP em escuta na máquina e o processo dono de cada uma.

.PARAMETER Porta
    Filtra por uma porta específica. Sem o parâmetro, lista todas.

.EXAMPLE
    .\portas-em-escuta.ps1

.EXAMPLE
    .\portas-em-escuta.ps1 -Porta 3306

    Descobre qual processo está ocupando a porta 3306.
#>

param([int]$Porta)

$conexoes = Get-NetTCPConnection -State Listen
if ($Porta) { $conexoes = $conexoes | Where-Object { $_.LocalPort -eq $Porta } }

$conexoes | ForEach-Object {
    $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
    [PSCustomObject]@{
        Porta    = $_.LocalPort
        Endereco = $_.LocalAddress
        Processo = if ($p) { $p.ProcessName } else { "-" }
        ProcId   = $_.OwningProcess
    }
} | Sort-Object Porta | Format-Table -AutoSize
