# Calci release scorecard
No claim of superiority over competing apps without comparable measurements.
- Mathematical correctness: run the core regression suite; add exact, invalid-input and boundary cases for every operation.
- Native iOS: build the simulator target; verify on physical iPhone in light/dark appearance, with VoiceOver and large text.
- OCR: use a consented, labeled set of printed and handwritten problems; measure expression recognition exact-match rate, solve accuracy and rejection rate separately. Do not merge distinct photographed problems.
- Performance: measure cold launch, keypad response, OCR duration and memory on the same device and OS across competing apps.
- Privacy: images stay on-device; no remote OCR endpoint; review camera permission and data retention.
- Reliability: check invalid inputs, image selection races, offline mode and history behavior.
- Release gate: all automated checks pass; device smoke test and accessibility review completed; no unsupported claims about arbitrary handwritten problems.

Graph regression gate: prepared evaluation must match worked evaluation; undefined samples must split the plotted path; the sample count is bounded and obsolete viewport work is cancelled. On a real device, check rapid edits, repeated panning and pinching, invalid input and asymptotes.

Native UI regression gate: calculator operator precedence and chained calculations, history display, and navigation among all five primary tabs. The workflow saves XCTest result bundles for diagnosis. Simulator tests do not replace physical-device or accessibility audits.

Privacy/release gate: verify the packaged PrivacyInfo.xcprivacy at the app-bundle root, validate it with plutil and the repository checker, test clearing saved app data and active scans, and inspect a signed archive before publishing. The current source review is not a complete security certification.

Security and accessibility gates: reject adversarial oversized/hidden-character/nested expressions, validate bounded numeric lists, test large photo selection, audit VoiceOver and large text on physical iPhone, and verify gesture-free graph navigation. See SECURITY.md for scope and remaining device checks.

Final candidate gate: use RELEASE_CHECKLIST.md. Validate the exact candidate SHA, including the unsigned iPhone Release build and simulator UI tests; physical iPhone evidence and signed distribution approval are mandatory before publication.
