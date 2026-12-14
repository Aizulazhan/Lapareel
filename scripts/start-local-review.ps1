param([switch]$Once, [switch]$Check)
$ErrorActionPreference = 'Stop'
$reviewRoot = Split-Path -Parent $PSScriptRoot
if ($Check) {
    & node (Join-Path $reviewRoot 'functions/local-review.js') --check
    exit $LASTEXITCODE
}
Write-Host 'Use a Gemini API key from an unbilled project for free-tier testing.'
Write-Host 'The key is kept only for this process and is not saved to a file.'
$reviewKey = Read-Host 'Paste your Gemini API key (hidden)' -AsSecureString
$reviewKeyPointer = [IntPtr]::Zero
$reviewPreviousKey = $env:GEMINI_API_KEY
try {
    $reviewKeyPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($reviewKey)
    $env:GEMINI_API_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($reviewKeyPointer)
    $reviewArguments = @((Join-Path $reviewRoot 'functions/local-review.js'))
    if ($Once) { $reviewArguments += '--once' }
    & node @reviewArguments
    $reviewExitCode = $LASTEXITCODE
} finally {
    $env:GEMINI_API_KEY = $reviewPreviousKey
    if ($reviewKeyPointer -ne [IntPtr]::Zero) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($reviewKeyPointer)
    }
    $reviewKey.Dispose()
}
exit $reviewExitCode
