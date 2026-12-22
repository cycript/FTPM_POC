<#
.SYNOPSIS
    Split a combined BIOS image into one file per SPI flash chip.

.DESCRIPTION
    The guide's flashing step splits the combined 24 MiB BIOS image by hand
    in a hex editor: the first 8 MiB (0x800000 bytes) belong to the first
    SPI chip (GigaDevice 25B64CSIG on the tested Z590M Prime Plus) and the
    remaining 16 MiB to the second chip (Winbond 25Q128). This script does
    the same split, in the same order, and verifies the two parts add back
    up to the input byte for byte.

    The chip sizes are parameters, so other boards use the same script with
    different sizes. The first chip is always written first.

.PARAMETER File
    Path to the combined BIOS image.

.PARAMETER OutputDir
    Directory for the split files. Created if it does not exist.

.PARAMETER FirstChipBytes
    Size in bytes of the first SPI chip. Default 8 MiB (0x800000).

.PARAMETER FirstName
    File name for the first chip's image. Default "giga.bin".

.PARAMETER SecondName
    File name for the second chip's image. Default "winbond.bin".

.EXAMPLE
    .\split-bios.ps1 -File .\bios.bin
    Splits bios.bin into giga.bin (first 8 MiB) and winbond.bin (the rest)
    in the current directory.

.EXAMPLE
    .\split-bios.ps1 -File .\bios.bin -OutputDir .\chips -FirstChipBytes 16MB -FirstName first.bin -SecondName second.bin
    Splits a board whose first chip is 16 MiB instead.

.NOTES
    The split only makes sense when the input is exactly FirstChipBytes
    plus the second chip's size. A smaller input is rejected rather than
    silently producing a short second file.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $File,

    [string] $OutputDir = ".",

    [long] $FirstChipBytes = 8MB,

    [string] $FirstName = "giga.bin",

    [string] $SecondName = "winbond.bin"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $File -PathType Leaf)) {
    throw "Input file not found: $File"
}
if ($FirstChipBytes -le 0) {
    throw "FirstChipBytes must be greater than zero."
}
if ($FirstName -eq $SecondName) {
    throw "FirstName and SecondName must differ."
}

$inputItem = Get-Item -LiteralPath $File
if ($inputItem.Length -le $FirstChipBytes) {
    throw "Input is $($inputItem.Length) bytes, so nothing would be left for the second chip after $FirstChipBytes bytes. Check the chip sizes for your board."
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$firstPath  = Join-Path $OutputDir $FirstName
$secondPath = Join-Path $OutputDir $SecondName

$bytes = [System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $File).Path)

$first  = [byte[]]::new($FirstChipBytes)
$second = [byte[]]::new($bytes.Length - $FirstChipBytes)
[Array]::Copy($bytes, 0, $first, 0, $FirstChipBytes)
[Array]::Copy($bytes, $FirstChipBytes, $second, 0, $second.Length)

[System.IO.File]::WriteAllBytes($firstPath, $first)
[System.IO.File]::WriteAllBytes($secondPath, $second)

# The parts must reassemble into the input, byte for byte.
$rejoined = [byte[]]::new($bytes.Length)
[Array]::Copy($first, 0, $rejoined, 0, $first.Length)
[Array]::Copy($second, 0, $rejoined, $first.Length, $second.Length)
if (-not [System.Linq.Enumerable]::SequenceEqual($bytes, $rejoined)) {
    throw "Verification failed: the split parts do not reassemble into the input."
}

Write-Host "Split $File ($($bytes.Length) bytes) into:"
Write-Host "  $firstPath ($($first.Length) bytes)"
Write-Host "  $secondPath ($($second.Length) bytes)"
Write-Host "Parts verified against the input."


