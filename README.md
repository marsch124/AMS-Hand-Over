# AMS Hand Over

Sends files from the iPhone to the Mac through iCloud Drive, reliably (for when AirDrop fails).

- **iPhone app** (`AMSHandOver`): big "Send files" button (Files or Photos, many at once), "Hand Over" in the Share sheet of any app (files, pictures, links, text), and a Sent list: Waiting or Delivered.
- **Mac app** (`AMSHandOverMac`, menu bar): watches the inbox, takes finished files into `~/Downloads/Hand Over/` (changeable), writes a receipt, posts "Received n files".
- **Core** (`Core/`, Swift package `HandOverCore`): the transport (iCloud container or a plain local folder), name clashes, the receiver, the Sent list. Rule tests: `swift test --package-path Core`.

**Build:** `xcodegen generate`, then open `AMSHandOver.xcodeproj`. Configurations: `Release` (iCloud container `iCloud.com.schabbauer.AMSHandOver`, needs it registered with Apple), `Local` and `Debug` (no iCloud entitlement, local-folder transport).
**Mac install:** `Tools/install.sh Local` (or `Release` once the container exists).
**Demo without iCloud:** start the Mac app with `-handoverLocalRoot /some/folder -handoverDestination /other/folder` and drop files into `/some/folder/Inbox/`.

Specification: `Docs/SPEC.md`. Version 0.2 (1), 5 December 2026.
