# Home Top Summary QA

## Comparison Target

- Source visual truth: `design-preview/top-card-v2-1-tabs.png`
- Flutter implementation, amounts revealed: `build/home-top-tabs-visible.png`
- Flutter implementation, default masked state: `build/home-top-tabs.png`
- Full-view comparison: `build/home-top-tabs-comparison.png`
- Focused top-region comparison: `build/home-top-tabs-comparison-focus.png`
- State: light theme, Home tab, ledger populated with sample data; primary comparison uses amounts revealed to match the source.
- Source: 390 × 844 CSS pixels, 780 × 1688 PNG, @2 density.
- Implementation: 402 × 874 logical pixels, 1206 × 2622 PNG, @3 density.
- Normalization: both images were scaled to a 390 × 844 frame in the comparison board. Runtime-owned iOS status-bar chrome was excluded from fidelity judgments.

## Findings

- [P3] Summary sheet is slightly taller than the source.
  Location: Home top summary card.
  Evidence: the Flutter card uses 132 logical pixels instead of the source's 123 to preserve complete small text and the privacy control after real-font rendering.
  Impact: the following section begins a few pixels lower; hierarchy and density remain intact.
  Fix: none required for acceptance. Revisit only if the whole home page is compacted later.

- [P3] Privacy toggle adds a visible eye control absent from the source.
  Location: Home summary card header.
  Evidence: the source mock always shows the amount, while the implementation preserves the product's default masked state and therefore needs a reveal affordance.
  Impact: "4 笔未结" shifts left slightly, but the control is necessary for existing behavior and accessibility.
  Fix: none required.

- [P3] Amount-reveal state also updates record rows below the summary.
  Location: Home record list.
  Evidence: the source mock was built over a masked record list while its new summary showed an amount; the real control consistently reveals or masks every monetary entry.
  Impact: this is an expected product-level behavior, not layout drift.
  Fix: none.

No actionable P0, P1, or P2 issues remain.

## Fidelity Surfaces

- Typography: hierarchy, tab labels, amount scale, eyebrow treatment, footer copy, and truncation match the selected direction. Songti and mono fallbacks preserve the source character.
- Spacing and layout: margins, tab offsets, card radius, internal dividers, and section transition align closely after viewport normalization. The card-height difference is documented above.
- Colors and tokens: jade, gamboge, indigo, paper, card, line, ink, and cinnabar values reuse the existing app theme and remain legible in dark mode.
- Images and assets: the project icon and Material icons are used directly; no placeholder or handcrafted asset substitutes were introduced.
- Copy and content: category tabs, open-count status, net meaning, privacy state, reflective footer, and ledger entry point match the selected concept.

## Comparison History

1. The first implementation pass exposed a 1 px RenderFlex overflow on the iPhone simulator because real font metrics were taller than the test layout.
2. The summary card was increased from 128 to 132 logical pixels, hot-reloaded, and recaptured. The post-fix screenshot shows no overflow or clipped content.
3. The footer arrow initially rendered as a system glyph; it was replaced with the existing Material `north_east_rounded` icon and recaptured in the final comparison.

## Interaction Verification

- Amounts toggle correctly between `••••` and the real totals.
- The category values and outside-item count derive from the current ledger.
- "查看总账" remains tappable and returns the record list to the all-records filter.
- `flutter analyze` reports no issues.
- All 25 widget and logic tests pass, including 360 px compact layout and accessibility text coverage.

final result: passed
