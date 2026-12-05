# AMS Hand Over - Specification (0.1)

## Purpose
Send files from the iPhone to the Mac reliably through iCloud Drive. No file is lost: it is copied into the shared inbox and checked before the phone deletes anything.

## Targets
- `AMSHandOver`: iOS 18+, iPhone only (`TARGETED_DEVICE_FAMILY 1`), `com.schabbauer.AMSHandOver`.
- `AMSHandOverShare`: Share extension, `com.schabbauer.AMSHandOver.Share`. Accepts files, images, movies, web links, text.
- `AMSHandOverMac`: macOS 15, menu bar app (no Dock icon), `com.schabbauer.AMSHandOverMac`. Sandboxed in Release.
- Team D24ENP83QQ. Version 0.1, build 1.

## Transport (Core, `Transport.swift`)
Protocol `HandOverTransport` with one folder `root` and `root/Inbox/`. Two implementations of `FolderTransport`:
1. iCloud: root = `<ubiquity container iCloud.com.schabbauer.AMSHandOver>/Documents` (production).
2. Local folder: root from environment `HANDOVER_LOCAL_ROOT` or launch argument `-handoverLocalRoot <path>`; dev builds (`HANDOVER_LOCAL` flag: Debug and Local configurations) fall back to a folder inside the app.
Layout: `Inbox/<file>`, `Inbox/<file>.receipt` (JSON: name, savedAs, receivedAt), `Sent/<uuid>.json` (the phone's Sent list, shared by app and extension without an app group).
Writing: copy to `Inbox/.partial-<uuid>`, compare bytes with the original, rename to the final name. A name is "taken" if the file or its receipt exists.

## Rules (one test each, `Core/Tests`)
- Name clash: `Name.ext` becomes `Name 2.ext`, `Name 3.ext` ... (`NameClash.unique`).
- Half-uploaded: hidden/partial names, receipts, iCloud placeholders (`.Name.icloud`) and items whose download status is not current are skipped; placeholders are asked to download (`InboxRules.readiness`).
- Receipt: after moving a file the Mac writes `<name>.receipt`; the phone sees it, marks the file Delivered and removes the receipt.
- Never overwrite: the Mac move picks the first free name in the destination, also when the name appears while moving (coordinated move, retry).
- Never lose: the phone deletes its temporary copy only after the verified copy; a failed move leaves the file in the inbox for the next scan.

## iPhone app
Big full-colour "Send files" button, then Files (document picker, many) or Photos and Videos (photos picker, many). Sent list: orange clock = Waiting, green tick = Delivered (shows the name it was saved as). Problems in plain words in a red box. Settings (gear): How it works, Signs in this app, What's new, version. Pull to refresh; refreshes when the app opens.
Share extension: reads what is shared into a staging folder (web link becomes `.webloc`, text becomes `.txt`), Cancel / Send.

## Mac app
Menu bar item: Last received (5, click shows in Finder), Open folder, Settings..., Quit AMS Hand Over (last). Watching: NSFilePresenter on the inbox, NSMetadataQuery in iCloud mode, 5-second timer as safety net. Destination default `~/Downloads/Hand Over/`, changeable (folder picker, security-scoped bookmark). Notification "Received n files" with action Show in Finder. Open at login (SMAppService). Settings: General (folder, login; Cancel/Save, Escape = Cancel), How it works, What's new.
Launch arguments for demos: `-handoverLocalRoot`, `-handoverDestination`.

## Configurations and signing
- `Release`: entitlements with iCloud container `iCloud.com.schabbauer.AMSHandOver` (icloud-container-identifiers, icloud-services CloudDocuments, ubiquity-container-identifiers). Needs the container registered at Apple; until then the Mac Release build stops with "No profiles found".
- `Local`/`Debug`: empty entitlements (Mac not sandboxed), local-folder transport.

## Icon
`Tools/make-icon.py`: flat blue, white hand-drawn arrow into a tray, 1024 RGB opaque. Writes both asset catalogs.

## Not in 0.1
Real pictures in How it works (placeholders), clean-up of old receipts if the Mac is off for long, background sending.
