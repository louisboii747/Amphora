---
name: Amphora Native
direction: A - Native and quiet
platform: macOS
colors:
  accent-light: "#8B445B"
  accent-dark: "#AA5A75"
  text: system primary
  secondary-text: system secondary
  surface: system window and sidebar materials
typography:
  family: system San Francisco
  title: ContentUnavailableView system title
  body: system body
  sidebar: system sidebar row
spacing:
  unit: 8pt
  sidebar-footer: 16pt
layout:
  default-window: 960x640pt
  minimum-content: 720x480pt
  sidebar: 180-280pt, ideally 210pt
  description-maximum: 400pt
shapes:
  controls: system defaults
---

## Overview

Amphora uses the native and quiet direction selected for its first milestone. The Focus reference informed the restraint and clear hierarchy; desktop conventions, system typography and Amphora's existing branding take precedence over the reference's mobile layout and fonts.

## Colors

Use semantic primary and secondary text, native selection highlights and system surfaces. The accent asset derives its rose and burgundy tones from the existing logo, with a lighter rose for dark appearance. Let macOS render sidebar selection and accessibility contrast. Follow macOS by default, with a persisted System, Light or Dark override in Settings. Do not paint a custom background over the split view.

## Typography

Use San Francisco through semantic SwiftUI styles. Empty states use ContentUnavailableView's native symbol, title and description hierarchy. Keep supporting copy brief and readable. Avoid custom font dependencies and marketing headlines in the application.

## Layout

Use a two-column NavigationSplitView with a persistent source list and one detail destination. Library, Bottles and Settings share the same navigation model. Place a small brand mark and app name in the sidebar footer. Centre the short empty states in the detail area, with descriptions constrained to a readable width.

## Shapes

Use standard macOS rows, focus rings, selection, toolbar and window controls. Preserve the logo's existing transparent silhouette. Do not introduce decorative cards, custom window chrome or additional rounded panels.

## Components

- Native List sidebar with one SF Symbol and one title per destination.
- ContentUnavailableView for each unavailable feature area, with an honest explanation and no simulated actions.
- Standard menu commands for navigation, Settings and reopening the main window.
- Existing logo for the Dock icon and a decorative sidebar mark.
- Native grouped Settings form with a segmented System, Light and Dark appearance control.
- Wine Runtime section with one native executable picker, selectable path, progress, cancellation and an honest version-check result. Keep errors and reported versions readable; do not imply game compatibility or hide sandbox failures.

## Do's and Don'ts

- Follow the selected appearance while retaining the Mac's accessibility settings; System follows macOS.
- Keep pointer, keyboard and VoiceOver paths consistent.
- Explain the current milestone's limits in plain language.
- Add controls only when their underlying functionality exists.
- Preserve the existing logo, product name and MIT licence.
- Avoid decorative animations, unrequested themes, faux game artwork and nonfunctional buttons.
