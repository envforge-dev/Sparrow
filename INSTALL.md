# Install Calci on an iPhone for development testing

A simulator build is not an installable iPhone IPA. Physical installation requires an Apple-compatible signing identity and a Mac with Xcode that supports both the Mac's macOS and the iPhone's iOS version. Check Apple's Xcode support matrix before upgrading or buying hardware. The deployment target is iOS 16.0; this alone does not guarantee that an older Xcode can communicate with a newer iPhone.

## Local development
1. On a compatible Mac install Xcode and XcodeGen using their official instructions. Open Xcode once and complete required setup.
2. Clone the existing repository:
   ```sh
   git clone https://github.com/envforge-dev/Sparrow.git Calci
   cd Calci
   git switch main
   git pull --ff-only
   swift test
   xcodegen generate
   open MathForge.xcodeproj
   ```
3. Connect the iPhone, unlock it, trust the Mac if prompted, and follow Apple's Developer Mode instructions when required.
4. Select the MathForge app target in Xcode, open Signing & Capabilities, choose your authorized development team and enable automatic signing. If the bundle identifier is unavailable, choose a unique development-only identifier; preserve the repository's production identifier unless an authorized change is made. Do not commit personal team IDs or signing secrets.
5. Select the MathForge scheme and connected iPhone, then Run. The installed home-screen app name is Calci.
6. Perform DEVICE_TESTS.md and retain results for the exact installed commit.

## If your Mac cannot run compatible Xcode
Use a newer compatible Mac or an authorized remote Mac for development and signing. GitHub's unsigned device and simulator checks provide compilation evidence only; they do not install Calci on your iPhone. TestFlight requires signed distribution and the applicable Apple Developer account setup.

## Local simulator
Select an installed iPhone simulator in Xcode and Run. For automated core and UI tests, run swift test and Xcode's Test action for the MathForge scheme. No real camera/handwriting accuracy or hardware performance claim can be made from simulator tests alone.
