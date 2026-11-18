<#
.SYNOPSIS
    Gera um relatório .txt de diagnóstico de rede da máquina, pronto para anexar em chamado.

.DESCRIPTION
    Coleta sistema, adaptadores, ipconfig /all, IP/gateway/DNS (com alertas de APIPA,
    gateway ou DNS ausente), rotas, testes de conectividade (gateway, 8.8.8.8, DNS e
    TCP 443), proxy WinHTTP x WinINET, perfil de rede e firewall, portas em escuta,
    cache DNS e unidades de rede mapeadas.

    Somente leitura: não altera nada na máquina. Sem administrador alguns dados podem faltar.

.PARAMETER Destino
    Pasta onde o relatório será gravado. Se omitido, procura automaticamente a
    primeira pasta gravável entre: pasta do script, Downloads, Área de Trabalho
    e TEMP. Assim nunca falha ao rodar de pastas protegidas (ex.: System32).

.PARAMETER Chamado
    Número do chamado, usado no nome do arquivo e no cabeçalho do relatório.

.EXAMPLE
    .\coleta-diagnostico-rede.ps1

.EXAMPLE
    .\coleta-diagnostico-rede.ps1 -Destino "D:\coletas" -Chamado "1041"

.NOTES
    Se a execução for bloqueada:
    powershell -ExecutionPolicy Bypass -File .\coleta-diagnostico-rede.ps1
#>

param(
    [string]$Destino = "",
    [string]$Chamado = ""
)

$PastaDoScript = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($PastaDoScript)) { $PastaDoScript = (Get-Location).Path }

function Invoke-Coleta {
    param([string]$Destino, [string]$Chamado)

    # ---- onde salvar -------------------------------------------------------
    # Descobre uma pasta gravavel. Se -Destino nao foi informado, tenta em
    # ordem: pasta do script, Downloads, Area de Trabalho e, por fim, TEMP.
    # Isso evita o erro de "acesso negado" ao rodar de pastas protegidas
    # (ex.: C:\Windows\System32) ou ao colar a funcao direto no console.
    function Test-PastaGravavel {
        param([string]$Pasta)
        if ([string]::IsNullOrWhiteSpace($Pasta)) { return $false }
        if (-not (Test-Path $Pasta)) { return $false }
        try {
            $teste = Join-Path $Pasta (".coleta_write_test_{0}" -f ([guid]::NewGuid().ToString('N')))
            [System.IO.File]::WriteAllText($teste, 'x')
            Remove-Item $teste -Force -ErrorAction SilentlyContinue
            return $true
        } catch { return $false }
    }

    if ([string]::IsNullOrWhiteSpace($Destino)) {
        $candidatas = @(
            $script:PastaDoScript,
            (Join-Path $env:USERPROFILE 'Downloads'),
            [Environment]::GetFolderPath('Desktop'),
            $env:TEMP
        )
        $Destino = $candidatas | Where-Object { Test-PastaGravavel $_ } | Select-Object -First 1

        if ([string]::IsNullOrWhiteSpace($Destino)) {
            Write-Host "Nao encontrei nenhuma pasta gravavel automaticamente."
            Write-Host "Use -Destino para apontar uma pasta onde voce tenha permissao de escrita."
            return
        }
    }
    else {
        # Usuario informou a pasta: cria se nao existir e valida a escrita.
        if (-not (Test-Path $Destino)) {
            try {
                New-Item -ItemType Directory -Path $Destino -Force -ErrorAction Stop | Out-Null
            } catch {
                Write-Host "Nao foi possivel criar a pasta de destino: $Destino"
                Write-Host "Motivo: $($_.Exception.Message)"
                return
            }
        }
        if (-not (Test-PastaGravavel $Destino)) {
            Write-Host "Sem permissao de escrita em: $Destino"
            Write-Host "Use -Destino para apontar outra pasta."
            return
        }
    }

    Write-Host "Pasta de destino: $Destino"

    $carimbo = Get-Date -Format "yyyy-MM-dd_HHmm"
    $nome    = "rede_$($env:COMPUTERNAME)_$carimbo"
    if (-not [string]::IsNullOrWhiteSpace($Chamado)) { $nome = "chamado$Chamado`_$nome" }
    $arquivo = Join-Path $Destino "$nome.txt"

    $saida = [System.Collections.Generic.List[string]]::new()

    function Secao {
        param([string]$titulo)
        $saida.Add("")
        $saida.Add("=" * 72)
        $saida.Add("  $titulo")
        $saida.Add("=" * 72)
    }

    function Linha {
        param($conteudo)
        if ($null -eq $conteudo) { $saida.Add("  (sem dados)"); return }
        foreach ($l in @($conteudo)) { $saida.Add("$l") }
    }

    # ---- cabecalho ---------------------------------------------------------
    $saida.Add("RELATORIO DE DIAGNOSTICO DE REDE")
    $saida.Add("Maquina .........: $env:COMPUTERNAME")
    $saida.Add("Usuario .........: $env:USERNAME")
    $saida.Add("Data da coleta ..: $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')")
    if (-not [string]::IsNullOrWhiteSpace($Chamado)) {
        $saida.Add("Chamado .........: $Chamado")
    }

    $admin = ([Security.Principal.WindowsPrincipal] `
              [Security.Principal.WindowsIdentity]::GetCurrent()
             ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $saida.Add("Modo admin ......: $(if ($admin) { 'sim' } else { 'nao (alguns dados podem faltar)' })")

    Write-Host "Coletando dados de rede de $env:COMPUTERNAME ..."

    # ---- 1. sistema --------------------------------------------------------
    Secao "1. SISTEMA"
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        Linha "Sistema .........: $($os.Caption) ($($os.OSArchitecture))"
        Linha "Versao ..........: $($os.Version)"
        Linha "Ligado desde ....: $($os.LastBootUpTime)"
        Linha "Tempo ligado ....: $([math]::Round(((Get-Date) - $os.LastBootUpTime).TotalHours,1)) horas"
        Linha "Dominio/Grupo ...: $((Get-CimInstance Win32_ComputerSystem).Domain)"
    } catch {
        Linha "Nao foi possivel ler os dados do sistema."
    }

    # ---- 2. adaptadores ----------------------------------------------------
    Secao "2. ADAPTADORES DE REDE (estado fisico)"
    try {
        Linha (Get-NetAdapter -ErrorAction Stop |
               Sort-Object Status, Name |
               Format-Table Name, Status, LinkSpeed, MacAddress, InterfaceDescription -AutoSize |
               Out-String -Width 160)
    } catch {
        Linha "Get-NetAdapter indisponivel nesta maquina."
    }

    # ---- 3. ipconfig /all --------------------------------------------------
    Secao "3. CONFIGURACAO IP COMPLETA (ipconfig /all)"
    Linha (ipconfig /all | Out-String -Width 160)

    # ---- 4. resumo do adaptador ativo -------------------------------------
    Secao "4. RESUMO - ADAPTADORES COM IP"
    try {
        $ativos = Get-NetIPConfiguration -ErrorAction Stop |
                  Where-Object { $_.IPv4Address }

        if (-not $ativos) {
            Linha "NENHUM adaptador com IPv4. A maquina esta sem rede."
        }

        foreach ($cfg in $ativos) {
            $ip  = $cfg.IPv4Address.IPAddress
            $gw  = $cfg.IPv4DefaultGateway.NextHop
            $dns = ($cfg.DNSServer | Where-Object { $_.AddressFamily -eq 2 } |
                    Select-Object -ExpandProperty ServerAddresses) -join ", "

            Linha ""
            Linha "Interface .......: $($cfg.InterfaceAlias)"
            Linha "IPv4 ............: $ip/$($cfg.IPv4Address.PrefixLength)"
            Linha "Gateway .........: $(if ($gw) { $gw } else { 'AUSENTE' })"
            Linha "DNS .............: $(if ($dns) { $dns } else { 'AUSENTE' })"

            # alertas que importam no diagnostico
            if ($ip -like "169.254.*") {
                Linha "  >> ALERTA: endereco APIPA. A maquina nao recebeu resposta do DHCP."
            }
            if (-not $gw) {
                Linha "  >> ALERTA: sem gateway. Nao ha saida da rede local."
            }
            if (-not $dns) {
                Linha "  >> ALERTA: sem servidor DNS configurado."
            }
        }
    } catch {
        Linha "Get-NetIPConfiguration indisponivel; use a secao 3."
    }

    # ---- 5. rotas ----------------------------------------------------------
    Secao "5. TABELA DE ROTAS (rotas padrao e principais)"
    try {
        Linha (Get-NetRoute -AddressFamily IPv4 -ErrorAction Stop |
               Where-Object { $_.DestinationPrefix -eq "0.0.0.0/0" -or $_.RouteMetric -lt 100 } |
               Sort-Object RouteMetric |
               Select-Object -First 25 |
               Format-Table DestinationPrefix, NextHop, RouteMetric, InterfaceAlias -AutoSize |
               Out-String -Width 160)
        Linha "Obs.: mais de uma rota 0.0.0.0/0 indica VPN ou segundo gateway ativo."
    } catch {
        Linha (route print -4 | Out-String -Width 160)
    }

    # ---- 6. testes de conectividade ---------------------------------------
    Secao "6. TESTES DE CONECTIVIDADE"

    $gwTeste = $null
    try {
        $gwTeste = (Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } |
                    Select-Object -First 1).IPv4DefaultGateway.NextHop
    } catch { }

    if ($gwTeste) {
        Write-Host "  testando gateway $gwTeste ..."
        $r = Test-Connection -ComputerName $gwTeste -Count 3 -Quiet -ErrorAction SilentlyContinue
        Linha "Gateway ($gwTeste) ..... $(if ($r) { 'RESPONDE' } else { 'NAO RESPONDE' })"
    } else {
        Linha "Gateway ................ nao configurado, teste nao realizado"
    }

    Write-Host "  testando internet ..."
    $r = Test-Connection -ComputerName "8.8.8.8" -Count 3 -Quiet -ErrorAction SilentlyContinue
    Linha "Internet (8.8.8.8) ..... $(if ($r) { 'RESPONDE' } else { 'NAO RESPONDE' })"

    Write-Host "  testando DNS ..."
    try {
        $res = Resolve-DnsName "www.microsoft.com" -ErrorAction Stop | Select-Object -First 1
        $alvo = if ($res.IPAddress) { $res.IPAddress } else { $res.NameHost }
        Linha "DNS (microsoft.com) .... OK -> $alvo"
    } catch {
        Linha "DNS (microsoft.com) .... FALHOU: $($_.Exception.Message)"
    }

    Write-Host "  testando porta 443 ..."
    try {
        $tcp = Test-NetConnection -ComputerName "www.microsoft.com" -Port 443 `
                                  -WarningAction SilentlyContinue -ErrorAction Stop
        Linha "TCP 443 externo ........ $(if ($tcp.TcpTestSucceeded) { 'OK' } else { 'BLOQUEADO ou fora do ar' })"
        if ($tcp.TcpTestSucceeded) {
            Linha "  saiu por ............. $($tcp.InterfaceAlias) ($($tcp.SourceAddress))"
        }
    } catch {
        Linha "TCP 443 externo ........ nao foi possivel testar"
    }

    # ---- 7. proxy ----------------------------------------------------------
    Secao "7. PROXY"
    Linha "-- WinHTTP (servicos do sistema, Windows Update) --"
    Linha (netsh winhttp show proxy | Out-String -Width 160)

    Linha "-- WinINET (navegador, por usuario) --"
    try {
        $reg = Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -ErrorAction Stop
        Linha "ProxyEnable .....: $($reg.ProxyEnable)"
        Linha "ProxyServer .....: $(if ($reg.ProxyServer) { $reg.ProxyServer } else { '(nenhum)' })"
        Linha "AutoConfigURL ...: $(if ($reg.AutoConfigURL) { $reg.AutoConfigURL } else { '(nenhum)' })"
    } catch {
        Linha "Nao foi possivel ler as configuracoes do WinINET."
    }
    Linha ""
    Linha "Obs.: valores diferentes entre WinHTTP e WinINET explicam casos como"
    Linha "      'o navegador funciona mas o Windows Update nao baixa'."

    # ---- 8. firewall -------------------------------------------------------
    Secao "8. FIREWALL E PERFIL DE REDE"
    try {
        Linha (Get-NetConnectionProfile -ErrorAction Stop |
               Format-Table Name, InterfaceAlias, NetworkCategory -AutoSize |
               Out-String -Width 160)
        Linha "Obs.: rede do escritorio classificada como Public aplica regras mais"
        Linha "      restritivas e quebra compartilhamento e descoberta de rede."
    } catch {
        Linha "Get-NetConnectionProfile indisponivel."
    }

    try {
        Linha (Get-NetFirewallProfile -ErrorAction Stop |
               Format-Table Name, Enabled, DefaultInboundAction, DefaultOutboundAction -AutoSize |
               Out-String -Width 160)
    } catch {
        Linha "Get-NetFirewallProfile indisponivel."
    }

    # ---- 9. portas em escuta -----------------------------------------------
    Secao "9. PORTAS EM ESCUTA NESTA MAQUINA"
    try {
        $conns = Get-NetTCPConnection -State Listen -ErrorAction Stop |
                 Sort-Object LocalPort -Unique

        $linhas = foreach ($c in $conns) {
            $proc = try { (Get-Process -Id $c.OwningProcess -ErrorAction Stop).ProcessName }
                    catch { "?" }
            [PSCustomObject]@{
                Porta    = $c.LocalPort
                Endereco = $c.LocalAddress
                Processo = $proc
                PID      = $c.OwningProcess
            }
        }
        Linha ($linhas | Format-Table -AutoSize | Out-String -Width 160)
        Linha "Obs.: endereco 127.0.0.1 significa que o servico so aceita conexao local."
    } catch {
        Linha (netstat -ano | Select-String "LISTENING" | Out-String -Width 160)
    }

    # ---- 10. cache DNS -----------------------------------------------------
    Secao "10. CACHE DNS (entradas com endereco)"
    try {
        Linha (Get-DnsClientCache -ErrorAction Stop |
               Where-Object { $_.Type -eq 1 -and $_.Data } |
               Select-Object -First 40 |
               Format-Table Entry, Data, TimeToLive -AutoSize |
               Out-String -Width 160)
        Linha "Obs.: endereco de outra faixa de rede indica cache velho; ipconfig /flushdns resolve."
    } catch {
        Linha "Get-DnsClientCache indisponivel."
    }

    # ---- 11. unidades de rede ---------------------------------------------
    Secao "11. UNIDADES DE REDE MAPEADAS"
    try {
        $map = Get-CimInstance Win32_NetworkConnection -ErrorAction Stop
        if ($map) {
            Linha ($map | Format-Table LocalName, RemoteName, ConnectionState -AutoSize |
                   Out-String -Width 160)
        } else {
            Linha "Nenhuma unidade de rede mapeada."
        }
    } catch {
        Linha "Nao foi possivel listar as unidades de rede."
    }

    # ---- grava --------------------------------------------------------------
    try {
        $saida | Out-File -FilePath $arquivo -Encoding UTF8 -ErrorAction Stop
        Write-Host ""
        Write-Host "Relatorio gravado em:"
        Write-Host "  $arquivo"
        Write-Host ""
        Write-Host "Nada foi alterado nesta maquina - a coleta e somente leitura."
    } catch {
        Write-Host ""
        Write-Host "NAO foi possivel gravar em $Destino"
        Write-Host "Motivo: $($_.Exception.Message)"
        Write-Host "Use -Destino para apontar outra pasta."
    }
}

Invoke-Coleta -Destino $Destino -Chamado $Chamado
