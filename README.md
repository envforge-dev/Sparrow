# Calci
Native SwiftUI scientific calculator. The user-facing brand is Calci; the internal Xcode target, scheme, bundle identifier and package names remain unchanged for compatibility. Offline scientific computation, linear and quadratic equations, polynomial expansion and symbolic polynomial calculus, numerical calculus, 2×2 through 6×6 matrix determinants and inverses, exact rational arithmetic, statistics, reviewed photo/camera recognition, graphing, history and practice.
## Build
Run swift test. On macOS install Xcode and XcodeGen, run xcodegen generate, then open MathForge.xcodeproj.
## Limits
Exact fraction mode bounds reduced numerator and denominator to 10^9; decimal inputs support up to nine places with a bounded unscaled integer. Matrix calculations use floating-point pivoting and residual checks; ill-conditioned inputs may be rejected.
Polynomial coefficients use floating point and input degree is limited to 12. Equation solving is limited to degree two. Numerical calculus is approximate. Vision OCR is not specialized handwritten or mathematical-layout recognition. Device testing remains required.

## Native interface
SwiftUI TabView, NavigationStack, system buttons, segmented pickers, native photo/camera selection, accessibility labels and system appearance. Calculation history is available from the Calculator toolbar.

Scientific mode includes arbitrary-base logarithms, permutations, combinations, GCD, LCM, signed remainder, inverse hyperbolic functions and a round operation. Chaining results uses the underlying Double rather than the shortened display text. Large combinatorics and LCM values are floating-point approximations.

Extended Solver: complex addition, subtraction, multiplication and division; exact integer-coefficient quadratic factorization (bounded coefficients); binomial point probability and normal lower/upper tails. Distribution values and complex arithmetic use floating point. These are not general arbitrary-precision symbolic operations.

Engineering tools: ten unit categories, an offline reference of exact SI defining constants and conventional standard gravity, bracketed numerical roots, numerical second derivatives, and additional practice topics. Root finding requires a continuous sign-changing bracket and checks residuals; it does not enumerate all roots. Numerical differentiation assumes smooth functions. No claims of general symbolic differentiation or complete handwriting recognition.

Symbolic differentiation also handles one elementary outer function (sin, cos, tan, exp, ln, log, sqrt, sinh, cosh, tanh) of a bounded polynomial using the chain rule, with domain notes. General expression trees, arbitrary nested functions, symbolic integration of non-polynomials, and general CAS are not supported.

Graphing uses bounded background sampling with cancellation, cached points, and trace-free evaluation of prepared input. It remains a sampled plot, not a formal discontinuity detector. No measured performance claim is made until device benchmarks are run.

The Solver now uses a bounded expression-tree differentiator for sums, differences, products, quotients, constant powers and nested supported elementary functions. It emits rule-specific explanations and calculator-compatible explicit multiplication. Variable exponents, nonsmooth functions and general symbolic integration are not supported. Original domain restrictions remain in effect.

Handwriting input uses a native PencilKit canvas and Apple Vision recognition, with alternate OCR readings and review before solving. This is not a trained mathematical handwriting model. Offline adaptive practice changes number ranges based on independent correct answers and mistakes, with per-topic progress and local reset. It is rule-based rather than a generative AI tutor.

Branding: an original opaque 1024×1024 app icon in the native asset catalog, and a static system-background launch storyboard that transitions directly to the calculator. No artificial splash delay. CI validates the PNG and compiled app metadata.

The Calci icon uses the approved four-key silver and orange design direction, rendered as an opaque full-size asset with iOS applying corner masking. It is an original recreation of the concept, not a crop of the presentation mockup. Name clearance and physical-device appearance verification remain release tasks.

Performance: run `swift run -c release CalciBench` for reproducible engine timings; see PERFORMANCE.md for the device measurement protocol. Numerical solvers reuse prepared expressions and scan previews retain the bounded-size image. No device performance measurements have been claimed.

## Release candidate
See INSTALL.md for compatible Mac/Xcode installation and signing, DEVICE_TESTS.md for the physical iPhone test plan, and RELEASE_CHECKLIST.md for mandatory release gates. CI also validates an unsigned arm64 iPhone Release build. This is not an App Store release or a signed IPA.
