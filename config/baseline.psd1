@{
    # Check 1: kritieke groepen
    # Kritieke groepen en de accounts die er lid van mogen zijn
    KritiekeGroepen = @{
        'Domain Admins'     = @('Administrator')
        'Enterprise Admins' = @('Administrator')
        'Schema Admins'     = @('Administrator')
        'Administrators'    = @('Administrator')
    }

    # Gebruikt door check 2, 3, 4 en 6
    # Per accounttype de OU waarin die accounts staan
    Accounttypes = @{
        Gewoon     = 'OU=Gebruikers,DC=amina,DC=local'
        Privileged = 'OU=Beheerders,DC=amina,DC=local'
        Service    = 'OU=ServiceAccounts,DC=amina,DC=local'
    }

    # Check 2: accounts die bewust een wachtwoord zonder vervaldatum mogen hebben
    UitzonderingenWachtwoordVerlooptNooit = @(
        @{ Account = 'ben'; Reden = 'Service account voor back-up, wachtwoord wordt handmatig beheerd' }
    )

    # Check 5: verwacht domeinwachtwoordbeleid
    DomeinWachtwoordBeleid = @{
        MinPasswordLength           = 14
        ComplexityEnabled           = $true
        PasswordHistoryCount        = 24
        MaxPasswordAgeDagen         = 42
        MinPasswordAgeDagen         = 1
        LockoutThreshold            = 10
        ReversibleEncryptionEnabled = $false
    }
}
