# Login Redesign QA

## Comparison Target

- Source visual truth: `design-preview/3-private-night.png`
- Flutter implementation: `build/simulator-login-night-option3-v3.png`
- Side-by-side evidence: `build/design-qa-comparison.png`
- State: password login, light system appearance
- Source viewport: 390 × 844 logical pixels, 390 × 844 PNG
- Implementation device: iPhone 17 Pro simulator, 402 × 874 logical pixels, @3 density, 1206 × 2622 PNG
- Normalization: both screens were placed in a 390 × 844 comparison frame; the simulator capture was scaled to width 390 and `object-fit: cover` removed approximately 5 px of excess vertical canvas. OS status-bar chrome was excluded from fidelity judgments because it is runtime-owned.

## Comparison History

1. Initial implementation included a remember-phone row that made the login panel taller than the reference and pushed the guest/legal footer below the first viewport.
2. Removed the extra row and reduced the footer gap. The revised capture shows the complete guest entry and legal line within the first viewport.
3. Rebuilt the full-view comparison at the same normalized size. Header hierarchy, dark surfaces, mint selection, form spacing, primary action, guest entry, and bottom legal copy now align with the selected visual.

## Findings

- [P3] Exact display typeface differs.
  Location: login hero, brand title, and action emphasis.
  Evidence: the source uses a Chinese serif for display headings; Flutter falls back to the platform Chinese sans on this simulator.
  Impact: the implementation reads slightly more modern and less literary, while hierarchy, line wrapping, size, and spacing remain correct.
  Fix: optionally bundle a licensed Chinese serif font in a later polish pass.
- [P3] Input icons are clearer than the reference glyph placeholders.
  Location: phone and password fields.
  Evidence: the implementation uses phone and lock icons; the reference uses simplified square marks.
  Impact: this improves recognition without changing layout.
  Fix: none required.

No actionable P0, P1, or P2 issues remain.

## Fidelity Surfaces

- Typography: hierarchy, scale, line height, wrapping, and contrast match. Font-family precision is the remaining P3 note.
- Spacing and layout: product content, outer margins, panel padding, field rhythm, radius, and footer placement align after normalization.
- Colors and tokens: deep ink background, muted green and cyan atmosphere, mint primary action, and muted secondary text match.
- Images and assets: the supplied project logo is used directly and renders cleanly at both header sizes.
- Copy and content: password login, verification login, guest entry, account registration note, and legal copy are present; no third-party login remains.

## Interaction Verification

- Password and verification-code modes switch correctly.
- Verification mode exposes a working send-code control.
- Guest mode retains its navigation path.
- `flutter analyze` reports no issues.
- All four widget tests pass, including the 360 px compact layout.

final result: passed
