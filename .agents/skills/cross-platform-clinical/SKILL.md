---
description: Design and implement a cohesive, production-quality
  healthcare product across mobile apps, patient-facing web apps, and
  admin/clinical dashboards. Use when building medical dashboards with
  patient profiles, anatomical visualization, vitals, laboratory
  results, charts, appointments, staff workflows, responsive layouts,
  icons, and reusable frontend systems.
name: cross-platform-clinical-dashboard-design
---

# Cross-Platform Clinical Dashboard Design Skill

## 1. Design identity and visual direction

### What this design is called

Use the design direction:

**Modern Clinical SaaS Dashboard --- Minimal Soft UI with Medical Data
Visualization.**

Other useful names for this visual language: - Healthcare analytics
dashboard. - Patient monitoring dashboard. - Clinical information
dashboard. - Clean medical command center. - Soft, rounded enterprise
dashboard UI.

The reference is not pure neumorphism or glassmorphism. It is primarily
a clean, minimalist SaaS dashboard with soft UI details: rounded white
surfaces, restrained shadows, pale blue-grey canvas, clear data
hierarchy, and saturated blue accents.

### Core visual characteristics

-   Light, calm, clinical interface.
-   Large pale blue-grey or cool neutral application background.
-   White cards with rounded corners and subtle borders/shadows.
-   Strong cobalt/royal-blue primary accent.
-   Dark charcoal typography with muted secondary labels.
-   Fine chart grids, thin data lines, and restrained red/green status
    colors.
-   A persistent navigation rail/sidebar on larger screens.
-   A compact bottom navigation or app bar on mobile.
-   Rich clinical visuals, including patient portraits, anatomical
    illustrations, and organ detail cards.
-   Information-dense layouts that still use whitespace and alignment to
    stay readable.

Use the reference as a design system inspiration, not as a pixel-perfect
template. Never copy its patient data, clinical values, or claims as
real data.

## 2. Product-wide design principles

1.  **Clinical clarity:** users must understand the patient, metric,
    value, unit, date, and status without guessing.
2.  **One system, multiple experiences:** mobile, web, and admin must
    share tokens and components, while adapting layouts to each
    platform.
3.  **Data integrity:** never fabricate diagnoses, measurements, alerts,
    patient details, or medical interpretations.
4.  **Progressive disclosure:** show the most important information
    first and reveal complex details when requested.
5.  **Consistent visual hierarchy:** use the same typography scale,
    color semantics, spacing, and component behavior throughout the
    product.
6.  **Accessible clinical UI:** never communicate risk or status using
    color alone.
7.  **Responsive by design:** rearrange content intentionally instead of
    merely shrinking a desktop page.
8.  **Operational usability:** admin and clinical workflows must be
    efficient for frequent, repeated use.
9.  **Privacy by default:** patient information must be protected in
    navigation, notifications, exports, logs, and screen states.
10. **Real functionality:** every visible control must perform a real
    action or be clearly identified as unavailable.

## 3. Shared design tokens

Treat these as initial design tokens. If an existing project already has
a brand system, inspect and extend it rather than replacing it without
reason.

### Color palette

  -----------------------------------------------------------------------
  Token                   Suggested value         Usage
  ----------------------- ----------------------- -----------------------
  `primary`               `#2854E8`               Primary actions, active
                                                  navigation, selected
                                                  controls

  `primaryHover`          `#1F45C7`               Hover and pressed
                                                  states

  `primarySoft`           `#E9EEFF`               Selected backgrounds
                                                  and icon containers

  `canvas`                `#EEF2F8`               Main app background

  `surface`               `#FFFFFF`               Cards, menus, panels

  `surfaceMuted`          `#F7F9FC`               Secondary card areas
                                                  and table headers

  `textPrimary`           `#171B24`               Headings and important
                                                  values

  `textSecondary`         `#626B7A`               Labels and supporting
                                                  text

  `textMuted`             `#8B94A3`               Timestamps and
                                                  low-priority metadata

  `border`                `#E7EBF2`               Dividers, outlines,
                                                  table separators

  `success`               `#169B72`               Normal/confirmed status

  `warning`               `#D99124`               Pending or caution
                                                  state

  `danger`                `#D94141`               Critical or abnormal
                                                  state

  `info`                  `#3977D5`               Informational status

  `chartBlue`             `#2854E8`               Primary metric series

  `chartRed`              `#E34D4D`               Secondary metric series
                                                  or high-priority alert

  `chartGreen`            `#169B72`               Positive/normal metric
                                                  series
  -----------------------------------------------------------------------

Color must have consistent meaning across all products. Do not use red
simply as decoration. A clinical status must also include text, an icon,
or another non-color cue.

### Typography

Use one consistent, highly legible sans-serif family. Prefer the
project's existing font; otherwise choose a modern UI family such as
Inter, Roboto, or the platform's native equivalent.

Suggested type scale: - Display / dashboard headline: 26--32px web,
24--28sp mobile. - Page title: 22--26px. - Section title: 17--20px. -
Card title: 15--18px. - Body: 14--16px. - Table and metadata:
12--14px. - Chart labels: 11--13px, but never so small that they become
difficult to read. - Numeric KPI: 24--36px depending on available space.

Use tabular numerals for measurements, dates, and financial values where
supported. Keep units visually associated with their values. Use
semibold weights for labels and values, not bold everywhere.

### Spacing, radius, and elevation

Use a 4px base grid and an 8px primary rhythm: - 4px: icon/text micro
spacing. - 8px: compact grouping. - 12px: related controls. - 16px:
standard card padding. - 20--24px: screen gutters and section gaps. -
28--32px: major section separation.

Suggested radii: - Small controls: 8--10px. - Inputs and buttons:
10--14px. - Cards: 14--20px. - Large dashboard shell/panels: 20--28px. -
Avatars and icon circles: fully rounded.

Use subtle elevation only when it clarifies layering. Prefer a fine
border plus a very soft shadow over strong floating shadows. Avoid glass
blur, glossy gradients, and heavy neumorphic shadows unless the product
has a deliberate reason to use them.

## 4. Iconography and illustration rules

### Icon library

Choose one icon family for the product and use it consistently: -
Web/admin: Lucide, Phosphor, or Material Symbols. - Flutter: a
compatible Lucide or Material icon package already present in the
project. - If the project already uses a coherent icon set, keep it.

Do not mix emoji, random icon packs, and unrelated SVG styles. Do not
use text glyphs as icons.

### Icon sizing

-   Main navigation: 20--24px.
-   Button and inline action: 16--20px.
-   Card/category icon: 20--28px.
-   Status indicator: 14--18px.
-   Icon-only action target: at least 40×40px web and preferably 48×48dp
    mobile.

Every icon-only control needs a tooltip on desktop and an accessible
label on mobile. Keep icon stroke weight consistent.

### Useful icon mapping

  Meaning              Icon concept
  -------------------- --------------------------
  Overview/dashboard   `layout-dashboard`
  Patients             `users` or `user-round`
  Patient record       `clipboard-list`
  Appointments         `calendar-days`
  Messages             `messages-square`
  Notifications        `bell`
  Search               `search`
  Filter               `sliders-horizontal`
  Analytics/reports    `chart-no-axes-combined`
  Blood pressure       `activity`
  Heart rate           `heart-pulse`
  Laboratory           `test-tube`
  Medication           `pill`
  Imaging              `scan`
  Medical history      `history`
  Settings             `settings`
  Help/support         `circle-help`
  Export/download      `download`
  Add patient          `user-plus`
  More actions         `ellipsis`
  Confirmed            `circle-check`
  Warning              `triangle-alert`
  Critical             `octagon-alert`
  Video consultation   `video`

If the selected icon library does not contain an exact icon, choose a
semantically close icon from that same library.

### Anatomy and medical imagery

-   Use high-quality, anatomically appropriate 3D or 2D assets.
-   Maintain a consistent rendering style, camera angle, lighting, and
    scale across the product.
-   Use callout connectors sparingly; keep labels and callouts from
    overlapping the anatomy.
-   Highlight selected body regions with a clear, restrained accent and
    a visible selected state.
-   Support touch selection on mobile and pointer/keyboard selection on
    web.
-   Include a text-based alternative for all information communicated by
    an anatomical visualization.
-   Provide zoom, rotate, reset, and layer visibility controls only when
    the underlying 3D viewer supports them.
-   Do not use decorative anatomy to imply a diagnosis or claim a body
    part is healthy.
-   Have clinical experts review anatomical accuracy and clinical
    wording before production.
-   If a real 3D asset is unavailable, use an explicitly illustrative
    placeholder. Never pretend a static image is interactive.

## 5. Shared component system

Create reusable components and document their states. Names below are
examples; follow the existing project's naming conventions.

### Application shell

-   `AppShell`
-   `TopBar`
-   `NavigationRail`
-   `Sidebar`
-   `BottomNavigation`
-   `Breadcrumbs`
-   `PageHeader`
-   `ProfileMenu`
-   `NotificationMenu`

### Patient and clinical data

-   `PatientSummaryCard`
-   `PatientIdentity`
-   `PatientDemographics`
-   `PatientIssueCard`
-   `AnatomyViewer`
-   `AnatomyCallout`
-   `VitalMetricCard`
-   `MetricTrendChart`
-   `LabResultList`
-   `HealthScorePanel`
-   `ClinicalStatusBadge`
-   `MeasurementValue`
-   `DateRangePicker`

### Data and admin

-   `DataTable`
-   `TableToolbar`
-   `FilterBar`
-   `SearchInput`
-   `Pagination`
-   `BulkActionBar`
-   `StatusBadge`
-   `KpiCard`
-   `ActivityTimeline`
-   `AuditLogTable`
-   `ConfirmationDialog`
-   `ExportMenu`

### Shared UI

-   `Button`
-   `IconButton`
-   `TextField`
-   `Select`
-   `Tabs`
-   `SegmentedControl`
-   `Card`
-   `Avatar`
-   `Tooltip`
-   `DropdownMenu`
-   `Modal`
-   `Drawer`
-   `Toast`
-   `Skeleton`
-   `EmptyState`
-   `ErrorState`

Each component must define default, hover, focus, pressed, disabled,
loading, selected, and error states as appropriate.

## 6. Mobile app design

Mobile is a task-focused experience, not a scaled-down desktop
dashboard.

### Mobile navigation

-   Use a bottom navigation bar for approximately 3--5 primary
    destinations.
-   Use a compact top app bar for title, back navigation, search, or
    contextual actions.
-   Keep the most frequent task within one or two taps.
-   Use a drawer or "More" area for secondary destinations.
-   Do not place a desktop-style permanent sidebar on a narrow phone
    screen.
-   Respect safe areas, keyboard insets, gesture navigation, and device
    cutouts.

### Mobile patient detail screen

Recommended content order: 1. Patient identity and key status. 2.
High-priority issue or care summary. 3. Key vitals in compact cards. 4.
Trend charts. 5. Health/lab composition or results. 6. Medical history
and related records. 7. Contextual actions.

Use a single-column layout by default. Two-column metric cards can be
used when there is enough width. Avoid squeezing multiple charts
side-by-side on small screens.

### Mobile chart behavior

-   Use touch-friendly charts with readable axes and labels.
-   Provide tap/press tooltips for exact values and timestamps.
-   Do not rely only on tiny hover tooltips.
-   Allow a chart to expand into a full-screen or detail view when more
    context is needed.
-   Clearly show units, time range, and missing-data gaps.
-   Avoid smoothing that changes the apparent clinical meaning of the
    data.

### Mobile interaction

-   Minimum 44--48dp touch targets.
-   Use bottom sheets for short contextual choices when appropriate.
-   Use full-screen routes for complex forms and detailed records.
-   Avoid tiny icon-only controls.
-   Keep primary actions reachable without covering important content.
-   Confirm destructive actions and actions that affect patient records.

## 7. Web application design

Web is the broad clinical workspace for detailed patient review and
monitoring.

### Desktop layout

Use a stable dashboard frame: - Left navigation rail or sidebar. - Top
header with search, notifications, and user profile. - Main content area
with a clear page title and breadcrumbs. - Responsive card grid for
patient details, metrics, charts, and reports.

Suggested desktop layout: - Navigation rail/sidebar: 64--240px depending
on collapsed/expanded mode. - Main content max width: approximately
1440px or project-appropriate. - Page gutters: 24--32px. - Grid gap:
16--24px. - Use a 12-column grid or CSS grid with named regions.

### Patient dashboard composition

For a patient detail view: - Patient summary and issue card near the
top. - Vitals as a pair or row of comparable cards. - Anatomy
visualization in a large dedicated panel. - Lab/health composition panel
with clear values and units. - Related history and events below or in
tabs.

Do not force the anatomy viewer to compete with every metric. Give it
sufficient space and a clear purpose.

### Web interaction patterns

-   Use breadcrumbs for deep navigation.
-   Use hover states and keyboard focus states.
-   Support keyboard navigation for menus, tables, tabs, and dialogs.
-   Use side panels or drawers for contextual detail where it avoids
    losing page context.
-   Preserve filters and table state when users return from a detail
    page.
-   Provide tooltips for icon-only controls and chart data points.
-   Use sticky headers only when they improve long-page usability.

## 8. Admin panel design

The admin interface is an operational tool. Prioritize speed, accuracy,
traceability, and safe permissions over decorative presentation.

### Admin information architecture

A typical structure may include: - Overview - Patients - Doctors /
clinicians - Appointments - Medical records - Measurements / devices -
Reports and analytics - Messages or support - Users and roles - Audit
logs - Settings

Only implement sections required by the actual product. Do not invent a
feature just because it appears in this example.

### Admin dashboard

Use: - KPI cards with clearly defined time periods. - Trend charts with
labels, units, and data source context. - Recent activity or audit
events. - Operational queues such as pending appointments or records
requiring review. - Clear filters and drill-down links.

Every KPI must define what is counted, the period, and where the data
comes from. Avoid vanity metrics with no operational meaning.

### Admin tables

-   Use clear column labels and predictable alignment.
-   Align numeric values consistently.
-   Provide search, filters, sorting, and pagination where appropriate.
-   Keep row actions in a consistent location.
-   Use bulk actions only when the user's permissions allow them.
-   Preserve filters and pagination when navigating back.
-   Support responsive horizontal scrolling or an intentional mobile
    table alternative.
-   Make empty, loading, and error states explicit.
-   Avoid showing sensitive patient data in columns unless the user's
    role needs it.

### Roles and permissions

-   Enforce permissions in the backend; hiding a button is not
    authorization.
-   Reflect the user's permissions in the UI without exposing
    unauthorized data.
-   Require confirmation for destructive or irreversible operations.
-   Record sensitive administrative actions in an audit trail.
-   Show the actor, action, target, timestamp, and outcome in audit
    views when the data is available.
-   Avoid displaying secrets, tokens, or full sensitive identifiers.

### Admin forms

-   Group fields into logical sections.
-   Use clear labels, helper text, and validation.
-   Explain permission or status changes before saving.
-   Prevent accidental double submission.
-   Display a meaningful success or failure message.
-   Preserve entered values after recoverable errors.

## 9. Responsive system across mobile, tablet, and desktop

Use content-driven breakpoints rather than designing around one device
model.

Suggested starting breakpoints: - Small mobile: below 360px. - Mobile:
360--599px. - Tablet: 600--899px. - Desktop: 900--1199px. - Wide
desktop: 1200px and above.

These are starting points, not hard rules. Adjust when the content needs
a different breakpoint.

### Responsive rules

-   Mobile: single-column flow, bottom navigation, compact app bar.
-   Tablet: two-column content where appropriate, collapsible navigation
    rail.
-   Desktop: sidebar/navigation rail, top bar, multi-column dashboard.
-   Wide desktop: expand chart and data panels without making text lines
    excessively long.
-   Keep critical actions visible and usable at every width.
-   Never simply scale desktop text and controls down to fit a phone.
-   Test long names, large text settings, translated strings, and empty
    data.

## 10. Data visualization and clinical metrics

### Chart standards

Every chart should communicate: - Metric name. - Unit. - Time range. -
Current or latest value, if available. - Previous/reference value, if
meaningful and sourced. - Data timestamp and source where relevant. -
Missing data and gaps honestly.

Use line charts for time-series trends, bars for comparisons, and gauges
only when the score has a well-defined interpretation. Do not use a
gauge to imply an overall health status unless a validated scoring
method exists.

### Visual rules

-   Use thin, readable grid lines.
-   Keep axes and labels legible.
-   Avoid 3D charts.
-   Use consistent series colors.
-   Provide a legend when multiple series are shown.
-   Show exact values on interaction.
-   Do not crop axes in a way that exaggerates changes.
-   Do not interpolate or smooth missing measurements in a misleading
    way.
-   Clearly distinguish measured, calculated, estimated, and manually
    entered values.

### Clinical safety

-   UI presentation is not medical validation.
-   Do not infer diagnoses or recommend treatment from visual trends.
-   Do not label a patient "healthy" based on an arbitrary percentage or
    score.
-   Abnormal thresholds must come from a clinically approved source and
    account for relevant context.
-   Include disclaimers and review workflows where required by the
    product's intended use.
-   Keep clinical content and decorative dashboard copy separate.

## 11. Accessibility, localization, and privacy

### Accessibility

-   Maintain strong contrast for text and controls.
-   Use semantic HTML on web and semantic widgets/labels on Flutter.
-   Provide accessible names for icon-only actions.
-   Ensure logical focus order and visible keyboard focus.
-   Do not rely on color alone for status.
-   Respect system text scaling and zoom.
-   Make charts available in a text/table form where practical.
-   Avoid motion that cannot be reduced when the platform requests
    reduced motion.

### Localization

-   Externalize every user-facing string.
-   Support long translations and flexible layouts.
-   Format dates, times, measurements, and numbers using locale-aware
    utilities.
-   Support RTL languages with directional layout primitives.
-   Test mixed-script content and numerals.
-   Do not concatenate translated fragments to build sentences.

### Privacy and security

-   Show only the minimum patient information required for the task.
-   Avoid sensitive details in push notifications and lock-screen
    previews by default.
-   Mask sensitive fields when appropriate.
-   Use role-aware navigation and data access.
-   Do not store authentication tokens in insecure client storage.
-   Do not log patient data or credentials.
-   Ensure exports and downloads follow permission rules.
-   Provide a clear sign-out and session-expiration experience.

## 12. Engineering guidance

### Before implementation

1.  Inspect the existing repository, framework, architecture,
    dependencies, routes, and design tokens.
2.  Identify the target: mobile app, patient-facing web app, clinician
    workspace, or admin panel.
3.  Map the actual user roles and permitted actions.
4.  Identify data sources and API contracts.
5.  Reuse existing state management, routing, charting, and icon
    libraries when suitable.
6.  Define shared design tokens before building screens.

### Flutter

-   Use `ThemeData`, `ColorScheme`, and `TextTheme`.
-   Keep shared tokens in a theme/design-system layer.
-   Use `SafeArea`, slivers, responsive constraints, and keyboard insets
    correctly.
-   Extract reusable components with clear responsibilities.
-   Keep business logic out of presentation widgets.
-   Use the state-management approach already present in the project.
-   Use a single consistent icon package.
-   Add loading, empty, error, and retry states.
-   Test compact and large device sizes.

### React / web

-   Use the framework and conventions already present.
-   Use semantic HTML and accessible controls.
-   Build shared tokens as CSS variables or the project's theme system.
-   Use CSS Grid/Flexbox and responsive layout primitives.
-   Avoid fixed absolute positioning for primary layout.
-   Keep components composable and avoid monolithic page components.
-   Use a consistent icon package.
-   Handle loading, empty, error, permission-denied, and success states.

### Shared frontend architecture

A possible feature-based structure: - `app/` --- app shell, routing,
providers, global configuration. - `design-system/` --- tokens,
typography, icons, shared components. - `features/patients/` -
`features/appointments/` - `features/measurements/` -
`features/analytics/` - `features/reports/` - `features/admin/` -
`shared/` --- utilities and cross-feature primitives.

Adapt this to the existing project. Do not restructure a working
codebase merely to match this example.

### API and data handling

-   Use typed models and explicit API contracts.
-   Represent missing, stale, loading, and failed data distinctly.
-   Display units and timestamps from the source.
-   Do not hardcode patient or clinical values in production.
-   Keep mock data clearly separated and labelled as mock/demo data.
-   Handle pagination, filtering, and sorting at the correct layer.
-   Prevent stale data from appearing current.
-   Never silently convert units without showing or validating the
    conversion.

## 13. Motion and micro-interactions

Use restrained motion to clarify state: - Short transitions for tabs,
drawers, and selected filters. - Subtle hover and press feedback. -
Skeleton loading rather than layout jumps. - Smooth chart updates only
when they do not obscure clinical changes. - Clear confirmation feedback
after successful actions.

Avoid: - Constant pulsing or decorative motion. - Excessive parallax. -
Animated values that make clinical measurements difficult to read. -
Motion that delays urgent workflows. - Animations that ignore
reduced-motion preferences.

## 14. Required implementation states

For every data-driven screen, consider: - Initial loading. - Partial
loading. - Loaded with data. - Loaded with no data. - API/network
error. - Permission denied. - Stale or out-of-date data. - Offline
state, if supported. - Invalid or incomplete data. - Success after a
user action.

For every form or action, consider: - Idle. - Focused. - Validation
error. - Submitting. - Success. - Recoverable failure. - Disabled due to
permission or missing prerequisites.

## 15. Quality assurance checklist

### Design consistency

-   [ ] Mobile, web, and admin use the same design tokens.
-   [ ] Typography and spacing are consistent.
-   [ ] Iconography comes from one coherent icon family.
-   [ ] Card radius, border, and elevation are consistent.
-   [ ] Status colors have consistent meanings.
-   [ ] No unnecessary gradients, glass effects, or heavy shadows.

### Clinical correctness

-   [ ] All measurements include units.
-   [ ] Dates and time ranges are visible.
-   [ ] Data source and freshness are clear where relevant.
-   [ ] Missing data is not disguised as zero.
-   [ ] No unsupported diagnosis, health score, or medical claim is
    displayed.
-   [ ] Anatomy and clinical terminology have been reviewed
    appropriately.

### Functionality

-   [ ] Every visible control works.
-   [ ] Navigation and back behavior work.
-   [ ] Filters, sorting, pagination, and search work.
-   [ ] Loading, empty, error, and permission states exist.
-   [ ] Forms validate and prevent duplicate submission.
-   [ ] Role permissions are enforced by the backend.

### Responsive and accessible

-   [ ] Small mobile, large mobile, tablet, and desktop have been
    tested.
-   [ ] No horizontal overflow or clipped content.
-   [ ] Keyboard navigation works on web.
-   [ ] Screen-reader labels exist.
-   [ ] Text scaling and long translations are supported.
-   [ ] Color is not the only status indicator.
-   [ ] Reduced motion is respected.

### Security

-   [ ] Sensitive data is not exposed in logs or notifications.
-   [ ] Exports respect permissions.
-   [ ] Session expiration is handled.
-   [ ] Administrative actions are auditable where required.

## 16. Execution workflow for an AI coding agent

When the user asks to implement this design:

1.  Inspect the repository and identify the relevant app(s).
2.  Read the existing project instructions and local skill files.
3.  Determine whether the request targets mobile, web, admin, or all
    three.
4.  Identify the current brand, routes, roles, data models, API
    contracts, and dependencies.
5.  Create or align the shared design tokens.
6.  Build the responsive application shell and navigation.
7.  Implement reusable components before duplicating patterns across
    screens.
8.  Implement each screen with realistic data states and working
    interactions.
9.  Connect to real APIs where available; otherwise use clearly labelled
    mock data.
10. Verify responsive behavior, accessibility, and permission states.
11. Run formatter, linter, static analysis, and tests available in the
    repository.
12. Report changed files, completed behavior, assumptions, and remaining
    backend or clinical dependencies.

Do not: - Replace the existing architecture without a compelling
reason. - Add a dependency when an existing one already solves the
problem. - fabricate API endpoints, medical values, patient identities,
ratings, or diagnoses. - use emoji as production icons. - build a
desktop-only interface and shrink it for mobile. - leave buttons or menu
items nonfunctional. - claim that a clinical score or anatomical
assessment is medically validated without evidence.

## 17. Prompt template for using this skill

When invoking this skill in a coding agent, use a task prompt such as:

> Follow the Cross-Platform Clinical Dashboard Design Skill. First
> inspect the existing repository and identify its frameworks,
> architecture, design tokens, routes, dependencies, and API contracts.
> Then implement the requested feature consistently across the mobile
> app, web app, and admin panel where applicable. Use the shared
> clinical SaaS visual language: cool neutral canvas, white rounded
> surfaces, cobalt-blue accent, precise typography, coherent icons,
> clear clinical data visualization, and responsive layouts. Preserve
> the existing architecture, connect real interactions and APIs,
> implement all loading/empty/error/permission states, and run the
> available checks. Do not invent medical data or clinical claims.
