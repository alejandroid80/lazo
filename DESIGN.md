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

<!-- impeccable:design-map -->
Name: Lazo
Colors: primary: primary-container #493A60; secondary: secondary-container #55394B; tertiary: tertiary-container #354953; neutral: background #282A36; error: error-container #5A3035 (+16 more in the sidecar)
Fonts: Roboto (title, body, label)
Radius: card 12px, dialog 16px, field 12px
North Star: "Hoja de contactos"
Rules:
- The Legible State Rule. Pair every transfer-state color with a label or
- The Photo-First Rule. Keep state marks compact and away from the important
- The Native Type Rule. Keep Roboto and the default Material 3 type roles;
Don't:
- Don't use comment blue for text; reserve it for non-text details.
- Don't cover important photo content with selection or sync marks.
- Don't add vampire-themed decoration or change product behavior to fit
- Don't imply cloud storage or automatic deletion of originals.
Do:
- Do use the Dracula Classic palette consistently on both apps.
- Do keep body and hint text in the foreground or muted-foreground roles.
- Do show transfer states through both color and text or icon.
- Do preserve QR pairing, folder selection, queue actions and explicit
- Do keep thumbnails recognizable and state marks compact.
Full: .impeccable/design-full.md (read a section when you need its detail)
