---
version: 1
slug: "apps-mobile-lib-ui-status-screen-dart"
primary_target: "apps/mobile/lib/ui/status_screen.dart"
related_targets: ["apps/mobile/lib/ui/folders_screen.dart","apps/mobile/lib/ui/pairing_screen.dart","apps/mobile/lib/ui/synced_cleanup_screen.dart","apps/desktop/lib/ui/gallery_screen.dart","apps/desktop/lib/ui/pairing_dialog.dart","apps/desktop/lib/ui/settings_screen.dart"]
---

## Scope

Mode: Operate. Apply one Dracula visual system to Android status, folder selection, pairing and cleanup screens, and to desktop gallery, albums, pairing and settings. Preserve all existing navigation, labels, actions, and sync behavior.

## Audience and task

At home, the user selects photos on an Android phone, pairs it to their own computer by QR, and monitors local-network transfers. The screen must make the chosen media and each transfer state easy to scan. No cloud is used; originals remain unless the user explicitly deletes them.

## Direction contract

THESIS: The photo sheet leads; Dracula's color language makes each transfer state immediately legible without changing how Lazo works.

OWN-WORLD: Dracula Classic on standard Material 3 components. Background #282A36, deep surface #21222C, panel #343746, selected surface #44475A, foreground #F8F8F2, purple #BD93F9, pink #FF79C6, cyan #8BE9FD, green #50FA7B, orange #FFB86C, red #FF5555. Keep Roboto and native controls; reserve muted #6272A4 for non-text details.

STORY: The user sees the queue, recognizes each photo, and reads its state from both a Dracula color and an explicit label or icon. Sync remains the primary action; pairing, folder selection, and deletion remain distinct.

FIRST VIEWPORT: Keep the current Lazo app bar and actions, Cola/Sincronizadas tabs, thumbnail grid, and sync FAB. Give the grid a clear contact-sheet rhythm and state marks that do not obscure photos. The desktop library keeps its sidebar, search, sort, and photo grid in the same palette.

FORM: Hoja de contactos, candidate 1, seed:116bbee23a84ded3.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
