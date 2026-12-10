# MathForge
Native SwiftUI scientific calculator. Offline scientific computation, linear and quadratic equations, polynomial expansion and symbolic polynomial calculus, numerical calculus, 2×2 matrices, statistics, reviewed photo/camera recognition, graphing, history and practice.
## Build
Run swift test. On macOS install Xcode and XcodeGen, run xcodegen generate, then open MathForge.xcodeproj.
## Limits
Polynomial coefficients use floating point and input degree is limited to 12. Equation solving is limited to degree two. Numerical calculus is approximate. Vision OCR is not specialized handwritten or mathematical-layout recognition. Device testing remains required.

## Native interface
SwiftUI TabView, NavigationStack, system buttons, segmented pickers, native photo/camera selection, accessibility labels and system appearance. Calculation history is available from the Calculator toolbar.
