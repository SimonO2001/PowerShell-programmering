<#
    UserManagement.ps1

    Formål:
    - Simpel brugerhåndtering i PowerShell til træning i:
      * Functions / Cmdlets
      * Pipeline
      * CmdletBinding og common parameters (-Verbose, -WhatIf, -Confirm)
      * JSON import/export
      * Git / source control

    Dækker:
    - Øvelse 1.1 (grundlæggende CRUD)
    - Øvelse 2 (avanceret CmdletBinding + pipeline + JSON)
#>

# Sørg for at vores globale brugerliste findes
if (-not $Global:Users) {
    $Global:Users = @()
}

###########################################################
# Add-User (alias: New-User)
###########################################################
function Add-User {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [string] $Name,

        [Parameter(Mandatory, Position = 1, ValueFromPipelineByPropertyName)]
        [ValidateRange(1, 120)]
        [int] $Age
    )

    begin {
        Write-Verbose "Starter Add-User..."
    }
    process {
        # Tjek om brugeren allerede findes
        $existing = $Global:Users | Where-Object { $_.Name -eq $Name }
        if ($existing) {
            Write-Error "Bruger '$Name' findes allerede." -ErrorAction Stop
        }

        # Opret brugerobjekt
        $user = [PSCustomObject]@{
            Name = $Name
            Age  = $Age
        }

        # Tilføj til global liste
        $Global:Users += $user

        Write-Verbose "Bruger oprettet: $Name ($Age år)"
        # Outputter objektet, så det kan bruges i pipeline
        $user
    }
    end {
        Write-Verbose "Add-User færdig."
    }
}

# Alias så syntaks fra opgaven virker:
Set-Alias -Name New-User -Value Add-User


###########################################################
# Get-User (læser brugere)
###########################################################
function Get-User {
    [CmdletBinding()]
    param(
        [Parameter(Position = 0,
                   ValueFromPipeline        = $true,
                   ValueFromPipelineByPropertyName = $true)]
        [string[]] $Name
    )

    begin {
        Write-Verbose "Starter Get-User..."
    }
    process {
        # Hvis der gives navne → filtrér
        if ($Name) {
            foreach ($n in $Name) {
                # Understøt wildcards, fx "P*"
                $pattern = $n
                $matches = $Global:Users | Where-Object { $_.Name -like $pattern }

                if (-not $matches) {
                    Write-Verbose "Ingen brugere matchede '$pattern'."
                }

                $matches
            }
        }
        else {
            # Ingen navn → returnér alle brugere
            $Global:Users
        }
    }
    end {
        Write-Verbose "Get-User færdig."
    }
}


###########################################################
# Set-User (alias: Update-User)
###########################################################
function Set-User {
    [CmdletBinding()]
    param(
        # Kan tage Navn direkte eller via pipeline-objekt med Name-property
        [Parameter(ValueFromPipeline = $true,
                   ValueFromPipelineByPropertyName = $true)]
        [string] $Name,

        [Parameter(Mandatory)]
        [ValidateRange(1, 120)]
        [int] $Age
    )

    begin {
        Write-Verbose "Starter Set-User..."
    }
    process {
        if (-not $Name) {
            Write-Error "Der blev ikke angivet noget navn til Set-User."
            return
        }

        $user = $Global:Users | Where-Object { $_.Name -eq $Name }

        if (-not $user) {
            Write-Error "Bruger '$Name' blev ikke fundet."
            return
        }

        $oldAge   = $user.Age
        $user.Age = $Age

        Write-Verbose "Opdaterer '$Name': Age $oldAge → $Age"
        $user
    }
    end {
        Write-Verbose "Set-User færdig."
    }
}

# Alias så “Update-User” stadig kan bruges som i øvelse 1.1
Set-Alias -Name Update-User -Value Set-User


###########################################################
# Remove-User
###########################################################
function Remove-User {
    [CmdletBinding(SupportsShouldProcess = $true,
                   ConfirmImpact       = 'Medium')]
    param(
        [Parameter(Mandatory,
                   Position = 0,
                   ValueFromPipeline        = $true,
                   ValueFromPipelineByPropertyName = $true)]
        [string[]] $Name
    )

    begin {
        Write-Verbose "Starter Remove-User..."
    }
    process {
        foreach ($n in $Name) {
            $targets = $Global:Users | Where-Object { $_.Name -eq $n }

            if (-not $targets) {
                Write-Warning "Bruger '$n' blev ikke fundet."
                continue
            }

            foreach ($t in $targets) {
                # WhatIf / Confirm håndteres automatisk her
                if ($PSCmdlet.ShouldProcess($t.Name, "Remove user")) {
                    $Global:Users = $Global:Users |
                        Where-Object { $_.Name -ne $t.Name }

                    Write-Verbose "Bruger '$($t.Name)' er fjernet."
                }
            }
        }
    }
    end {
        Write-Verbose "Remove-User færdig."
    }
}


###########################################################
# Export-Users (eksporter til JSON-fil)
###########################################################
function Export-Users {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    begin {
        Write-Verbose "Starter Export-Users..."
    }
    process {
        $dir = Split-Path -Path $Path -Parent
        if ($dir -and -not (Test-Path $dir)) {
            Write-Verbose "Opretter mappe: $dir"
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }

        $json = $Global:Users | ConvertTo-Json -Depth 3
        $json | Set-Content -Path $Path -Encoding UTF8

        Write-Verbose "Eksporterede $($Global:Users.Count) brugere til '$Path'."
    }
    end {
        Write-Verbose "Export-Users færdig."
    }
}


###########################################################
# Import-Users (import fra JSON – merge uden overskrivning)
###########################################################
function Import-Users {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    begin {
        Write-Verbose "Starter Import-Users..."
    }
    process {
        if (-not (Test-Path $Path)) {
            Write-Error "Filen '$Path' findes ikke."
            return
        }

        $json = Get-Content -Path $Path -Raw

        try {
            $imported = $json | ConvertFrom-Json
        }
        catch {
            Write-Error "Kunne ikke parse JSON fra '$Path': $_"
            return
        }

        foreach ($user in $imported) {
            $existing = $Global:Users | Where-Object { $_.Name -eq $user.Name }

            if ($existing) {
                # Må ikke overskrive eksisterende
                Write-Verbose "Springer eksisterende bruger over: $($user.Name)"
                continue
            }

            $newUser = [PSCustomObject]@{
                Name = $user.Name
                Age  = [int]$user.Age
            }

            $Global:Users += $newUser
            Write-Verbose "Importerer ny bruger: $($user.Name)"
        }
    }
    end {
        Write-Verbose "Import-Users færdig."
    }
}
