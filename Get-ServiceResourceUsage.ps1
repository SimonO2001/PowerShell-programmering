<#
.SYNOPSIS
  Viser ressourceforbrug for kørende Windows-tjenester.

.DESCRIPTION
  Scriptet:
  - Henter alle kørende services via WMI (Win32_Service)
  - Knytter hver service til proces (ProcessId)
  - Henter CPU- og hukommelsesforbrug via Get-Process
  - Sorterer efter CPU-forbrug (mest ressourcekrævende øverst)
  - Viser en tabel i konsollen
  - Gemmer resultatet i en logfil med tidsstempel i filnavnet

.PARAMETER Top
  Antal øverste (mest tunge) tjenester der skal vises.
  Hvis 0 eller udeladt, vises alle.
#>

param(
    [Parameter(Mandatory = $false)]
    [ValidateRange(0,5000)]
    [int] $Top = 0
)

# Tjek OS, så scriptet ikke “kører videre” på Linux
if (-not $IsWindows) {
    Write-Error "Dette script er lavet til Windows (Win32_Service / WMI) og kan ikke køre på Linux."
    return
}

# 1. Hent alle kørende services via WMI (Win32_Service)
$runningServices = Get-WmiObject Win32_Service |
    Where-Object { $_.State -eq 'Running' -and $_.ProcessId -ne 0 }

# 2. Byg liste med service + procesinfo
$results = foreach ($svc in $runningServices) {
    $procId = $svc.ProcessId

    # Hent processen
    $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
    if (-not $proc) {
        continue
    }

    # CPU her er akkumuleret CPU-tid i sekunder
    $cpuSeconds = $proc.CPU

    # WorkingSet64 i bytes → til MB
    $memoryMB = [math]::Round($proc.WorkingSet64 / 1MB, 2)

    [PSCustomObject]@{
        ServiceName = $svc.Name
        ProcessId   = $procId
        CPU         = $cpuSeconds
        MemoryMB    = $memoryMB
    }
}

# 3. Sorter efter CPU (faldende)
$sorted = $results | Sort-Object -Property CPU -Descending

# 4. Top-parameter (hvis angivet)
if ($Top -gt 0) {
    $sorted = $sorted | Select-Object -First $Top
}

# 5. Logfil med tidsstempel
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$logFile   = ".\ServiceUsage_$timestamp.log"

# 6. Vis tabel og skriv til log
$sorted |
    Select-Object ServiceName, ProcessId, CPU, MemoryMB |
    Format-Table -AutoSize |
    Tee-Object -FilePath $logFile

Write-Host ""
Write-Host "Resultat gemt i: $logFile" -ForegroundColor Green
