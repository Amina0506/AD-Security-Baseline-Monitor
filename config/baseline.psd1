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
        Regular    = 'OU=Gebruikers,DC=amina,DC=local'
        Privileged = 'OU=Beheerders,DC=amina,DC=local'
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
}
