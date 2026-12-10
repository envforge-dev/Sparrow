# Calci physical iPhone test plan

Record device model, iOS version, Xcode version, commit SHA and build number. Repeat in light and dark appearance. Mark pass/fail, actual result, and attach a screenshot or log where useful. Use test images without personal information.

| ID | Test | Expected result |
|---|---|---|
| D01 | Install and launch | Calci name and silver/orange icon; calculator opens without artificial splash delay |
| D02 | 2+3×4 | 14 |
| D03 | Continue +1 | 15, retained in history |
| D04 | 1/0 | Error, no crash; AC recovers |
| D05 | Scientific mode, Deg, sin(30) | Approximately 0.5 |
| D06 | Scientific mode, ncr(10,3) | 120 |
| D07 | Solver exact fractions: 1/3+1/6 | 1/2 |
| D08 | Equation x^2-5x+6=0 | Roots 3 and 2 (order unimportant) |
| D09 | Matrix 1,0,0,0,1,0,0,0,1 | Identity inverse; determinant 1 |
| D10 | Complex multiplication 1,2,3,4 | -5 + 10i |
| D11 | Symbolic derivative x*sin(x) | Equivalent to sin(x)+x*cos(x); explanation includes product rule |
| D12 | Numerical integral sin(x), 0 to pi (enter 0,3.141592653589793) | Approximately 2 |
| D13 | Conversion: 1 mi to km | 1.609344 km |
| D14 | Graph x^2 and inspect x=2 | f(x)=4; zoom, pan and reset work |
| D15 | Graph 1/x | Discontinuity near zero; inspect x=0 reports undefined |
| D16 | Photo scan printed 2+3*4 | Review/edit recognition, solve to 14 |
| D17 | Camera permission denied | No crash; photo/manual input remains available |
| D18 | PencilKit write a single simple problem | Canvas works, reviewed OCR can be corrected before solving |
| D19 | Rapidly replace photo or cancel OCR | No stale result replaces the current problem |
| D20 | Clear scan | Preview, candidates and result cleared; source photo untouched |
| D21 | Tutor: two unaided correct answers | Next question uses higher difficulty; topic progress persists |
| D22 | Privacy reset confirmation | History and practice profile clear; angle preference resets |
| D23 | Airplane mode | Typed calculations, graph, local photo recognition and practice work; cloud-only photos may not load |
| D24 | VoiceOver and Larger Text | Readable operations/results; reachable controls and graph navigation |
| D25 | Increase Contrast / Reduce Motion | Operator glyph contrast improves; press scaling disabled with Reduce Motion |
| D26 | Repeated scans, large photos, graph panning | Observe memory, latency and stability in Instruments; record results |

Do not interpret one successful OCR sample as an accuracy benchmark. Measure recognition separately from mathematical solving across labeled printed and handwritten examples. See PERFORMANCE.md and SECURITY.md for deeper checks.
