---
name: Lazo
description: "Sincronización local de fotos y vídeos entre Android y ordenador."
colors:
  background: "#282A36"
  background-deep: "#21222C"
  background-viewer: "#191A21"
  panel: "#343746"
  panel-raised: "#424450"
  selection: "#44475A"
  primary-container: "#493A60"
  secondary-container: "#55394B"
  tertiary-container: "#354953"
  error-container: "#5A3035"
  foreground: "#F8F8F2"
  foreground-muted: "#C6C7D4"
  comment: "#6272A4"
  primary: "#BD93F9"
  secondary: "#FF79C6"
  info: "#8BE9FD"
  success: "#50FA7B"
  warning: "#FFB86C"
  error: "#FF5555"
  error-text: "#FF8080"
  inverse-primary: "#815CD6"
typography:
  title:
    fontFamily: "Roboto"
    fontSize: "22px"
    fontWeight: 400
    lineHeight: 1.27
  body:
    fontFamily: "Roboto"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.43
  label:
    fontFamily: "Roboto"
    fontSize: "12px"
    fontWeight: 500
    lineHeight: 1.33
rounded:
  card: "12px"
  dialog: "16px"
  field: "12px"
components:
  sync-fab:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.background}"
    rounded: "16px"
  media-card:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.foreground}"
    rounded: "{rounded.card}"
  input-field:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.foreground}"
    rounded: "{rounded.field}"
  navigation-tabs:
    textColor: "{colors.primary}"
    typography: "{typography.label}"
  status-success:
    textColor: "{colors.success}"
  status-error:
    textColor: "{colors.error-text}"
---

# Design System: Lazo

## Overview

**Creative North Star: "Hoja de contactos"**

Lazo uses a photo-first contact sheet: a regular field of recognizable
thumbnails, with transfer status readable at a glance. Dracula Classic supplies
the dark ground and a restrained set of bright accents; standard Material 3
components keep familiar Android and desktop controls. Roboto and native
platform behavior remain in place.

The same visual language serves Android folder selection, QR pairing, queue
monitoring and cleanup, as well as the desktop library, albums, pairing and
settings. The photos stay visually dominant, while state always has both a
color and a label or icon. The interface describes local-network transfer and
never implies cloud storage.

**Key Characteristics:**
- Photo-first, contact-sheet rhythm.
- Dracula Classic colors on a dark, layered surface.
- Familiar Material 3 controls across mobile and desktop.
- Transfer states use color together with text or an icon.

## Colors

Dracula's purple leads primary actions; pink and cyan distinguish supporting
actions, while green, orange and red communicate success, caution and errors.
Soft foreground text carries secondary copy; muted blue is reserved for
non-text details such as outlines.

### Primary
- **Dracula Purple**: Primary actions, active tabs and focus.
- **Deep Purple Container**: Filled primary-control container states.

### Secondary
- **Dracula Pink**: Secondary emphasis and supporting actions.
- **Deep Pink Container**: Secondary container states.

### Tertiary
- **Dracula Cyan**: Informational and action feedback.
- **Deep Cyan Container**: Tertiary container states.

### Neutral
- **Dracula Background**: Main app canvas.
- **Deep Background**: App bars and recessed surfaces.
- **Viewer Black**: Full-screen photo viewing.
- **Panel**: Cards, dialogs and filled fields.
- **Raised Panel**: Raised surfaces and transient feedback.
- **Selection**: Selected rows, dividers and selection surfaces.
- **Dracula Foreground**: Primary text and icons.
- **Muted Foreground**: Secondary text and hints; keep it readable on dark
  surfaces.
- **Comment Blue**: Non-text outlines and borders only.
- **Error Text Red**: A lighter red for error copy on panels; reserve the
  classic red for icons and compact marks.
- **Inverse Purple**: Inverse primary role.

### Named Rules
**The Legible State Rule.** Pair every transfer-state color with a label or
icon; color alone never communicates status.

**The Photo-First Rule.** Keep state marks compact and away from the important
content of a thumbnail.

## Typography

**Display Font:** Roboto (native platform fallback)
**Body Font:** Roboto (native platform fallback)
**Label/Mono Font:** Roboto; no decorative monospaced treatment

**Character:** Material 3's straightforward hierarchy keeps filenames,
counts and transfer feedback quick to scan. Use the platform text scale and
weight rather than introducing a display face.

### Hierarchy
- **Title** (regular, 22px, 28px line height): Screen and app-bar titles.
- **Body** (regular, 14px, 20px line height): Supporting copy, filenames and
  transfer details.
- **Label** (medium, 12px, 16px line height): Tabs, status labels and compact
  controls.

### Named Rules
**The Native Type Rule.** Keep Roboto and the default Material 3 type roles;
do not introduce a decorative display font.

## Layout

On Android, preserve the app bar and its actions, the Cola/Sincronizadas tabs,
the thumbnail grid and the sync floating action button. The grid is the main
surface and supports pinch resizing; keep its contact-sheet rhythm and let
photos remain the focal point. Folder selection, pairing and cleanup stay
separate tasks.

On desktop, retain the library sidebar, search and sort controls beside the
photo grid. Keep navigation and filters grouped, with the gallery receiving
the largest share of the window. Use the existing responsive grid behavior
rather than imposing a fixed column count.

## Elevation & Depth

Depth comes primarily from tonal layering: the app canvas, deep app-bar
surface, panels and selected surfaces each have a distinct Dracula color.
Photo cards retain the restrained default Material 3 lift; avoid adding
decorative shadows or stacking borders and elevation on the same surface.

## Shapes

Use gently rounded Material 3 forms: cards and fields use 12px corners, dialogs
use 16px corners, and the sync FAB keeps its native shape. Clip thumbnails to
their card shape. Use full outlines for fields and focus states; do not add
one-sided accent bars.

## Components

### Buttons
- **Character:** Familiar, high-contrast Material 3 controls.
- **Primary sync action:** Dracula purple with a dark foreground; keep the
  FAB as the clearest action on the queue screen.
- **Icon actions:** Use native icon buttons and preserve their existing
  tooltips and semantics.
- **Focus:** Use the purple primary role or cyan information role, with a
  visible native focus treatment.

### Cards / Containers
- **Corner style:** 12px for photo cards; 16px for dialogs.
- **Background:** Panel for cards and dialogs; raised panel for transient
  surfaces.
- **Shadow strategy:** Use the restrained Material 3 default only.
- **Content:** Thumbnails lead; filenames and status remain secondary and
  readable.

### Inputs / Fields
- **Style:** Filled panel, readable foreground, 12px corners and a full
  outline.
- **Focus:** Purple outline; errors use Dracula red.
- **Hint and label text:** Muted foreground, never the low-contrast comment
  blue.

### Navigation
- **Mobile:** Preserve the Cola/Sincronizadas tabs. The active label and
  indicator use Dracula purple; inactive labels use muted foreground.
- **Desktop:** Keep the existing sidebar and selection behavior. Selected
  surfaces use the selection tone and remain distinguishable from hover.

### Transfer Status
- **Success:** Green with an explicit synchronized label or icon.
- **In progress / information:** Purple or cyan with visible progress or
  explanatory text.
- **Caution:** Orange with explanatory text.
- **Error:** Classic red for compact icons; the lighter error-text red for
  copy on panels.

## Do's and Don'ts

### Do:
- **Do** use the Dracula Classic palette consistently on both apps.
- **Do** keep body and hint text in the foreground or muted-foreground roles.
- **Do** show transfer states through both color and text or icon.
- **Do** preserve QR pairing, folder selection, queue actions and explicit
  deletion as separate flows.
- **Do** keep thumbnails recognizable and state marks compact.

### Don't:
- **Don't** use comment blue for text; reserve it for non-text details.
- **Don't** cover important photo content with selection or sync marks.
- **Don't** add vampire-themed decoration or change product behavior to fit
  the palette.
- **Don't** imply cloud storage or automatic deletion of originals.
