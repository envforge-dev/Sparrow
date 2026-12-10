# Calci performance protocol

Run swift run -c release CalciBench on the same machine, build configuration and OS for each comparison. The benchmark warms each fixed workload, measures five trials and records the median and minimum wall-clock time for a specified number of iterations. It also emits checksums and validates representative numerical results. The output is informational, not a timing-based test gate. CI runners vary; compare like-for-like hardware.

Current changes:
- Prepare expression normalization once per derivative, integral and bisection call.
- Disable intermediate explanation allocation for repeated evaluations.
- Reuse the second derivative's center value.
- Store a resized scan preview rather than the original camera image.
- Limit OCR candidate processing and propagate cancellation to the recognition task. Vision's synchronous recognition may still finish before cancellation takes effect.

For physical iPhone validation: use Xcode Instruments Time Profiler, Allocations and Leaks; record cold launch, scrolling, graph panning, repeated photo selection, peak resident memory and thermal state. Test large photos and rapid repeated scans. Do not claim measured speedups or reduced peak memory until measurements are available.

For comparable reports retain the commit SHA, device, OS, Swift compiler version, release configuration, workload and timing JSON. These CPU benchmarks do not measure iOS frame rates or device memory.

## Application size
The separate Calci measured app size workflow compiles the unsigned iPhone Release bundle, records the executable, compiled assets, icons, resources, metadata, linked libraries and every regular file in JSON, and reports compressed unsigned ZIP size separately. This does not measure App Store download size or installed device storage. Compare exact commits and build settings.
