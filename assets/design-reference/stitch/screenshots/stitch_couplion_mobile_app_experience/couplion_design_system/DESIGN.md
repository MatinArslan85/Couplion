---
name: Couplion Design System
colors:
  surface: '#fbf9f7'
  surface-dim: '#dbdad8'
  surface-bright: '#fbf9f7'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f5f3f1'
  surface-container: '#efedec'
  surface-container-high: '#eae8e6'
  surface-container-highest: '#e4e2e0'
  on-surface: '#1b1c1b'
  on-surface-variant: '#524346'
  inverse-surface: '#30302f'
  inverse-on-surface: '#f2f0ee'
  outline: '#847376'
  outline-variant: '#d6c1c5'
  surface-tint: '#8a4b5f'
  primary: '#541e32'
  on-primary: '#ffffff'
  primary-container: '#6f3448'
  on-primary-container: '#ee9fb6'
  inverse-primary: '#ffb1c7'
  secondary: '#874d5c'
  on-secondary: '#ffffff'
  secondary-container: '#ffb5c6'
  on-secondary-container: '#7b4352'
  tertiary: '#293328'
  on-tertiary: '#ffffff'
  tertiary-container: '#3f4a3d'
  on-tertiary-container: '#adb9a9'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#ffd9e2'
  primary-fixed-dim: '#ffb1c7'
  on-primary-fixed: '#39081c'
  on-primary-fixed-variant: '#6f3448'
  secondary-fixed: '#ffd9e0'
  secondary-fixed-dim: '#fcb3c4'
  on-secondary-fixed: '#370b1a'
  on-secondary-fixed-variant: '#6b3645'
  tertiary-fixed: '#dae6d5'
  tertiary-fixed-dim: '#becab9'
  on-tertiary-fixed: '#141e13'
  on-tertiary-fixed-variant: '#3f4a3d'
  background: '#fbf9f7'
  on-background: '#1b1c1b'
  surface-variant: '#e4e2e0'
typography:
  display-lg:
    fontFamily: Manrope
    fontSize: 40px
    fontWeight: '600'
    lineHeight: 48px
    letterSpacing: -0.02em
  display-lg-mobile:
    fontFamily: Manrope
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Manrope
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 36px
    letterSpacing: -0.015em
  headline-md:
    fontFamily: Manrope
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 30px
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Manrope
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 26px
    letterSpacing: -0.005em
  body-lg:
    fontFamily: Manrope
    fontSize: 17px
    fontWeight: '400'
    lineHeight: 26px
    letterSpacing: -0.005em
  body-md:
    fontFamily: Manrope
    fontSize: 15px
    fontWeight: '400'
    lineHeight: 22px
    letterSpacing: 0em
  body-sm:
    fontFamily: Manrope
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
    letterSpacing: 0.005em
  label-lg:
    fontFamily: Manrope
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Manrope
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Manrope
    fontSize: 11px
    fontWeight: '500'
    lineHeight: 14px
    letterSpacing: 0.03em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-tablet: 1.5rem
  margin: 1.25rem
  margin-tablet: 2rem
  margin-desktop: 3rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

This design system crafts a sanctuary for romantic partners: private, emotionally grounded, and quiet. Designed primarily for adult couples aged 18–35, the interface prioritizes stillness over gamification, replacing performative social mechanics with tactile, intimate micro-interactions.

The visual style merges modern editorial minimalism with warm, tactile sophistication. Drawing inspiration from ambient wellbeing experiences and high-end editorial stationery, surfaces evoke soft paper stock, woven linen, and diffuse morning light. Generous spatial margins create breathing room, while typography reads like personal correspondence rather than utilitarian data entry. Every state transition feels deliberate and unhurried.

## Colors

The palette establishes an emotional atmosphere centered on human connection:
- **Primary Brand Accent (`#6F3448`)**: Deep Burgundy provides grounded authority, high contrast for essential interactive elements, and an anchor for text-level hierarchy.
- **Secondary Accent (`#B97888`)**: Muted Rose lends gentle warmth to secondary actions, highlights, and emotional indicators.
- **Soft Tint (`#F5E9EC`)**: Soft Blush offers an ambient surface layer for selected states, subtle tag backgrounds, and notification pips.
- **Surfaces**: Warm Ivory (`#FAF8F6`) serves as the base application background. Pure White (`#FFFFFF`) elevates layered sheets and modal overlays, while Soft Beige (`#F0EBE7`) frames contained cards and ambient dividers.
- **Typographic Neutral**: Charcoal (`#252326`) delivers high-contrast legibility without the harshness of pure black; Subdued Warm Gray (`#A39B98`) supports timestamps, placeholders, and inactive states.
- **Functional Accents**: Muted Sage (`#9EAA9A`) handles affirmations, shared milestones, and positive state indications; Soft Gold (`#C8AA79`) handles anniversaries, memories, and preserved tokens.

## Typography

The type system relies on Manrope across all roles to achieve an architectural, editorial rhythm with geometric clarity and softened terminals.

- **Scale & Proportion**: Letter-spacing contracts progressively in larger headings (`-0.02em`) to bind headline rhythm tightly, while small metadata labels expand slightly (`+0.01em` to `+0.03em`) for effortless glanceability.
- **Voice & Hierarchies**: Large headlines act as poetic entry points for shared logs, memory timelines, and daily touchpoints. Body text maintains relaxed line heights (1.5x to 1.6x) to facilitate continuous, comfortable reading of personal notes and shared reflections.

## Layout & Spacing

A strict 8pt base grid coordinates spacing, alignment, and interior component padding across device sizes.

- **Form Factor Adaptations**:
  - **Mobile (< 640px)**: 4-column fluid layout with `1.25rem` outer canvas margins and `1rem` column gutters. Vertical content stacks linearly, keeping primary dual-user feeds centrally focused.
  - **Tablet (640px–1024px)**: 8-column layout with `2rem` margins and `1.5rem` gutters. Splits dashboard layouts into companion panels (e.g., shared calendar alongside personal memory logs).
  - **Desktop (> 1024px)**: Centers content within an intimate maximum container constraint of `860px` to maintain focused, conversational density without expansive dead space.
- **Rhythm Rules**: Layout distances prioritize open horizontal air (`margin` / `gutter`) while internal component clustering stays compact (`space-sm` to `space-md`), keeping the visual association between paired inputs clear.

## Elevation & Depth

Visual depth follows a tactile, ambient philosophy. Structural planes separate through low-contrast physical outlines paired with soft, color-tinted ambient shadows.

- **Atmospheric Shadows**: Drop shadows use the primary hue (`#6F3448`) diluted into low-opacity alphas rather than neutral black, producing a warm glow reminiscent of candlelight:
  - **Level 1 (Cards, Rest States)**: `0 2px 8px -2px rgba(111, 52, 72, 0.04), 0 1px 3px rgba(111, 52, 72, 0.02)`
  - **Level 2 (Active Cards, Floating Bar)**: `0 8px 24px -4px rgba(111, 52, 72, 0.07), 0 2px 6px -1px rgba(111, 52, 72, 0.03)`
  - **Level 3 (Modals, Overlays)**: `0 16px 40px -8px rgba(111, 52, 72, 0.12), 0 4px 12px -2px rgba(111, 52, 72, 0.04)`
- **Ghost Borders**: Every elevated container features a subtle enclosing stroke: `1px solid rgba(111, 52, 72, 0.08)`. This soft border anchors surfaces resting on Warm Ivory backgrounds without breaking the quiet tone of the interface.
- **Translucent Overlays**: System navbars and modal barriers employ `backdrop-filter: blur(16px)` over `rgba(250, 248, 246, 0.85)` to keep background layers gently visible underneath.

## Shapes

The interface employs smooth, friendly contours that mirror natural forms:
- **Base Level 2 Scale**:
  - Interactive elements (buttons, inputs, segmented selectors) utilize `0.75rem` to `0.875rem` (12px–14px) border radiuses for a controlled, thumb-friendly press surface.
  - Surface containers, date cards, and modal dialogs adopt `1rem` to `1.375rem` (16px–22px) corners to preserve a welcoming, organic silhouette.
  - Avatar circles and partner status indicators use fully continuous pill/circular radiuses (`9999px`).

## Components

### Buttons & Interactive Controls
- **Primary Action**: Solid Deep Burgundy (`#6F3448`) fill with Warm Ivory (`#FAF8F6`) label, 14px border radius, 48px fixed touch height, and subtle warm shadow.
- **Secondary Action**: Soft Blush (`#F5E9EC`) background with Deep Burgundy typography and a delicate `rgba(111, 52, 72, 0.08)` outline.
- **Ghost / Tertiary**: Transparent base with Muted Rose (`#B97888`) or Charcoal (`#252326`) typography, activating a 4% tint on press.

### Cards & Surfaces
- Structured on Soft Beige (`#F0EBE7`) or Pure White (`#FFFFFF`). Padding ranges between `1.25rem` and `1.5rem` with a continuous 18px radius. Enclosed with a `1px` subtle border of `rgba(111, 52, 72, 0.08)`.
- Cards designed for dual-user contribution feature split visual headers allocating left/right orientation depending on which partner created the entry.

### Chips & Tags
- Height fixed at 32px with a 16px corner radius. Inactive chips use Warm Ivory with an `rgba(111, 52, 72, 0.08)` perimeter; selected chips adopt Muted Rose (`#B97888`) or Soft Blush (`#F5E9EC`) with Deep Burgundy text.

### Form Inputs & Text Areas
- Background filled with Pure White (`#FFFFFF`) framed by an inactive `rgba(111, 52, 72, 0.12)` border and 12px radius. Focus states illuminate the stroke to Deep Burgundy (`#6F3448`) with a matching `0 0 0 3px rgba(111, 52, 72, 0.08)` halo ring. Placeholders use Subdued Warm Gray (`#A39B98`).

### Selection Controls (Checkboxes, Toggles, Radios)
- Toggle switches adopt Soft Beige tracks in off-states; when enabled, tracks transition to Deep Burgundy with a soft white thumb.
- Checkboxes feature an 8px radius and an animated draw-in stroke rendered in Warm Sage (`#9EAA9A`) for shared todo completion.

### Bespoke Domain Components
- **Presence Orb**: A dual-ringed floating indicator displaying both partners' activity or mood status, employing gentle 3-second breathing pulse animations.
- **Shared Memory Capsule**: An archival display card pairing full-bleed photography with Soft Gold (`#C8AA79`) typography accents and ambient drop shadows.
- **Intimate Prompt Sheet**: A bottom-anchored modal sheet with backdrop blur, presenting daily questions formatted in centered, editorial type.