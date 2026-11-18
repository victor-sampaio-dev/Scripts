<#
.SYNOPSIS
    Encontra (e opcionalmente apaga) logs e arquivos temporários antigos do Windows.

.DESCRIPTION
    Mostra o espaço em disco, varre %TEMP%, %WINDIR%\Temp, %WINDIR%\Logs e
    %LOCALAPPDATA%\Temp em busca de arquivos mais antigos que -Dias, soma o total
    por pasta e lista os 10 maiores.

    Por padrão é somente leitura. Só apaga com -Apagar e depois de digitar SIM.
    Para alcançar Windows\Temp e Windows\Logs, rode como administrador.

.PARAMETER Dias
    Idade mínima, em dias, dos arquivos considerados. Padrão: 7.

.PARAMETER Apagar
    Remove os arquivos encontrados, após confirmação.

.EXAMPLE
    .\limpar-logs-temporarios.ps1

    Só lista, não apaga nada.

.EXAMPLE
    .\limpar-logs-temporarios.ps1 -Dias 30 -Apagar
#>

param(
    [int]$Dias = 7,
    [switch]$Apagar
)

function Formata-Tamanho {
    param([long]$bytes)
    if     ($bytes -ge 1GB) { "{0:N1} GB" -f ($bytes / 1GB) }
    elseif ($bytes -ge 1MB) { "{0:N1} MB" -f ($bytes / 1MB) }
    elseif ($bytes -ge 1KB) { "{0:N1} KB" -f ($bytes / 1KB) }
    else                    { "$bytes B" }
}

function Invoke-Limpeza {
    param([int]$Dias, [bool]$Apagar)

    $limite = (Get-Date).AddDays(-$Dias)

    $locais = @(
        "$env:TEMP",
        "$env:WINDIR\Temp",
        "$env:WINDIR\Logs",
        "$env:LOCALAPPDATA\Temp"
    )

    # --- espaco em disco ----------------------------------------------------
    Write-Host "== Espaco em disco =="
    Get-PSDrive -PSProvider FileSystem |
        Where-Object { $_.Used -gt 0 } |
        ForEach-Object {
            [PSCustomObject]@{
                Unidade  = $_.Name
                Usado    = Formata-Tamanho $_.Used
                Livre    = Formata-Tamanho $_.Free
                PctLivre = "{0:N0}%" -f (100 * $_.Free / ($_.Used + $_.Free))
            }
        } | Format-Table -AutoSize

    # --- coleta -------------------------------------------------------------
    Write-Host "== Procurando itens com mais de $Dias dias =="
    Write-Host ""

    $achados = [System.Collections.Generic.List[object]]::new()

    # %TEMP% e %LOCALAPPDATA%\Temp costumam ser a mesma pasta; evita contar duas vezes
    $locais = $locais | ForEach-Object { $_.TrimEnd("\") } | Sort-Object -Unique

    foreach ($local in $locais) {
        if (-not (Test-Path $local)) {
            Write-Host ("  {0,-45} {1}" -f $local, "nao existe")
            continue
        }

        $itens = @(Get-ChildItem -Path $local -Recurse -File -ErrorAction SilentlyContinue |
                   Where-Object { $_.LastWriteTime -lt $limite })

        if ($itens.Count -gt 0) {
            $soma = ($itens | Measure-Object -Property Length -Sum).Sum
            Write-Host ("  {0,-45} {1,5} itens  {2}" -f $local, $itens.Count, (Formata-Tamanho $soma))
            $itens | ForEach-Object { $achados.Add($_) }
        } else {
            Write-Host ("  {0,-45} {1,5} itens" -f $local, 0)
        }
    }

    Write-Host ""

    if ($achados.Count -eq 0) {
        Write-Host "Nenhum item encontrado. Nada a fazer."
        return
    }

    $total = ($achados | Measure-Object -Property Length -Sum).Sum
    Write-Host "Total: $($achados.Count) arquivo(s), $(Formata-Tamanho $total)"
    Write-Host ""

    # --- maiores ------------------------------------------------------------
    Write-Host "== 10 maiores =="
    $achados | Sort-Object Length -Descending | Select-Object -First 10 |
        ForEach-Object {
            [PSCustomObject]@{
                Tamanho    = Formata-Tamanho $_.Length
                Modificado = $_.LastWriteTime.ToString("yyyy-MM-dd")
                Arquivo    = $_.FullName
            }
        } | Format-Table -AutoSize

    # --- apagar so se pedido ------------------------------------------------
    if (-not $Apagar) {
        Write-Host "Modo somente leitura: nada foi apagado."
        Write-Host "Para apagar: .\osint-limpa-logs.ps1 -Dias $Dias -Apagar"
        return
    }

    $resposta = Read-Host "Confirma a remocao de $($achados.Count) arquivos? (digite SIM)"
    if ($resposta -cne "SIM") {
        Write-Host "Cancelado, nada foi removido."
        return
    }

    $removidos = 0
    $liberado  = 0
    $falhas    = 0

    foreach ($f in $achados) {
        try {
            $tam = $f.Length
            Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop
            $removidos++
            $liberado += $tam
        } catch {
            $falhas++
        }
    }

    Write-Host ""
    Write-Host "Removidos: $removidos  -  Liberado: $(Formata-Tamanho $liberado)"
    if ($falhas -gt 0) {
        Write-Host "$falhas arquivo(s) em uso ou sem permissao nao puderam ser removidos."
        Write-Host "Rode como administrador para alcancar os arquivos de sistema."
    }
}

Invoke-Limpeza -Dias $Dias -Apagar $Apagar.IsPresent
