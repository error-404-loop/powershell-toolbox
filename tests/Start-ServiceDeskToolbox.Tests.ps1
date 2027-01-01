#Requires -Modules Pester
<#
.SYNOPSIS
  Pester tests for Start-ServiceDeskToolbox.ps1.

.DESCRIPTION
  These tests dot-source the toolbox so the interactive menu does not
  start, then mock Active Directory cmdlets. They prove that unlock and
  password reset honour -WhatIf, write an audit record, and never send
  a password to the log.
#>

BeforeAll {
    $script:RepoRoot = Split-Path -Parent $PSScriptRoot
    $script:ToolboxPath = Join-Path $script:RepoRoot 'scripts/Start-ServiceDeskToolbox.ps1'
    $script:TestAuditLog = Join-Path $TestDrive 'audit.log'

    foreach ($commandName in @(
            'Get-ADUser',
            'Get-ADComputer',
            'Get-ADDomain',
            'Get-ADDefaultDomainPasswordPolicy',
            'Unlock-ADAccount',
            'Set-ADAccountPassword',
            'Set-ADUser',
            'Get-WinEvent'
        )) {
        if (-not (Get-Command -Name $commandName -ErrorAction SilentlyContinue)) {
            Set-Item -Path "function:script:$commandName" -Value { }
        }
    }

    . $script:ToolboxPath -AuditLogPath $script:TestAuditLog
}

Describe 'Start-ServiceDeskToolbox script' {
    It 'does not start the menu when the script is dot-sourced' {
        $script:DotSourced | Should -Be $true
        Get-Command -Name Show-ServiceDeskMenu -ErrorAction Stop | Should -Not -BeNullOrEmpty
    }

    It 'loads comment-based help for the script' {
        $content = Get-Content -LiteralPath $script:ToolboxPath -Raw
        $content | Should -Match '\.SYNOPSIS'
        $content | Should -Match 'Menu-driven service desk toolbox'
        $content | Should -Match '\.PARAMETER AuditLogPath'
    }

    It 'gives Reset-UserPassword SupportsShouldProcess with ConfirmImpact High' {
        $command = Get-Command -Name Reset-UserPassword
        $command.Parameters.ContainsKey('WhatIf') | Should -Be $true
        $command.Parameters.ContainsKey('Confirm') | Should -Be $true
        $meta = [System.Management.Automation.CommandMetadata]$command
        $meta.SupportsShouldProcess | Should -Be $true
        $meta.ConfirmImpact | Should -Be 'High'
    }

    It 'gives Unlock-User SupportsShouldProcess with ConfirmImpact High' {
        $command = Get-Command -Name Unlock-User
        $command.Parameters.ContainsKey('WhatIf') | Should -Be $true
        $command.Parameters.ContainsKey('Confirm') | Should -Be $true
        $meta = [System.Management.Automation.CommandMetadata]$command
        $meta.SupportsShouldProcess | Should -Be $true
        $meta.ConfirmImpact | Should -Be 'High'
    }
}

Describe 'Unlock-User' {
    BeforeEach {
        $script:ADReady = $true
        if (Test-Path -LiteralPath $script:TestAuditLog) {
            Remove-Item -LiteralPath $script:TestAuditLog -Force
        }

        $script:UnlockLookupCount = 0
        Mock Get-ADUser {
            $script:UnlockLookupCount++
            $locked = $script:UnlockLookupCount -eq 1
            [pscustomobject]@{
                Name           = 'Jane Doe'
                SamAccountName = 'jdoe'
                LockedOut      = $locked
            }
        }
        Mock Unlock-ADAccount { }
    }

    It 'does not call Unlock-ADAccount when -WhatIf is used' {
        $result = Unlock-User -Identity 'jdoe' -WhatIf
        $result.Result | Should -Be 'WhatIf'
        Should -Invoke -CommandName Unlock-ADAccount -Times 0 -Exactly
        $audit = Get-Content -LiteralPath $script:TestAuditLog -Raw
        $audit | Should -Match 'Action=Unlock'
        $audit | Should -Match 'Target=jdoe'
        $audit | Should -Match 'Result=WhatIf'
    }

    It 'unlocks a locked account and writes an audit record' {
        $result = Unlock-User -Identity 'jdoe' -Confirm:$false
        $result.Result | Should -Be 'Success'
        Should -Invoke -CommandName Unlock-ADAccount -Times 1 -Exactly
        $audit = Get-Content -LiteralPath $script:TestAuditLog -Raw
        $audit | Should -Match 'Action=Unlock'
        $audit | Should -Match 'Result=Success'
        $audit | Should -Match 'Operator='
    }

    It 'skips the unlock when the account is not locked' {
        Mock Get-ADUser {
            [pscustomobject]@{
                Name           = 'Jane Doe'
                SamAccountName = 'jdoe'
                LockedOut      = $false
            }
        }

        $result = Unlock-User -Identity 'jdoe' -Confirm:$false
        $result.Result | Should -Be 'Skipped'
        Should -Invoke -CommandName Unlock-ADAccount -Times 0 -Exactly
    }
}

Describe 'Reset-UserPassword' {
    BeforeEach {
        $script:ADReady = $true
        if (Test-Path -LiteralPath $script:TestAuditLog) {
            Remove-Item -LiteralPath $script:TestAuditLog -Force
        }

        Mock Get-ADUser {
            [pscustomobject]@{
                Name           = 'Jane Doe'
                SamAccountName = 'jdoe'
                LockedOut      = $false
            }
        }
        Mock Set-ADAccountPassword { }
        Mock Set-ADUser { }
    }

    It 'does not change the password when -WhatIf is used' {
        $password = ConvertTo-SecureString -String 'TempPassw0rd!' -AsPlainText -Force
        $result = Reset-UserPassword -Identity 'jdoe' -NewPassword $password -WhatIf
        $result.Result | Should -Be 'WhatIf'
        Should -Invoke -CommandName Set-ADAccountPassword -Times 0 -Exactly
        Should -Invoke -CommandName Set-ADUser -Times 0 -Exactly
        $audit = Get-Content -LiteralPath $script:TestAuditLog -Raw
        $audit | Should -Match 'Action=PasswordReset'
        $audit | Should -Match 'Result=WhatIf'
        $audit | Should -Not -Match 'TempPassw0rd!'
    }

    It 'resets the password, forces a change at next logon, and keeps the password out of the audit log' {
        $password = ConvertTo-SecureString -String 'TempPassw0rd!' -AsPlainText -Force
        $result = Reset-UserPassword -Identity 'jdoe' -NewPassword $password -Confirm:$false
        $result.Result | Should -Be 'Success'
        Should -Invoke -CommandName Set-ADAccountPassword -Times 1 -Exactly
        Should -Invoke -CommandName Set-ADUser -Times 1 -Exactly
        $audit = Get-Content -LiteralPath $script:TestAuditLog -Raw
        $audit | Should -Match 'Action=PasswordReset'
        $audit | Should -Match 'Result=Success'
        $audit | Should -Match 'ChangePasswordAtLogon=True'
        $audit | Should -Not -Match 'TempPassw0rd!'
    }

    It 'rejects an empty SecureString without calling AD' {
        $empty = New-Object System.Security.SecureString
        $result = Reset-UserPassword -Identity 'jdoe' -NewPassword $empty -Confirm:$false
        $result | Should -BeNullOrEmpty
        Should -Invoke -CommandName Set-ADAccountPassword -Times 0 -Exactly
    }
}

Describe 'Get-UserStatus' {
    BeforeEach {
        $script:ADReady = $true
        Mock Get-ADUser {
            [pscustomobject]@{
                Name                   = 'Jane Doe'
                SamAccountName         = 'jdoe'
                Enabled                = $true
                LockedOut              = $true
                PasswordLastSet        = (Get-Date).AddDays(-10)
                PasswordNeverExpires   = $false
                PasswordExpired        = $false
                BadLogonCount          = 5
                LastBadPasswordAttempt = Get-Date
                LastLogonDate          = (Get-Date).AddDays(-1)
                AccountExpirationDate  = $null
                Title                  = 'Analyst'
                Department             = 'Finance'
                EmailAddress           = 'jdoe@example.local'
                Manager                = $null
                whenCreated            = (Get-Date).AddYears(-2)
            }
        }
        Mock Get-ADDefaultDomainPasswordPolicy {
            [pscustomobject]@{
                MaxPasswordAge = [TimeSpan]::FromDays(90)
            }
        }
    }

    It 'returns the lookup object for a locked account' {
        $status = Get-UserStatus -Identity 'jdoe'
        $status.Username | Should -Be 'jdoe'
        $status.LockedOut | Should -Be $true
        $status.Department | Should -Be 'Finance'
        $status.PasswordExpires | Should -Not -Be 'Unknown'
    }
}

Describe 'Test-SecureStringEqual' {
    It 'returns true when both SecureStrings contain the same text' {
        $left = ConvertTo-SecureString -String 'SameValue1!' -AsPlainText -Force
        $right = ConvertTo-SecureString -String 'SameValue1!' -AsPlainText -Force
        Test-SecureStringEqual -Left $left -Right $right | Should -Be $true
    }

    It 'returns false when the SecureStrings differ' {
        $left = ConvertTo-SecureString -String 'SameValue1!' -AsPlainText -Force
        $right = ConvertTo-SecureString -String 'Different2!' -AsPlainText -Force
        Test-SecureStringEqual -Left $left -Right $right | Should -Be $false
    }
}
