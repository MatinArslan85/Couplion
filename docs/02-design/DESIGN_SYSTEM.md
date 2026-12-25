# Couplion Design System

This is the initial token baseline. Verify contrast and refine tokens through implementation and accessibility testing.

## 1. Color tokens
| Token | Initial value | Usage |
|---|---|---|
| brand.burgundy | `#6F3448` | Primary CTA, active tab, key emphasis |
| brand.rose | `#B97888` | Secondary accent, badges |
| brand.blush | `#F5E9EC` | Soft highlights |
| surface.canvas | `#FAF8F6` | Main warm background |
| surface.card | `#FFFFFF` | Cards and sheets |
| surface.subtle | `#F0EBE7` | Secondary surfaces |
| text.primary | `#252326` | Main text |
| text.secondary | `#756D6A` | Supporting text; validate contrast |
| border.subtle | `#EAE3E0` | Dividers and outlines |
| support.sage | `#9EAA9A` | Positive/secondary accent |
| support.gold | `#C8AA79` | Milestone accent, sparingly |
| status.success | semantic token | Success states |
| status.warning | semantic token | Warning states |
| status.error | semantic token | Errors/destructive actions |

Do not rely on color alone to convey status. Create semantic light/dark tokens and test WCAG contrast. Brand colors are starting references, not guaranteed accessible foreground/background pairs.

## 2. Typography
- iOS: system SF typography where available.
- Android: platform-appropriate sans-serif.
- Shared cross-platform fallback: Inter if licensing and asset delivery are confirmed.
- Display headings: 28–34sp, semibold.
- Screen title: 24–28sp, semibold.
- Section title: 17–20sp, semibold.
- Body: 15–17sp, regular.
- Caption: 12–14sp, medium.
- Button: 15–16sp, semibold.

All text must scale. Avoid fixed-height text containers that clip larger accessibility sizes.

## 3. Spacing
Use an 8-point base grid:
`4, 8, 12, 16, 24, 32, 40, 48, 56`.
Use 4 only for micro-adjustments. Prefer 16–24 horizontal screen padding, validated against device widths.

## 4. Shape and elevation
- Card radius: 16–22.
- Button radius: 12–16.
- Input radius: 12–14.
- Avatar: circular; sizes by context.
- Use subtle borders before shadows.
- Elevation should be restrained and consistent.
- Avoid stacking multiple shadows.

## 5. Components
Create reusable, theme-aware components:
- Primary/secondary/tertiary/destructive buttons
- Icon button
- Text/email/password/search fields
- Date picker wrapper
- Avatar and couple avatar group
- Status badge
- Bottom navigation
- App bar
- Standard card
- Relationship counter card
- Daily question card
- Anniversary card
- Memory tile
- Activity row
- Empty state
- Loading skeleton
- Error/retry state
- Confirmation dialog
- Bottom sheet
- Toast/snackbar
- Premium feature card

Each component must define default, pressed, focused, disabled, loading and error states where applicable.

## 6. Iconography
Use one consistent outline icon family. Keep icon stroke and visual weight consistent. Do not mix emoji and unrelated icon styles in navigation. Emoji may appear as content in messages and gestures.

## 7. Motion and haptics
- Short transitions; avoid decorative delays.
- Respect system reduced-motion.
- Haptic feedback for successful pairing, sending a poke and completed game action only where appropriate.
- Never use motion as the only way to communicate state.

## 8. Dark mode
Light mode is the launch priority. Define dark-mode semantic tokens before claiming support. Do not simply invert colors; preserve readable contrast, card hierarchy and brand character.

## 9. Accessibility
- Minimum touch target around 44x44pt on iOS / 48dp Android where feasible.
- VoiceOver/TalkBack labels for icon-only controls.
- Dynamic Type / font scaling.
- Contrast validation.
- Focus order and keyboard navigation.
- Reduced motion.
- Error messages associated with inputs.
