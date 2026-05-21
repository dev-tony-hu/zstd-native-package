# Benchmark Guide

This repository includes a BenchmarkDotNet project at `benchmark/ZstdDotnet.PackageComparison.Benchmarks`.

It compares stream compression/decompression performance between:
- `ZstdDotnet` (`ZstdStream`)
- `SystemIOCompression.Zstandard.Backporting` (`ZstandardStream`)

## Benchmark Project

- Project: `benchmark/ZstdDotnet.PackageComparison.Benchmarks/ZstdDotnet.PackageComparison.Benchmarks.csproj`
- Entry point: `benchmark/ZstdDotnet.PackageComparison.Benchmarks/Program.cs`
- Benchmark class: `ZstdPackageComparisonBenchmarks`

## Quick Run

```pwsh
dotnet run -c Release --project benchmark/ZstdDotnet.PackageComparison.Benchmarks/ZstdDotnet.PackageComparison.Benchmarks.csproj
```

## List Benchmarks

```pwsh
dotnet run -c Release --project benchmark/ZstdDotnet.PackageComparison.Benchmarks/ZstdDotnet.PackageComparison.Benchmarks.csproj -- --list flat
```

## Run With Filter

```pwsh
dotnet run -c Release --project benchmark/ZstdDotnet.PackageComparison.Benchmarks/ZstdDotnet.PackageComparison.Benchmarks.csproj -- --filter "*Compress*"
```

```pwsh
dotnet run -c Release --project benchmark/ZstdDotnet.PackageComparison.Benchmarks/ZstdDotnet.PackageComparison.Benchmarks.csproj -- --filter "*Decompress*"
```

## Current Scenarios

The benchmark currently includes:
- `Compress_ZstdDotnet_Stream`
- `Compress_SystemIOCompressionZstandard_Stream`
- `Decompress_ZstdDotnet_Stream`
- `Decompress_SystemIOCompressionZstandard_Stream`

Payload sizes are parameterized in the benchmark code (`PayloadSize`), currently including `32_768` and `262_144`.

## Output

BenchmarkDotNet writes results under:
- `benchmark/ZstdDotnet.PackageComparison.Benchmarks/BenchmarkDotNet.Artifacts/results/`

Common files:
- `*-report-github.md`
- `*-report.csv`
- `*-report.html`
