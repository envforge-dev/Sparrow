# Calci 1.0.0 release candidate checklist

Status: development candidate, not yet approved for distribution. Do not mark a check as passed without evidence from the exact candidate SHA. The display name is Calci; the internal project and scheme are MathForge, the bundle identifier is in.mathforge.calculator, and the minimum deployment target is iOS 16.0. The version is 1.0.0 (build 1).

## Automated release gate
- [ ] Core regression suite passes on candidate commit.
- [ ] Release benchmark executable completes; save JSON and compiler/runner information.
- [ ] Debug iOS simulator compilation succeeds.
- [ ] Packaged icon and privacy manifest checks pass.
- [ ] Unsigned arm64 iPhone Release build succeeds, with release metadata validation.
- [ ] Native iPhone simulator UI smoke tests pass; retain xcresult.
- [ ] Review all compiler warnings and outstanding defects; do not waive failures silently.

## Device gate
Use a compatible Mac/Xcode and physical iPhone. Record exact commit, hardware, iOS version, app version, test result and evidence. See DEVICE_TESTS.md.

- [ ] Install with valid development signing; confirm home-screen icon/name.
- [ ] Complete physical device regression and offline workflows.
- [ ] Measure launch time, keypad responsiveness, graph responsiveness, peak memory and sustained OCR behavior using Instruments.
- [ ] Verify camera denial, photo selection, handwriting and correction with real images.
- [ ] Test VoiceOver, Dynamic Type, Increase Contrast, Reduce Motion and orientation.
- [ ] Check local data reset, absence of app-owned network requests and retention behavior.

## Distribution gate
- [ ] Confirm name availability and trademark clearance; verify bundle identifier availability.
- [ ] Choose authorized Apple Developer team and configure signing.
- [ ] Build a signed Release archive and inspect actual privacy report and entitlements.
- [ ] Verify supported-device coverage, privacy disclosures, public privacy-policy URL, App Store listing and current Apple submission requirements.
- [ ] If distributing through TestFlight, install the signed build and repeat smoke tests before release.
- [ ] Create release tag only after candidate verification; publish only with explicit release approval.

## Known limitations
Vision recognition is not a specialized mathematical handwriting or layout model; users must review input. General word-problem solving and arbitrary symbolic integration are not supported. The tutor is rule-based. Numerical computations are floating-point approximations; exact fractions and polynomial operations have documented bounds. Physical-device performance, OCR accuracy and complete accessibility remain unmeasured until the device gate passes. The repository contains no production signing credentials.
