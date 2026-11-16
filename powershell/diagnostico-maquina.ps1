<#
.SYNOPSIS
    Coleta um diagnóstico de saúde da máquina e classifica cada área como OK, ATENCAO ou CRITICO.

.DESCRIPTION
    Levanta sistema, hardware, disco, memória, pagefile, processos, bateria, inicialização
    e rede, atribui um status a cada área e calcula uma pontuação geral de 0 a 100.

    Somente leitura: o script não altera nada na máquina e não exige privilégio de
    administrador. Útil como primeiro passo de atendimento, antes de decidir o que mexer.

    A verificação de atualizações pendentes usa winget e é lenta (10 a 30 segundos),
    por isso fica fora da execução padrão.

.PARAMETER ComputerName
    Máquina a inspecionar. Padrão: a máquina local. Para consulta remota é necessário
    WinRM habilitado no destino e permissão administrativa nele.

.PARAMETER IncluirAtualizacoes
    Inclui a contagem de atualizações pendentes no winget. Só funciona localmente.

.PARAMETER Json
    Devolve um objeto JSON em vez do relatório colorido. Use para anexar em chamado
    ou alimentar outra ferramenta.

.EXAMPLE
    .\diagnostico-maquina.ps1

    Relatório da máquina local.

.EXAMPLE
    .\diagnostico-maquina.ps1 -IncluirAtualizacoes

    Inclui a checagem de atualizações pendentes.

.EXAMPLE
    .\diagnostico-maquina.ps1 -ComputerName "PC-FINANCEIRO-02"

    Diagnóstico de uma máquina remota.

.EXAMPLE
    .\diagnostico-maquina.ps1 -Json | Out-File diagnostico.json -Encoding utf8

    Salva o resultado para anexar em chamado.

.NOTES
    Requer PowerShell 5.1 ou superior.

    O desgaste real da bateria (capacidade máxima atual contra a de fábrica) NÃO é
    exposto pela classe Win32_Battery. Para isso use:

        powercfg /batteryreport /output "$env:TEMP\bateria.html"

    e abra o arquivo gerado.
#>

[CmdletBinding()]
param(
    [string]$ComputerName = $env:COMPUTERNAME,
    [switch]$IncluirAtualizacoes,
    [switch]$Json
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Funções auxiliares
# ---------------------------------------------------------------------------

function Get-StatusPorFaixa {
    <#
        Classifica um valor em OK / ATENCAO / CRITICO.
        Use -Invertido quando valores MAIORES forem piores (ex.: dias sem reiniciar).
    #>
    param(
        [Parameter(Mandatory)][double]$Valor,
        [Parameter(Mandatory)][double]$LimiteAtencao,
        [Parameter(Mandatory)][double]$LimiteCritico,
        [switch]$Invertido
    )

    if ($Invertido) {
        if ($Valor -ge $LimiteCritico) { return 'CRITICO' }
        if ($Valor -ge $LimiteAtencao) { return 'ATENCAO' }
        return 'OK'
    }

    if ($Valor -lt $LimiteCritico) { return 'CRITICO' }
    if ($Valor -lt $LimiteAtencao) { return 'ATENCAO' }
    return 'OK'
}

function Write-Linha {
    param(
        [Parameter(Mandatory)][string]$Area,
        [Parameter(Mandatory)][string]$Status,
        [Parameter(Mandatory)][string]$Detalhe
    )

    switch ($Status) {
        'OK'      { $cor = 'Green';  $marca = '[ OK ]' }
        'ATENCAO' { $cor = 'Yellow'; $marca = '[ !! ]' }
        'CRITICO' { $cor = 'Red';    $marca = '[ XX ]' }
        default   { $cor = 'Gray';   $marca = '[ -- ]' }
    }

    Write-Host $marca -ForegroundColor $cor -NoNewline
    Write-Host ('  {0,-14}' -f $Area) -NoNewline
    Write-Host $Detalhe
}

# ---------------------------------------------------------------------------
# Sessão CIM
# ---------------------------------------------------------------------------

$ehLocal = ($ComputerName -eq $env:COMPUTERNAME) -or ($ComputerName -eq 'localhost')

try {
    if ($ehLocal) {
        $cim = New-CimSession -ErrorAction Stop
    }
    else {
        $cim = New-CimSession -ComputerName $ComputerName -ErrorAction Stop
    }
}
catch {
    Write-Error "Nao foi possivel abrir sessao CIM em '$ComputerName'. Verifique se a maquina esta online e com WinRM habilitado. Detalhe: $($_.Exception.Message)"
    exit 1
}

$resultado = [ordered]@{}
$areas     = [ordered]@{}

try {

    # -----------------------------------------------------------------------
    # Sistema e tempo ligado
    # -----------------------------------------------------------------------

    $so      = Get-CimInstance Win32_OperatingSystem -CimSession $cim
    $uptime  = (Get-Date) - $so.LastBootUpTime
    $dias    = [math]::Round($uptime.TotalDays, 1)

    $resultado['Computador']       = $ComputerName
    $resultado['SistemaOperacional'] = $so.Caption
    $resultado['Versao']           = $so.Version
    $resultado['UltimoBoot']       = $so.LastBootUpTime
    $resultado['DiasLigado']       = $dias

    # Mais de 7 dias merece atencao; mais de 30, acao.
    $areas['Manutencao'] = @{
        Status  = Get-StatusPorFaixa -Valor $dias -LimiteAtencao 7 -LimiteCritico 30 -Invertido
        Detalhe = "{0} dias sem reiniciar" -f $dias
    }

    # -----------------------------------------------------------------------
    # Hardware
    # -----------------------------------------------------------------------

    $pc = Get-CimInstance Win32_ComputerSystem -CimSession $cim

    $resultado['Fabricante'] = $pc.Manufacturer
    $resultado['Modelo']     = $pc.Model
    $resultado['RamTotalGB'] = [math]::Round($pc.TotalPhysicalMemory / 1GB, 1)

    # Pentes instalados e limite da placa, para avaliar upgrade.
    $pentes = Get-CimInstance Win32_PhysicalMemory -CimSession $cim
    $resultado['Pentes'] = @(
        $pentes | ForEach-Object {
            [ordered]@{
                Slot     = $_.DeviceLocator
                GB       = [math]::Round($_.Capacity / 1GB, 1)
                MHz      = $_.Speed
                Fabricante = $_.Manufacturer
            }
        }
    )

    # MaxCapacityEx vem em KB, nao em bytes.
    $array = Get-CimInstance Win32_PhysicalMemoryArray -CimSession $cim | Select-Object -First 1
    if ($array) {
        $resultado['SlotsTotais']    = $array.MemoryDevices
        $resultado['RamMaximaGB']    = [math]::Round($array.MaxCapacityEx / 1MB, 0)
    }

    # -----------------------------------------------------------------------
    # Disco
    # -----------------------------------------------------------------------

    $discos = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -CimSession $cim
    $listaDiscos = @()
    $piorPercentual = 100.0

    foreach ($d in $discos) {
        if ($d.Size -eq 0) { continue }
        $pct = [math]::Round(($d.FreeSpace / $d.Size) * 100, 1)
        if ($pct -lt $piorPercentual) { $piorPercentual = $pct }

        $listaDiscos += [ordered]@{
            Unidade      = $d.DeviceID
            LivreGB      = [math]::Round($d.FreeSpace / 1GB, 1)
            TotalGB      = [math]::Round($d.Size / 1GB, 1)
            PercentLivre = $pct
        }
    }

    $resultado['Discos'] = $listaDiscos

    # Abaixo de 20% livre pede atencao; abaixo de 10%, acao.
    $areas['Disco'] = @{
        Status  = Get-StatusPorFaixa -Valor $piorPercentual -LimiteAtencao 20 -LimiteCritico 10
        Detalhe = "{0}% livre na unidade mais cheia" -f $piorPercentual
    }

    # -----------------------------------------------------------------------
    # Saude fisica do disco
    # -----------------------------------------------------------------------

    try {
        $fisicos = Get-PhysicalDisk -CimSession $cim -ErrorAction Stop
        $saude   = @($fisicos | ForEach-Object { "$($_.FriendlyName): $($_.HealthStatus)" })
        $problema = @($fisicos | Where-Object { $_.HealthStatus -ne 'Healthy' }).Count

        $resultado['SaudeDisco'] = $saude

        if ($problema -gt 0) { $st = 'CRITICO' } else { $st = 'OK' }
        $areas['SaudeDisco'] = @{
            Status  = $st
            Detalhe = ($saude -join ' | ')
        }
    }
    catch {
        # Get-PhysicalDisk depende do modulo Storage, ausente em Windows antigo.
        $resultado['SaudeDisco'] = 'Indisponivel'
        $areas['SaudeDisco'] = @{ Status = 'DESCONHECIDO'; Detalhe = 'Modulo Storage indisponivel' }
    }

    # -----------------------------------------------------------------------
    # Memoria
    #
    # ATENCAO: FreePhysicalMemory e TotalVisibleMemorySize vem em KB.
    # Para converter em GB divide-se por 1MB (1.048.576), nao por 1GB.
    # -----------------------------------------------------------------------

    $livreGB = [math]::Round($so.FreePhysicalMemory / 1MB, 2)
    $totalGB = [math]::Round($so.TotalVisibleMemorySize / 1MB, 2)
    $pctLivre = [math]::Round(($livreGB / $totalGB) * 100, 1)

    $resultado['MemoriaLivreGB']   = $livreGB
    $resultado['MemoriaTotalGB']   = $totalGB
    $resultado['MemoriaPercentLivre'] = $pctLivre

    $areas['Memoria'] = @{
        Status  = Get-StatusPorFaixa -Valor $pctLivre -LimiteAtencao 20 -LimiteCritico 10
        Detalhe = "{0} GB livres de {1} GB ({2}%)" -f $livreGB, $totalGB, $pctLivre
    }

    # -----------------------------------------------------------------------
    # Pagefile
    #
    # Uso alto aqui e o sinal mais honesto de falta de RAM: significa que o
    # sistema ja esta empurrando memoria para o disco.
    # -----------------------------------------------------------------------

    $pf = Get-CimInstance Win32_PageFileUsage -CimSession $cim | Select-Object -First 1
    if ($pf) {
        $resultado['PagefileUsoMB']  = $pf.CurrentUsage
        $resultado['PagefilePicoMB'] = $pf.PeakUsage

        if ($pf.CurrentUsage -gt 2048)    { $st = 'CRITICO' }
        elseif ($pf.CurrentUsage -gt 512) { $st = 'ATENCAO' }
        else                              { $st = 'OK' }

        $areas['Pagefile'] = @{
            Status  = $st
            Detalhe = "{0} MB em uso (pico {1} MB)" -f $pf.CurrentUsage, $pf.PeakUsage
        }
    }

    # -----------------------------------------------------------------------
    # Carga de CPU e processos
    #
    # Usa Win32_Process em vez de Get-Process para funcionar remotamente.
    # -----------------------------------------------------------------------

    $cpu = Get-CimInstance Win32_Processor -CimSession $cim |
           Measure-Object -Property LoadPercentage -Average

    if ($null -eq $cpu.Average) { $cargaCpu = 0 }
    else { $cargaCpu = [math]::Round($cpu.Average, 0) }

    $resultado['CpuPercentual'] = $cargaCpu

    if ($cargaCpu -ge 80)    { $st = 'CRITICO' }
    elseif ($cargaCpu -ge 50) { $st = 'ATENCAO' }
    else                      { $st = 'OK' }

    $areas['CPU'] = @{ Status = $st; Detalhe = "{0}% de carga agora" -f $cargaCpu }

    # Win32_Process e uma consulta cara: busca uma vez so e reaproveita.
    $todosProcessos = @(Get-CimInstance Win32_Process -CimSession $cim)

    $resultado['TotalProcessos'] = $todosProcessos.Count
    $resultado['TopMemoria'] = @(
        $todosProcessos |
            Sort-Object WorkingSetSize -Descending |
            Select-Object -First 8 |
            ForEach-Object {
                [ordered]@{
                    Nome = $_.Name
                    MB   = [math]::Round($_.WorkingSetSize / 1MB, 0)
                }
            }
    )

    # -----------------------------------------------------------------------
    # Bateria (apenas notebooks)
    # -----------------------------------------------------------------------

    $bateria = Get-CimInstance Win32_Battery -CimSession $cim | Select-Object -First 1
    if ($bateria) {
        $carga = $bateria.EstimatedChargeRemaining
        $resultado['BateriaCarga'] = $carga

        # Observacao: isto e CARGA, nao desgaste. Desgaste exige powercfg.
        if ($carga -lt 20)    { $st = 'ATENCAO' } else { $st = 'OK' }

        $areas['Bateria'] = @{
            Status  = $st
            Detalhe = "{0}% de carga (desgaste exige powercfg /batteryreport)" -f $carga
        }
    }
    else {
        $resultado['BateriaCarga'] = $null
    }

    # -----------------------------------------------------------------------
    # Inicializacao
    # -----------------------------------------------------------------------

    $inicializacao = Get-CimInstance Win32_StartupCommand -CimSession $cim
    $qtd = @($inicializacao).Count

    $resultado['ItensInicializacao'] = @($inicializacao | ForEach-Object { $_.Name })
    $resultado['QtdInicializacao']   = $qtd

    if ($qtd -ge 15)    { $st = 'CRITICO' }
    elseif ($qtd -ge 8) { $st = 'ATENCAO' }
    else                { $st = 'OK' }

    $areas['Inicializacao'] = @{ Status = $st; Detalhe = "{0} itens sobem com o Windows" -f $qtd }

    # -----------------------------------------------------------------------
    # Rede
    # -----------------------------------------------------------------------

    $adaptadores = Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=True' -CimSession $cim
    $resultado['Rede'] = @(
        $adaptadores | ForEach-Object {
            [ordered]@{
                Descricao = $_.Description
                IP        = @($_.IPAddress) -join ', '
                Gateway   = @($_.DefaultIPGateway) -join ', '
                DNS       = @($_.DNSServerSearchOrder) -join ', '
            }
        }
    )

    # -----------------------------------------------------------------------
    # Atualizacoes pendentes (opcional, lento, apenas local)
    # -----------------------------------------------------------------------

    if ($IncluirAtualizacoes) {
        if (-not $ehLocal) {
            Write-Warning 'A checagem de atualizacoes so funciona na maquina local. Etapa ignorada.'
        }
        elseif (Get-Command winget -ErrorAction SilentlyContinue) {
            $saidaWinget = winget upgrade 2>$null
            # Linhas de cabecalho e rodape nao sao pacotes; a contagem e aproximada.
            $pendentes = @($saidaWinget | Select-String -Pattern '^\S.*\s+\S+\s+\S+\s+\S+\s+winget$').Count
            $resultado['AtualizacoesPendentes'] = $pendentes

            if ($pendentes -ge 15)   { $st = 'CRITICO' }
            elseif ($pendentes -ge 5) { $st = 'ATENCAO' }
            else                      { $st = 'OK' }

            $areas['Atualizacoes'] = @{
                Status  = $st
                Detalhe = "{0} pacotes desatualizados no winget" -f $pendentes
            }
        }
        else {
            Write-Warning 'winget nao encontrado. Etapa ignorada.'
        }
    }

    # -----------------------------------------------------------------------
    # Pontuacao geral
    # -----------------------------------------------------------------------

    $nota = 100
    foreach ($a in $areas.Values) {
        if ($a.Status -eq 'ATENCAO') { $nota -= 8 }
        if ($a.Status -eq 'CRITICO') { $nota -= 18 }
    }
    if ($nota -lt 0) { $nota = 0 }

    if ($nota -ge 90)    { $veredito = 'Excelente' }
    elseif ($nota -ge 75) { $veredito = 'Bom' }
    elseif ($nota -ge 60) { $veredito = 'Regular' }
    else                  { $veredito = 'Precisa de atencao' }

    $resultado['Pontuacao'] = $nota
    $resultado['Veredito']  = $veredito
    $resultado['Areas']     = $areas
    $resultado['ColetadoEm'] = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'

    # -----------------------------------------------------------------------
    # Saida
    # -----------------------------------------------------------------------

    if ($Json) {
        $resultado | ConvertTo-Json -Depth 6
    }
    else {
        Write-Host ''
        Write-Host ('  Diagnostico - {0}' -f $ComputerName) -ForegroundColor Cyan
        Write-Host ('  {0} ({1})' -f $so.Caption, $pc.Model) -ForegroundColor DarkGray
        Write-Host ('  Nota: {0}/100 - {1}' -f $nota, $veredito) -ForegroundColor Cyan
        Write-Host ''

        foreach ($chave in $areas.Keys) {
            Write-Linha -Area $chave -Status $areas[$chave].Status -Detalhe $areas[$chave].Detalhe
        }

        Write-Host ''
        Write-Host '  Processos que mais consomem memoria' -ForegroundColor DarkGray
        foreach ($p in $resultado['TopMemoria']) {
            Write-Host ('    {0,-28} {1,6} MB' -f $p.Nome, $p.MB)
        }

        Write-Host ''
        Write-Host '  Memoria instalada' -ForegroundColor DarkGray
        foreach ($p in $resultado['Pentes']) {
            Write-Host ('    {0,-16} {1,4} GB  {2} MHz  {3}' -f $p.Slot, $p.GB, $p.MHz, $p.Fabricante)
        }
        if ($resultado.Contains('RamMaximaGB')) {
            Write-Host ('    Limite da placa: {0} GB em {1} slot(s)' -f $resultado['RamMaximaGB'], $resultado['SlotsTotais'])
        }

        Write-Host ''
        Write-Host ('  Coletado em {0}' -f $resultado['ColetadoEm']) -ForegroundColor DarkGray
        Write-Host ''
    }
}
finally {
    if ($cim) { Remove-CimSession -CimSession $cim -ErrorAction SilentlyContinue }
}
