---
description: Design and implement polished, production-quality mobile
  app interfaces inspired by the supplied healthcare appointment app
  reference. Use for Flutter or other mobile frontend work involving
  visual design systems, navigation, cards, forms, icons, responsive
  layouts, accessibility, and interaction states.
name: professional-mobile-frontend-design
---

# Professional Mobile Frontend Design Skill

## Purpose

Create mobile interfaces that look and behave like a carefully
art-directed, production-ready product---not a collection of default
widgets.

Use the supplied healthcare-app reference as visual direction: - Calm,
modern, approachable healthcare experience. - White and very light
neutral surfaces with deep teal/green accents. - Rounded cards, soft
circular icon containers, subtle dividers, clear typography. - Doctor
profiles with portraits, specialties, ratings, fees, and clear booking
actions. - Appointment discovery, doctor search, doctor profiles,
scheduling, video consultation, messages, and appointment history. -
Bottom navigation with a visually distinct central action where
appropriate.

Treat the reference as inspiration, not a screen to copy
pixel-for-pixel. Preserve the app's own brand, information architecture,
and platform conventions.

## 1. Design principles

1.  **Clarity before decoration.** Every screen must have one obvious
    primary task.
2.  **Strong hierarchy.** Make page title, key information, primary
    action, and supporting metadata visually distinct.
3.  **Consistent components.** Reuse the same spacing, radii, colors,
    typography, icon sizes, and interaction patterns.
4.  **Warm and trustworthy.** Use restrained color, friendly
    portraits/illustrations, and concise human language.
5.  **Real content density.** Show enough useful information without
    overcrowding. Prefer scannable rows and cards.
6.  **Touch-first.** Controls must be easy to reach and have comfortable
    hit areas.
7.  **Accessible by default.** Never rely on color alone to communicate
    state.
8.  **Production completeness.** Design loading, empty, error, disabled,
    selected, and success states---not just the happy path.

## 2. Visual design system

Use these as starting tokens. Adapt them to the product brand, but do
not invent a new value for every component.

### Color palette

  Token            Suggested value   Usage
  ---------------- ----------------- ------------------------------------------------
  Primary          `#398F82`         Main buttons, selected tabs, active navigation
  Primary dark     `#267568`         Pressed states, stronger emphasis
  Primary soft     `#EAF4F1`         Chips, selected backgrounds, icon circles
  Background       `#F6F8F7`         App canvas
  Surface          `#FFFFFF`         Cards, sheets, navigation
  Text primary     `#202A2A`         Headings and main content
  Text secondary   `#778381`         Supporting text and metadata
  Border           `#E6ECE9`         Dividers, outlines
  Success          `#39866F`         Confirmed appointments
  Warning          `#D49B43`         Caution and pending states
  Error            `#C95F62`         Validation and destructive states
  Rating           `#F2C94C`         Star ratings only

Keep the palette restrained. Primary teal should be the main brand
accent; do not use several unrelated saturated colors on one screen.
Maintain sufficient text contrast.

### Typography

Use the platform's native high-quality sans-serif family unless the
product has a defined brand font.

Suggested hierarchy: - Screen title: 24--28sp, semibold/bold. - Section
title: 17--20sp, semibold. - Card title/name: 15--17sp, semibold. -
Body: 14--16sp, regular. - Metadata/labels: 11--13sp, regular or
medium. - Button: 14--16sp, semibold.

Use a small, consistent type scale. Avoid excessive uppercase, tiny grey
text, and long paragraphs. Use a line height around 1.35--1.5 for body
copy.

### Spacing and geometry

Use an 8-point spacing system: - 4: icon-to-label micro gap. - 8:
compact internal spacing. - 12: related elements. - 16: standard card
padding and screen gutter. - 20--24: section spacing. - 32: major
content separation.

Suggested geometry: - Screen horizontal padding: 20--24. - Card radius:
16--20. - Button radius: 12--16 or fully pill-shaped when the design
calls for it. - Input radius: 12--14. - Icon container: 48--60 square,
circular for categories. - Minimum interactive target: 44×44pt (prefer
48×48dp). - Use subtle 1px borders or very soft elevation; avoid heavy
shadows.

Do not make every element a card. Use whitespace, grouping, and dividers
to establish hierarchy.

## 3. Iconography

Icons are part of the design system. Do not mix emoji, random SVGs,
filled icons, and multiple icon libraries.

### Preferred icon system

For Flutter, use one consistent library such as `lucide_icons` /
`lucide_flutter` (choose the package compatible with the project's
Flutter version), or Material Symbols if the app already uses Material 3
icons. For React Native, use one consistent Lucide or Material icon
package.

Use outline icons for default states and filled/stronger variants only
for selected or active states. Keep stroke weight and visual size
consistent.

### Icon rules

-   Navigation icons: 22--24dp.
-   Inline action icons: 18--20dp.
-   Category icons: 24--30dp inside 48--60dp soft circular backgrounds.
-   Status icons: 16--18dp, always paired with a readable label where
    meaning could be unclear.
-   Use the same icon for the same action everywhere.
-   Give icon-only buttons an accessible semantic label.
-   Do not use an icon as a substitute for an unclear action label.

### Suggested icon mapping for a healthcare app

  Purpose                   Icon concept
  ------------------------- -----------------------------------
  Home                      house
  Doctors                   stethoscope
  Appointments / calendar   calendar-days
  Messages                  messages-square
  More / menu               layout-grid
  Search                    search
  Notifications             bell
  Filters                   sliders-horizontal
  Back                      chevron-left
  Add family member         user-round-plus
  Neurology                 brain
  Cardiology                heart-pulse
  Orthopedics               bone
  Pathology                 microscope
  Pediatrics                baby
  Dermatology               scan-face
  Oncology                  ribbon or a suitable medical icon
  Video consultation        video
  Microphone                mic
  Call                      phone
  Rating                    star
  Confirmed                 circle-check
  Location                  map-pin
  Time                      clock
  Fee/payment               wallet or credit-card

Icon availability differs between libraries. Select the closest
semantically correct icon from the chosen library; do not mix libraries
just to obtain one specific glyph. Medical specialty icons must remain
understandable and respectful.

## 4. Layout patterns

### App shell

-   Use a consistent safe-area-aware app shell.
-   Keep the primary navigation in a stable location.
-   Use a bottom navigation bar for 3--5 top-level destinations.
-   Give the active destination a clear selected state using both color
    and a label.
-   A raised central action is optional. Use it only if it represents
    the most important action and does not obscure navigation.
-   Respect system gesture areas and keyboard insets.

### Home / discovery

Recommended hierarchy: 1. Greeting and profile/avatar row. 2. Search or
prominent doctor-discovery banner. 3. Specialty category shortcuts. 4.
Popular or recommended doctors. 5. Upcoming appointment preview, if
relevant. 6. Persistent bottom navigation.

The top banner should contain a short headline, one clear action, and a
relevant image or illustration. Avoid putting several unrelated calls to
action inside it.

### Doctor list

Each doctor row/card should prioritize: - Portrait. - Doctor name. -
Specialty or qualification. - Rating and review count. - Consultation
fee. - One clear booking action.

Use consistent portrait dimensions and image treatment. Keep metadata
readable. Do not truncate essential names or credentials unnecessarily.

### Doctor profile

Use this order: 1. Portrait and identity. 2. Credentials, specialty,
rating, and reviews. 3. Short biography. 4. Specialty/experience
highlights. 5. Availability calendar. 6. Time-of-day selector and
available slots. 7. Persistent or clearly visible booking action with
fee.

Do not imply that a time slot is available unless availability data
confirms it. Distinguish selected, unavailable, and available slots
visually and textually.

### Appointment list

-   Separate Past, Upcoming, and Cancelled states with a clear segmented
    control or tabs.
-   Group appointments by date.
-   Show doctor, specialty/credential, time, and status.
-   Provide contextual actions such as view details, reschedule, or
    cancel.
-   Use confirmation before destructive or consequential actions.

### Video consultation

-   Make the doctor's video feed the visual focus.
-   Keep controls grouped at the bottom and large enough to tap.
-   Visually distinguish mute, camera, speaker, and end-call actions.
-   The end-call action must be clearly different from ordinary
    controls.
-   Show connection and permission states without blocking the entire
    screen unnecessarily.

## 5. Components and interaction states

Build reusable components rather than styling each screen independently.

Recommended component inventory: - `AppScaffold` -
`AppBottomNavigation` - `ScreenHeader` - `SearchField` - `FilterChip` -
`SpecialtyCategoryItem` - `DoctorCard` / `DoctorListTile` -
`RatingLabel` - `PriceLabel` - `AppointmentCard` - `DateSelector` -
`TimeSlotChip` - `PrimaryButton` - `SecondaryButton` - `StatusBadge` -
`EmptyState` - `ErrorState` - `LoadingSkeleton` - `Avatar`

Every interactive component must define: - Default state. - Pressed
state. - Focus state where supported. - Disabled state. - Selected state
where relevant. - Loading state for asynchronous actions. -
Error/validation state where relevant.

Buttons must communicate their action with concise verbs: "Book
appointment", "View profile", "Reschedule", "Join call". Avoid vague
labels such as "OK" when a more specific label is possible.

## 6. Forms and booking flow

-   Label every field; do not rely only on placeholder text.
-   Validate at the appropriate time and explain how to fix an error.
-   Preserve user input when a recoverable error occurs.
-   Make date and time selection states unmistakable.
-   Summarize the selected doctor, date, time, and fee before final
    confirmation.
-   Clearly communicate payment requirements and cancellation rules when
    those details are available.
-   Prevent accidental duplicate submissions and show progress during
    network requests.

## 7. Images and avatars

-   Use high-quality, consistent portrait images with similar crop,
    lighting, and scale.
-   Prefer a 1:1 portrait crop for doctor avatars.
-   Use a consistent radius (usually circular for avatars).
-   Provide a neutral fallback avatar and handle failed image loading.
-   Do not stretch images or use unrelated stock photos.
-   Avoid mixing photographic portraits with cartoon portraits on the
    same list unless intentionally art-directed.
-   Use illustrations for categories only when the entire category
    system follows one consistent illustration style.

## 8. Responsive behavior and platform quality

-   Design for small phones first, then scale to larger phones and
    tablets.
-   Use safe areas and avoid hard-coded screen coordinates.
-   Prevent horizontal overflow and clipped text.
-   Allow long names, translated labels, and dynamic content to wrap
    gracefully.
-   Support larger system font settings.
-   Ensure the keyboard does not cover the active field or submit
    button.
-   Use platform-native back behavior and navigation semantics.
-   Respect light/dark mode if the product supports it; define a
    complete dark palette rather than simply inverting colors.

## 9. Accessibility and localization

-   Maintain WCAG-appropriate contrast for text and controls.
-   Provide semantic labels for icon-only controls and meaningful image
    descriptions.
-   Do not encode appointment status only through color; include text or
    an icon.
-   Support screen readers and logical focus order.
-   Respect text scaling.
-   Avoid fixed-width text containers.
-   Externalize all user-facing strings for localization.
-   Allow for longer translations; do not assume English text lengths.
-   Format dates, times, currencies, and names using locale-aware
    utilities.
-   For right-to-left languages, use directional layout primitives and
    test navigation, icons, alignment, and mixed-language content.

## 10. Flutter implementation guidance

When the project uses Flutter:

-   Prefer a clear feature-first structure, for example:
    -   `lib/app/` for app setup, routing, theme, and dependency
        injection.
    -   `lib/core/` for shared tokens, utilities, and reusable UI.
    -   `lib/features/home/`
    -   `lib/features/doctors/`
    -   `lib/features/appointments/`
    -   `lib/features/messages/`
    -   `lib/features/profile/`
-   Keep design tokens in one theme file; avoid scattering raw colors
    and dimensions through widgets.
-   Use `ThemeData`, `ColorScheme`, `TextTheme`, and reusable component
    themes.
-   Use `SafeArea`, `CustomScrollView`, `SliverList`, and responsive
    constraints appropriately.
-   Prefer `const` widgets where possible.
-   Keep business logic out of presentation widgets. Use the
    state-management approach already established in the project.
-   Use stable keys for stateful list items where needed.
-   Handle loading, empty, error, and retry states explicitly.
-   Do not add a new dependency if the project already has a suitable
    icon or component library.
-   Avoid deeply nested widget trees by extracting meaningful
    components.
-   Test on at least one compact phone size and one larger phone size.

## 11. Quality checklist before delivery

### Visual

-   [ ] The screen has one clear primary action.
-   [ ] Typography, spacing, radii, and colors follow shared tokens.
-   [ ] Icons come from one consistent library and have consistent
    sizing.
-   [ ] Cards align and share consistent internal padding.
-   [ ] Text has sufficient contrast and is not unnecessarily tiny.
-   [ ] Images have consistent aspect ratios and fallbacks.
-   [ ] There is enough whitespace; the screen is not overcrowded.

### Functional

-   [ ] Every visible control has a real action.
-   [ ] Loading, empty, error, disabled, and selected states are
    implemented.
-   [ ] Forms validate and preserve user input appropriately.
-   [ ] Navigation and back behavior work.
-   [ ] Booking and payment actions prevent duplicate submissions.
-   [ ] No fake availability, ratings, prices, or user data are
    presented as real.

### Accessibility and engineering

-   [ ] Touch targets are comfortably sized.
-   [ ] Icon-only actions have semantic labels.
-   [ ] Text scaling and long translations are supported.
-   [ ] Safe areas and keyboard insets are handled.
-   [ ] No overflow or layout exceptions occur.
-   [ ] Components and tokens are reusable.
-   [ ] The app has been checked on real device/emulator dimensions.

## 12. How to work on a requested screen

When asked to build or redesign a screen:

1.  Inspect the existing project structure, theme, navigation,
    dependencies, and state-management approach before changing code.
2.  Identify the screen's primary user goal and required data.
3.  Reuse existing project conventions and components where possible.
4.  Define or reuse design tokens before building the screen.
5.  Build the complete screen with realistic content structure and all
    required states.
6.  Use consistent icons, not emoji placeholders.
7.  Connect controls to actual navigation, callbacks, or state. Never
    leave decorative controls pretending to work.
8.  Run formatting, static analysis, and available tests. Fix issues
    introduced by the change.
9.  Summarize changed files, behavior, and any assumptions or missing
    backend integrations.

Do not replace an existing architecture or add dependencies without a
clear reason. Do not fabricate API behavior. If backend data is
unavailable, use clearly identified mock data only for development and
keep it isolated from production logic.
