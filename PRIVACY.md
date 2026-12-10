# MathForge privacy and data handling

This describes the current application implementation, not a guarantee of App Store approval.

- MathForge has no account service, analytics SDK, advertising SDK or app-operated remote solving endpoint in the current source tree.
- Calculation history, angle preference and practice counters are stored with app-local UserDefaults through SwiftUI AppStorage. These are not an encrypted vault and can be included in system-managed backups.
- Camera access requires iOS permission. Photos are selected with the system picker. iCloud-hosted photos may be downloaded by the operating system.
- Images and recognized text are held in memory for the active scan; there is no explicit app-managed image archive. Clear Scan discards the active scan state. The original photo is not deleted. An in-flight Vision request may retain its input until it finishes.
- System sharing and copying are user-initiated. Other apps and OS services may handle the resulting data under their own policies.
- The Solver > Privacy and local data screen resets the app's stored calculation history, practice counters and angle preference.
- The privacy manifest declares app-container UserDefaults access under Apple's reason CA92.1 and no developer data collection or tracking for the current implementation.

Before distribution: validate the actual signed archive, inspect the generated privacy report, review App Store privacy disclosures, confirm a public privacy-policy URL, and perform device-level network and data-retention testing. Reassess these declarations if an AI service, telemetry, accounts or any third-party SDK is introduced.

Apple reference: https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest

Adaptive practice stores per-topic attempt counts, correct counts, streak and level in local app preferences. Reset stored app data clears this profile as well. Handwriting strokes are held in memory and rendered locally for Vision recognition.
