@{
    # Kritieke groepen en de accounts die er lid van mogen zijn
    KritiekeGroepen = @{
        'Domain Admins'     = @('Administrator')
        'Enterprise Admins' = @('Administrator')
        'Schema Admins'     = @('Administrator')
        'Administrators'    = @('Administrator')
    }

    # Per accounttype de OU waarin die accounts staan
    Accounttypes = @{
        Gewoon     = 'OU=Gebruikers,DC=amina,DC=local'
        Privileged = 'OU=Beheerders,DC=amina,DC=local'
        Service    = 'OU=ServiceAccounts,DC=amina,DC=local'
    }
}
