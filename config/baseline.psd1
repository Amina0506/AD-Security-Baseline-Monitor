@{
    # Check 1: critical groups
    # Critical groups and the accounts that are allowed to be a member
    CriticalGroups = @{
        'Domain Admins'     = @('Administrator')
        'Enterprise Admins' = @('Administrator')
        'Schema Admins'     = @('Administrator')
        'Administrators'    = @('Administrator')
    }

    # Used by checks 2, 3, 4 and 6
    # The OU that holds the accounts of each account type
    AccountTypes = @{
        Regular    = 'OU=StandardUsers,DC=amina,DC=local'
        Privileged = 'OU=Admins,DC=amina,DC=local'
        Service    = 'OU=ServiceAccounts,DC=amina,DC=local'
    }

    # Check 2: accounts that are deliberately allowed to have a password that never expires
    PasswordNeverExpiresExceptions = @(
        @{ Account = 'ben'; Reason = 'Backup service account, password is managed manually' }
    )

    # Check 5: expected domain password policy
    DomainPasswordPolicy = @{
        MinPasswordLength           = 14
        ComplexityEnabled           = $true
        PasswordHistoryCount        = 24
        MaxPasswordAgeDays          = 42
        MinPasswordAgeDays          = 1
        LockoutThreshold            = 10
        ReversibleEncryptionEnabled = $false
    }

    # Check 5: expected fine-grained password policies, per policy name
    FineGrainedPasswordPolicies = @{
        'IT-Admins-Policy' = @{
            AppliesTo                   = @('IT-Admins')
            MinPasswordLength           = 16
            ComplexityEnabled           = $true
            PasswordHistoryCount        = 24
            MaxPasswordAgeDays          = 42
            MinPasswordAgeDays          = 1
            LockoutThreshold            = 10
            ReversibleEncryptionEnabled = $false
        }
    }

    # Check 3: number of days without a logon after which an enabled account counts as inactive
    InactivityDays = @{
        Regular    = 90   # about one quarter without a logon (e.g. leave or illness)
        Privileged = 45   # stricter: an unused admin account is a bigger risk
        Service    = 180  # more lenient: some services only run rarely or periodically
    }

    # Check 4: account settings that must not occur
    # Names of the properties as Get-ADUser returns them. A higher risk for privileged
    # accounts comes from AccountTypes, not from this list.
    UnsafeSettings = @(
        'PasswordNotRequired'     # account does not need a password
        'DoesNotRequirePreAuth'   # Kerberos pre-authentication is disabled
    )

    # Checks 2 and 6: number of days after which an old password raises the risk
    PasswordAgeDays = @{
        Medium = 365   # password unchanged for one year: higher risk
        High   = 730   # password unchanged for two years: even higher risk
    }

    # Check 7: when a computer account counts as inactive or outdated
    # Computers change their password every 30 days by default, so 60 days allows two missed changes.
    ComputerAccounts = @{
        InactivityDays  = 90
        PasswordAgeDays = 60
    }

    # Check 7: accounts that are allowed to have unconstrained delegation
    # Domain controllers have it by default.
    UnconstrainedDelegationExceptions = @(
        'DC01'
    )

    # Risk levels: base level per check. Each extra finding on the same account raises the level by one step
    # (Low -> Medium -> High, never above High).
    RiskLevels = @{
        EscalationPerExtraFinding = 1

        BaseLevel = @{
            CriticalGroups          = 'High'
            PasswordNeverExpires    = 'Low'
            InactiveAccounts        = 'Low'
            UnsafeSettings          = 'Medium'
            PasswordPolicy          = 'Medium'
            SpnAccounts             = 'Medium'
            ComputerAccounts        = 'Medium'
            OuProtection            = 'Low'
            GuestAccount            = 'Medium'
            DisabledInCriticalGroup = 'Medium'
            UnconstrainedDelegation = 'High'
        }
    }

    # Who may run which checks (access control), each role is linked to an AD security group
    AccessControl = @{
        Admin    = @{
            Group  = 'BaselineMonitor-Admins'
            Checks = 'All'
            Repair = $true
        }
        Helpdesk = @{
            Group  = 'BaselineMonitor-Helpdesk'
            Checks = @(
                'InactiveAccounts',
                'ComputerAccounts',
                'PasswordNeverExpires',
                'OuProtection',
                'GuestAccount'
            )
            Repair = $false
        }
    }
}
