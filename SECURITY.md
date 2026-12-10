# Calci security and accessibility review

Scope: repository source review and regression tests, not a third-party penetration test or formal accessibility certification.

Security controls:
- App-owned computation and recognition are local; no account credentials or app-operated network solver.
- Expression entry points reject oversized text, excessive parenthesis nesting, invisible formatting characters and embedded control characters before parsing.
- Numerical-list parsing bounds total input bytes, value count and token length, and rejects non-finite values.
- Camera and photo access use system APIs; large selected data is rejected before image decoding, but system picker may still allocate the selected data first.
- OCR and graph sampling have bounded work and cooperative cancellation. A synchronous Vision call may finish even after cancellation.
- App-local history and learning preferences can be reset. They are not an encrypted vault.

Accessibility controls:
- Native buttons, meaningful operation names, explicit result announcements when VoiceOver is active, scalable result and question text, adaptive scientific-grid columns and increased-contrast operator glyphs.
- Graph zoom and probe sliders carry descriptive labels and values; graph panning is available via ordinary buttons without requiring a gesture.
- Test VoiceOver reading order, Switch Control, Larger Text, Increase Contrast, Reduce Motion and light/dark appearance on a physical device. Validate all five tabs, scan review, keyboard interaction and deletion/reset controls.

Release verification still required: signed archive and privacy report, device memory/network tests, accessibility audit and App Store review. Do not claim perfect security or complete accessibility compliance.
