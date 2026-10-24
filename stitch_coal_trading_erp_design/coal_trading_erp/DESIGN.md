---
name: Coal Trading ERP
colors:
  surface: '#f8f9ff'
  surface-dim: '#ccdbf4'
  surface-bright: '#f8f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#eff4ff'
  surface-container: '#e6eeff'
  surface-container-high: '#dde9ff'
  surface-container-highest: '#d5e3fd'
  on-surface: '#0d1c2f'
  on-surface-variant: '#45464c'
  inverse-surface: '#233144'
  inverse-on-surface: '#ebf1ff'
  outline: '#76777d'
  outline-variant: '#c6c6cd'
  surface-tint: '#575e70'
  primary: '#000000'
  on-primary: '#ffffff'
  primary-container: '#141b2b'
  on-primary-container: '#7d8497'
  inverse-primary: '#c0c6db'
  secondary: '#855300'
  on-secondary: '#ffffff'
  secondary-container: '#fea619'
  on-secondary-container: '#684000'
  tertiary: '#000000'
  on-tertiary: '#ffffff'
  tertiary-container: '#002114'
  on-tertiary-container: '#069669'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dce2f7'
  primary-fixed-dim: '#c0c6db'
  on-primary-fixed: '#141b2b'
  on-primary-fixed-variant: '#404758'
  secondary-fixed: '#ffddb8'
  secondary-fixed-dim: '#ffb95f'
  on-secondary-fixed: '#2a1700'
  on-secondary-fixed-variant: '#653e00'
  tertiary-fixed: '#85f8c4'
  tertiary-fixed-dim: '#68dba9'
  on-tertiary-fixed: '#002114'
  on-tertiary-fixed-variant: '#005137'
  background: '#f8f9ff'
  on-background: '#0d1c2f'
  surface-variant: '#d5e3fd'
typography:
  headline-xl:
    fontFamily: Inter
    fontSize: 2rem
    fontWeight: '700'
    lineHeight: 2.5rem
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Inter
    fontSize: 1.5rem
    fontWeight: '700'
    lineHeight: 2rem
    letterSpacing: -0.015em
  headline-md:
    fontFamily: Inter
    fontSize: 1.25rem
    fontWeight: '600'
    lineHeight: 1.75rem
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Inter
    fontSize: 1.125rem
    fontWeight: '600'
    lineHeight: 1.5rem
  title-md:
    fontFamily: Inter
    fontSize: 1rem
    fontWeight: '600'
    lineHeight: 1.5rem
  body-lg:
    fontFamily: Inter
    fontSize: 1rem
    fontWeight: '400'
    lineHeight: 1.5rem
  body-md:
    fontFamily: Inter
    fontSize: 0.875rem
    fontWeight: '400'
    lineHeight: 1.25rem
  body-sm:
    fontFamily: Inter
    fontSize: 0.75rem
    fontWeight: '400'
    lineHeight: 1rem
  label-lg:
    fontFamily: Inter
    fontSize: 0.875rem
    fontWeight: '500'
    lineHeight: 1.25rem
  label-md:
    fontFamily: Inter
    fontSize: 0.75rem
    fontWeight: '600'
    lineHeight: 1rem
    letterSpacing: 0.025em
  label-sm:
    fontFamily: Inter
    fontSize: 0.6875rem
    fontWeight: '600'
    lineHeight: 0.875rem
    letterSpacing: 0.05em
  tabular-numeric-lg:
    fontFamily: Inter
    fontSize: 1.5rem
    fontWeight: '700'
    lineHeight: 1.75rem
  tabular-numeric-md:
    fontFamily: Inter
    fontSize: 0.875rem
    fontWeight: '600'
    lineHeight: 1.25rem
  tabular-numeric-sm:
    fontFamily: Inter
    fontSize: 0.75rem
    fontWeight: '500'
    lineHeight: 1rem
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-compact: 0.5rem
  margin: 1.5rem
  margin-compact: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 0.75rem
  space-lg: 1rem
  space-xl: 1.5rem
---

## Brand & Style

This design system drives a mission-critical commodity trading and physical delivery ERP. The visual language conveys fiscal discipline, precision execution, and absolute operational clarity. It rejects decorative consumer tropes—avoiding glassmorphism, hyper-saturated blues, and superfluous motion—in favor of a high-density, authoritative industrial-financial tool. 

The tone is institutional yet agile, tailored for desk traders, risk managers, and trade accountants managing multi-million-dollar coal shipments, logistics contracts, and currency exposures. Visual hierarchy prioritizes high scanability, rapid data entry, numerical integrity, and immediate comprehension of real-time balance risk.

## Colors

The system uses a focused palette with clear semantic constraints for financial accounting and physical logistics:

- **Primary Dark (`#111827`)**: Serves as the primary structural anchor. Used for the primary persistent navigation sidebar, primary text, high-level headers, and high-contrast button labels.
- **Accent / Primary CTA (`#F59E0B`)**: Represents deliberate operational action and active selection states. Reserved strictly for primary action buttons, focused elements, and active navigation indicators. Never used for decorative washes.
- **Functional Positive / Profit (`#059669`)**: Designated strictly for positive balances, profit margins, verified vessel dispatches, and confirmed receivables.
- **Functional Negative / Loss (`#DC2626`)**: Applied to negative balances, loss-making trade books, demurrage penalties, and overdue payables.
- **Canvas Base (`#F8FAFC`)**: A calm off-white desk surface that prevents eye fatigue across long trading sessions while providing clear separation from foreground cards.
- **Card & Input Surface (`#FFFFFF`)**: Pure white base for all editable surfaces, data grids, modal panels, and KPI containers.
- **Structural Dividers & Borders (`#E2E8F0`)**: Hairline boundaries providing structural separation across ledger rows and data cells.
- **Inactive & Metadata Text (`#64748B` to `#334155`)**: Subdued slate scale for field labels, secondary units, currency tickers, and column headers.

## Typography

The typographic hierarchy is built on a single, highly legible engine: **Inter**.

- **Numeric Rendering**: Every monetary metric, metric ton (MT) quantity, assay result (calorific value, moisture, ash content), and price index is forced to use `font-feature-settings: "tnum" 1, "lnum" 1`. This aligns decimals and integer columns vertically, preventing optical shift during real-time pricing ticks.
- **Financial Alignment**: Numeric amounts in financial grids, ledgers, and order sheets are strictly right-aligned with their respective column labels. Text-based labels and status badges remain left-aligned.
- **Compact Scannability**: Column headers use uppercase `label-sm` or `label-md` tracking (`letter-spacing: 0.05em`) with muted slate tones, maintaining clear visual priority over the dense underlying data.

## Layout & Spacing

The layout is built for **1440x900 desktop workstations**, standard multi-monitor commodities desks, and rugged field terminal screens:

- **Shell Architecture**: A fixed-width, non-collapsing 260px primary navigation sidebar anchored in `#111827`, adjacent to a fluid-width transactional workspace.
- **Grid Layout**: A responsive 12-column grid system utilizing `1rem` (16px) gutters and `1.5rem` (24px) screen margin padding. 
- **Density Density Control**: The standard density targets high-frequency traders and settlement operations, utilizing an 8px spatial grid (`space-xs` = 4px, `space-sm` = 8px, `space-md` = 12px, `space-lg` = 16px, `space-xl` = 24px).
- **Responsive Adaptability**:
  - **Desktop (≥1440px)**: Persistent 260px sidebar, simultaneous two- or three-pane split workflows (e.g., Contract Master List + Batch Quality Inspector + Settlement Ledger).
  - **Laptop/Compact (1024px – 1439px)**: Sidebar condenses to an icon-only 64px structural rail, data table cells switch to compact padding (`0.5rem`), and secondary detail panes stack into slide-over drawers.

## Elevation & Depth

This system uses crisp 1px borders paired with subtle, low-opacity ambient shadows to indicate hierarchy without visual noise:

- **Level 0 (Workspace Canvas)**: `#F8FAFC` flat surface. No elevation.
- **Level 1 (Cards, Ledger Tables, KPI Blocks)**: Background `#FFFFFF`, enclosed by a continuous `1px solid #E2E8F0` border. Paired with a soft ambient shadow: `box-shadow: 0 1px 3px 0 rgba(15, 23, 42, 0.05), 0 1px 2px -1px rgba(15, 23, 42, 0.05)`.
- **Level 2 (Popovers, Filter Menus, Dropdown Panels)**: Background `#FFFFFF`, `1px solid #CBD5E1`, with elevation `box-shadow: 0 4px 6px -1px rgba(15, 23, 42, 0.08), 0 2px 4px -2px rgba(15, 23, 42, 0.06)`.
- **Level 3 (Modals, Deal Capture Overlays)**: Background `#FFFFFF`, `1px solid #94A3B8`, with elevation `box-shadow: 0 20px 25px -5px rgba(15, 23, 42, 0.12), 0 8px 10px -6px rgba(15, 23, 42, 0.08)`. Modals rest on a `#0F172A` backdrop tinted at 50% opacity.
- **No Glassmorphism**: Translucent panels, background blurs, and gradient borders are strictly prohibited to maintain performance and data clarity.

## Shapes

The shape geometry uses a restrained **12px (`0.75rem`) border radius on core card surfaces** and a compact **6px–8px radius on internal controls**, balancing modern design standards with strict enterprise utility:

- **Cards & Data Grid Enclosures**: 12px (`0.75rem`) corner rounding preserves visual containment for grouped analytical blocks without sacrificing data density.
- **Interactive Controls (Inputs, Buttons, Dropdowns)**: Standardized at 6px (`0.375rem`) corner radius. This keeps form controls sharp and aligned with dense tabular layouts.
- **Status Chips & Pills**: Set to 4px for tabular ledger tags, or full pill (`9999px`) for high-level trade status indicators (e.g., "In Transit", "Settled").

## Components

### Buttons & Interactive CTAs
- **Primary Action (New Deal, Confirm Settlement)**: Solid Amber Gold (`#F59E0B`) fill with high-contrast Charcoal Black (`#111827`) text and weight `600`. Hover: `#D97706`. Focus: 2px offset ring in `#F59E0B`. Active: `#B45309`.
- **Secondary Action (Export Ledger, Recalculate)**: Pure White (`#FFFFFF`) background, `1px solid #E2E8F0`, Charcoal Black (`#111827`) text. Hover: `#F8FAFC` background with border `#CBD5E1`.
- **Destructive Action (Cancel Contract, Void Bill of Lading)**: Crimson Red (`#DC2626`) border or subtle fill with high-contrast legibility.

### Data Grids & Ledgers
- **Header Cells**: 36px height, uppercase slate text (`#64748B`), 11px font size, semi-bold (`600`). Subtle bottom border `1px solid #CBD5E1`.
- **Data Rows**: Standard 44px height; compact mode 36px. Alternating hover state with `#F8FAFC`. Selected row has a left accent border: `3px solid #F59E0B` with `#FFFBEB` background tint.
- **Dividers**: Clean horizontal grid lines (`1px solid #E2E8F0`). Vertical grid lines omitted in favor of consistent column spacing.

### Input Fields & Selectors
- **Default State**: Pure White (`#FFFFFF`) background, `1px solid #CBD5E1`, 36px control height, text `#111827`. Labels in `#334155` positioned above the input field.
- **Focus State**: Border transitions to `#F59E0B` with an outer ring: `box-shadow: 0 0 0 3px rgba(245, 158, 11, 0.2)`.

### Financial KPI Stat Cards
- Enclosed white surface (`#FFFFFF`) with a 12px radius and `1px solid #E2E8F0` border.
- Displays metric label (Slate `#64748B`), followed by a large tabular numeric value (Charcoal `#111827`).
- Includes delta indicators with directional badges: Emerald Green (`#059669` fill at 10% opacity, `#059669` text) for positive spreads, and Crimson Red (`#DC2626` fill at 10% opacity, `#DC2626` text) for demurrage or negative variance.

### Specialized ERP Components
- **Assay Analysis Badges**: Compact visual pill tags showing parameters like GAR (Gross As Received calorific value), Total Moisture (TM%), and Ash Content (ADB%), with soft border delimiters.
- **Vessel Position Tracker**: Horizontal progress track detailing vessel logistics stages (Nominated → Berthed → Loading → In Transit → Discharged → Custom Cleared), with Amber Gold markers for active physical status.