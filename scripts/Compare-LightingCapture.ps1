[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$ReferenceFrames,
    [Parameter(Mandatory)][string]$CandidateFrames,
    [Parameter(Mandatory)][string]$Regions,
    [ValidateNotNullOrEmpty()][string]$Checkpoint = 'fixed-view',
    [long]$ReferenceOriginUs = 0,
    [long]$CandidateOriginUs = 0,
    [ValidateRange(0, 1000)][int]$Samples = 0,
    [ValidateRange(1, 500)][int]$MaxPairDeltaMs = 60,
    [ValidateRange(0.0, 1.0)][double]$MinGeometryAgreement = 0.85,
    [ValidateRange(0.01, 8.0)][double]$MaxPatchDeltaEv = 0.35
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;

public static class LightingCapture {
    const int Size = 16;

    public sealed class Sample {
        public readonly double[] Gradient = new double[2 * Size * (Size - 1)];
        public double Ev;
        public double ClippedFraction;
    }

    static double Linear(byte value) {
        double v = value / 255.0;
        return v <= 0.04045 ? v / 12.92 : Math.Pow((v + 0.055) / 1.055, 2.4);
    }

    public static Sample Read(Bitmap image, double[] region) {
        var sample = new Sample();
        var luma = new double[Size * Size];
        int clipped = 0;
        for (int y = 0; y < Size; ++y) {
            int row = (int)((region[1] + (y + 0.5) * region[3] / Size) * image.Height);
            for (int x = 0; x < Size; ++x) {
                int col = (int)((region[0] + (x + 0.5) * region[2] / Size) * image.Width);
                var color = image.GetPixel(col, row);
                if ((color.R == 255 || color.G == 255 || color.B == 255) ||
                    (color.R == 0 && color.G == 0 && color.B == 0)) ++clipped;
                luma[y * Size + x] = Math.Log(
                    0.2126 * Linear(color.R) + 0.7152 * Linear(color.G) +
                    0.0722 * Linear(color.B) + 0.002, 2);
            }
        }
        int i = 0;
        for (int y = 0; y < Size; ++y) {
            for (int x = 0; x < Size; ++x) {
                int at = y * Size + x;
                if (x + 1 < Size) sample.Gradient[i++] = luma[at+1] - luma[at];
                if (y + 1 < Size) sample.Gradient[i++] = luma[at+Size] - luma[at];
            }
        }
        Array.Sort(luma);
        sample.Ev = (luma[luma.Length / 2 - 1] + luma[luma.Length / 2]) / 2;
        sample.ClippedFraction = (double)clipped / luma.Length;
        return sample;
    }

    public static double Agreement(Sample reference, Sample candidate) {
        double dot = 0, r2 = 0, c2 = 0;
        for (int i = 0; i < reference.Gradient.Length; ++i) {
            double a = reference.Gradient[i], b = candidate.Gradient[i];
            dot += a * b;
            r2 += a * a;
            c2 += b * b;
        }
        return r2 < 0.001 || c2 < 0.001 ? -1 : dot / Math.Sqrt(r2 * c2);
    }
}
"@

function Read-Timeline([string]$Path, [long]$Origin) {
    $full = (Resolve-Path -LiteralPath $Path).ProviderPath
    $directory = Split-Path -Parent $full
    $previous = -1L
    $images = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($row in Import-Csv -LiteralPath $full) {
        $utc = 0L
        if (![long]::TryParse($row.unix_us, [ref]$utc) -or $utc -le $previous -or !$row.file) {
            throw 'Each manifest row needs an image and a strictly increasing unix_us.'
        }
        if ($previous -eq -1 -and $Origin -eq 0) { $Origin = $utc }
        $previous = $utc
        if ($utc -lt $Origin) { continue }
        $image = $row.file
        if (![IO.Path]::IsPathRooted($image)) { $image = Join-Path $directory $image }
        if (!(Test-Path -LiteralPath $image -PathType Leaf)) { throw "Image not found at $image." }
        $image = (Resolve-Path -LiteralPath $image).ProviderPath
        if (!$images.Add($image)) { throw "Image appears more than once in $full." }
        [pscustomobject]@{ TimeUs = $utc - $Origin; Path = $image }
    }
}

function Compare-Frame([string]$Reference, [string]$Candidate, [array]$Patches) {
    $a = [Drawing.Bitmap]::new($Reference)
    try {
        $b = [Drawing.Bitmap]::new($Candidate)
        try {
            $aspectDifference = [math]::Abs(($a.Width / $a.Height) / ($b.Width / $b.Height) - 1)
            if ($aspectDifference -gt 0.01) { return }
            foreach ($patch in $Patches) {
                $r = [LightingCapture]::Read($a, $patch.box)
                $c = [LightingCapture]::Read($b, $patch.box)
                $delta = [math]::Round($c.Ev - $r.Ev, 4)
                $agreement = $null
                if ($patch.role -eq 'anchor') {
                    $agreement = [math]::Round([LightingCapture]::Agreement($r, $c), 4)
                }
                [pscustomobject]@{
                    Name = $patch.name; Role = $patch.role
                    PatchDeltaEv = $delta; GeometryAgreement = $agreement
                    ReferenceClippedFraction = [math]::Round($r.ClippedFraction, 4)
                    CandidateClippedFraction = [math]::Round($c.ClippedFraction, 4)
                }
            }
        } finally { $b.Dispose() }
    } finally { $a.Dispose() }
}

$patches = @((Get-Content -LiteralPath $Regions -Raw | ConvertFrom-Json))
$anchors = @($patches | Where-Object role -eq 'anchor')
$lighting = @($patches | Where-Object { $_.role -in 'matte','light' })
if (!$anchors.Count -or !$lighting.Count) { throw 'Supply an anchor and a matte or light patch.' }
if (@($patches.name | Select-Object -Unique).Count -ne $patches.Count) { throw 'Patch names must be unique.' }
foreach ($patch in $patches) {
    $box = [double[]]$patch.box
    if (!$patch.name -or $patch.role -notin 'anchor','matte','light' -or $box.Length -ne 4 -or
        @($box | Where-Object { [double]::IsNaN($_) -or [double]::IsInfinity($_) }).Count -or
        $box[0] -lt 0 -or $box[1] -lt 0 -or $box[2] -le 0 -or $box[3] -le 0 -or
        $box[0] + $box[2] -gt 1 -or $box[1] + $box[3] -gt 1) {
        throw 'Each named anchor, matte or light patch needs a normalized [x,y,w,h] box inside the image.'
    }
}

$reference = @(Read-Timeline $ReferenceFrames $ReferenceOriginUs)
$candidate = @(Read-Timeline $CandidateFrames $CandidateOriginUs)
if ($Samples -gt 0) { $reference = @($reference | Select-Object -First $Samples) }
if ($reference.Count -lt 3 -or $candidate.Count -lt 3) { throw 'Capture at least three samples per build.' }
$cursor = 0
$toleranceUs = $MaxPairDeltaMs * 1000L
$pairs = @(
    foreach ($frame in $reference) {
        while ($cursor -lt $candidate.Count -and $candidate[$cursor].TimeUs -lt $frame.TimeUs - $toleranceUs) {
            $cursor++
        }
        if ($cursor -ge $candidate.Count) { continue }
        $other = $candidate[$cursor]
        $timing = [math]::Abs($other.TimeUs - $frame.TimeUs) / 1000.0
        if ($timing -gt $MaxPairDeltaMs) { continue }
        $cursor++
        $metrics = @(Compare-Frame $frame.Path $other.Path $patches)
        $geometry = -1
        if ($metrics.Count) {
            $geometry = ($metrics | Where-Object Role -eq 'anchor' | Measure-Object GeometryAgreement -Minimum).Minimum
        }
        [pscustomobject]@{
            ReferenceOffsetMs = $frame.TimeUs / 1000.0
            CandidateOffsetMs = $other.TimeUs / 1000.0; PairDeltaMs = $timing
            GeometryAgreement = $geometry; Metrics = $metrics
        }
    }
)
$aligned = @($pairs | Where-Object { $_.GeometryAgreement -ge $MinGeometryAgreement })
$maxEv = $null
if ($aligned.Count) {
    $maxEv = ($aligned.Metrics | Where-Object Role -ne 'anchor' |
        ForEach-Object { [math]::Abs($_.PatchDeltaEv) } | Measure-Object -Maximum).Maximum
}
$status = 'matched'
if ($pairs.Count -ne $reference.Count) { $status = 'missing-timed-pairs' }
elseif ($aligned.Count -ne $pairs.Count) { $status = 'view-mismatch' }
elseif ($maxEv -gt $MaxPatchDeltaEv) { $status = 'lighting-difference' }
[pscustomobject]@{
    Checkpoint = $Checkpoint; Status = $status; ReferenceSamples = $reference.Count
    TimedPairs = $pairs.Count; ViewMatches = $aligned.Count
    WorstAlignedPatchDeltaEv = $maxEv; Pairs = $pairs
} | ConvertTo-Json -Depth 8
if ($status -eq 'lighting-difference') { exit 1 }
if ($status -ne 'matched') { exit 2 }
