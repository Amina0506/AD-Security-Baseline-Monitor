# Load every function file (general, scan, checks and drift). The file name is the function name.
$functionFiles = Get-ChildItem -Path (Join-Path $PSScriptRoot 'functions') -Recurse -Filter *.ps1

foreach ($file in $functionFiles) {
    . $file.FullName
}

# Make all these functions available to the user of the module
Export-ModuleMember -Function $functionFiles.BaseName
