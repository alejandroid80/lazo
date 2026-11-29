# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

People who want to copy or synchronize photos and videos from their Android
phone to their own computer.

## Product Purpose

Lazo transfers selected photos and videos from an Android phone to a
desktop companion over the same local network. Success means the selected
media is available on the paired computer without relying on a cloud service,
while the originals remain on the phone unless the user explicitly deletes
them.

## Positioning

Lazo pairs the phone and computer by QR code, then transfers selected
media directly over the local network without a cloud intermediary.

## Operating Context

1. The user opens the desktop companion on the computer and uses its pairing
   QR code.
2. The Android app scans the code and pairs with that computer.
3. The user chooses which media folders to synchronize and starts or monitors
   the transfer queue.
4. The user can review pending and synchronized media. Removing synchronized
   media from the phone is a separate, explicit action.

Both devices need to be reachable on the same local network during transfer.

## Capabilities and Constraints

- The Android app discovers media albums and lets the user select which
  folders to synchronize.
- The mobile app tracks pending and synchronized items in a queue.
- The desktop companion receives the selected media over the local network.
- Pairing uses a QR code containing the desktop connection details.
- Lazo does not use a cloud service for this transfer.
- The current transfer protocol uses HTTP without TLS; transfers should stay
  on a trusted local network.
- Synchronization does not automatically delete the phone's originals.
- Deletion is a separate user action and remains subject to Android's media
  permissions.
- The repository includes an Android mobile app and a desktop app. The desktop
  app is developed and exercised on Linux; support for other desktop operating
  systems is not confirmed here.

## Brand Commitments

The product name is Lazo.

## Evidence on Hand

- Android application and media-selection flow: `apps/mobile/`
- Desktop companion and local sync service: `apps/desktop/`
- Shared pairing and sync protocol: `packages/core/`
- No user-provided testimonials, customer counts, benchmarks, or external
  endorsements are on hand; future work must not invent them.

## Product Principles

- Keep photo and video transfers local to the user's network.
- Let users choose the folders that enter the sync queue.
- Preserve originals unless the user explicitly requests deletion.
- Make pairing straightforward through a QR code.
- Show the user which items are pending and which have synchronized.
