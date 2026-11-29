# BudgetKo styling guide

This document describes the app's visual system so it can be carried into another product. The source of truth is `lib/theme/app_theme.dart`; shared building blocks live in `lib/widgets/flat_components.dart`.

## Visual direction

BudgetKo uses a quiet, minimal finance dashboard style: soft neutral canvases, crisp flat surfaces, restrained borders, rounded geometry, and one clear cobalt accent. Most interface hierarchy comes from spacing, typography, and tinted color instead of shadows, gradients, or decorative effects. The dark theme follows the same structure with matte near-black backgrounds and slate surfaces.

## Color tokens

| Role | Light | Dark | Use |
| --- | --- | --- | --- |
| Background | `#F6F7F9` | `#0F1115` | App and page canvas |
| Card / surface | `#FFFFFF` | `#181B22` | Cards, sheets, menus |
| Subtle surface | `#EDF0F5` | `#222631` | Inputs, icon wells, recessed areas |
| Border / divider | `#E6E9F0` | `#272B36` | Hairline separators and outlines |
| Primary text | `#141820` | `#F3F5F8` | Headings, values, primary labels |
| Secondary text | `#68707E` | `#8E96A4` | Supporting labels, hints, inactive controls |
| Accent | `#2F6FED` | `#5B8DEF` | Primary actions, selected tabs, links |

The accent is user-customizable. When a custom accent is used, derive its foreground with a contrast check rather than assuming white text. Accent-tinted fills are subtle: roughly 12% opacity in light mode and 20–24% in dark mode.

### Semantic colors

| Meaning | Light | Dark |
| --- | --- | --- |
| Income / positive | `#16A34A` | `#4ADE80` |
| Expense / error | `#E04556` | `#F87171` |
| Transfer / informational | `#2F6FED` | `#60A5FA` |
| Warning | `#D97706` | `#FBBF24` |
| Resolved / settled | `#0D9488` | `#2DD4BF` |

Category colors use a rotating palette: blue `#3B82F6`, emerald `#10B981`, amber `#F59E0B`, rose `#EC4899`, violet `#8B5CF6`, cyan `#06B6D4`, coral `#EF4444`, and slate `#64748B`. Keep semantic meanings consistent when displaying amounts or statuses.

## Typography

Use **Inter** with fallbacks `Helvetica Neue`, `Helvetica`, `Arial`, sans-serif. Text is compact and clean, with slightly tightened tracking on prominent titles. Financial amounts use tabular numerals so digits align when values change.

| Style | Size / weight | Typical role |
| --- | --- | --- |
| Display large | 40px / 700, tracking -1.2 | Hero values and large amounts |
| Headline medium | 30px / 700, tracking -0.8 | Screen-level summary values |
| Title large | 18px / 700 | Card or section heading |
| App bar title | 17px / 600, tracking -0.3 | Centered page title |
| Title medium | 15.5px / 600 | Row or subsection heading |
| Body large | 14.5px / 400, line height 1.5 | Main copy |
| Body medium | 13.5px / 400, line height 1.45 | Dense supporting copy |
| Label medium | 12px / 500 | Eyebrows and compact labels |
| Label small | 11px / 500 | Badges, metadata, navigation labels |

For dense layouts, prefer readable 12–14px supporting text over shrinking the main content. Use weight and muted color to establish hierarchy.

## Shape, spacing, and surfaces

- Standard cards: **18px** corner radius, white/slate surface, zero elevation, no shadow.
- Inner controls and inputs: **14px** radius.
- Buttons: **14px** radius; typical minimum height **42px**.
- Chips: **12px** radius; pills and status badges use fully rounded ends.
- Dialogs: **22px** radius; bottom sheets and drawers have rounded top/leading corners around **24px**.
- Standard screen gutters are **16px**. Common gaps between cards are **12px**; use 8–18px for related internal spacing and 16–24px card padding.
- Separate surfaces with tonal contrast and occasional 1px borders, not elevation. Avoid gradients and heavy drop shadows.

## Component patterns

### Cards

Use flat containers for dashboard summaries, grouped settings, lists, and form sections. A typical card has a 16px inset, 18px corners, and the theme surface color. A hero summary can use 22px padding. Tappable cards preserve the same shape and use a subtle interaction state.

### Badges and icon wells

Status pills use a semantic/accent color for the text and a low-opacity tint of that color behind it. Small icon containers are softly tinted rounded rectangles (typically 40px square, 12px corners, 20px icon); compact versions can be around 28–32px with 9–10px corners. This is preferred to large filled circles.

### Buttons and controls

- Primary action: solid accent fill, contrast-safe foreground, medium semibold text, 42px minimum height, 14px corners, no shadow.
- Secondary action: transparent fill with a thin border token and primary text.
- Text action: accent-colored, semibold, no heavy decoration.
- Selected tabs/chips: soft accent tint with accent text. Inactive controls use secondary text.
- Inputs: subtle-surface fill, 14px corners, no resting outline; accent border when focused and semantic error border when invalid. Use 14px horizontal and 12px vertical inner padding.
- Switches and checkboxes use the accent only when selected. Remove default splash/ink effects for the restrained feel.

### Navigation and page layout

The primary finance workspace uses a clean app bar with no elevation and a centered 17px semibold title. The four main areas are presented as a full-width pill-style tab strip; the selected tab has a tonal accent background. The main dashboard scrolls with 16px side gutters and a 16px top inset. Its content starts with a prominent total-balance card, then paired income/expense summaries, followed by wallet and recent-activity sections. A floating extended accent button carries the primary “Add Transaction” action.

### Dialogs, sheets, and feedback

Dialogs use the card surface, 22px corners, restrained text, and standard text/filled actions. Sheets use a 24px rounded top edge. Snackbars are floating, dark charcoal in both modes, white 13px text, 14px corners, and no elevation. Keep interaction transitions quiet; the app uses fade-up page transitions and suppresses splash animations.

## Applying the theme elsewhere

1. Define the light/dark tokens above as semantic roles, then let the user's accent override only the accent role.
2. Build surfaces from the background, card, and subtle-surface roles. Keep shadows off by default.
3. Use the type scale and 16px page gutter as defaults; reserve large display type for key metrics.
4. Apply semantic colors consistently to positive, negative, transfer, warning, and resolved states.
5. Reuse the card, tinted icon badge, and pill patterns to make different screens feel like one system.
6. Check foreground contrast in both themes, especially for custom accent colors and tinted fills.

## Flutter reference

In this codebase, `AppTheme.light()` and `AppTheme.dark()` build the Material 3 themes. `AppTheme` also contains semantic color helpers, radii, and category colors. `FlatCard`, `FlatPill`, `FlatIconBadge`, and `FlatSectionHeader` in `lib/widgets/flat_components.dart` are examples of the shared component styling. The theme mode, custom accent, and text scale are applied from `lib/main.dart`.
