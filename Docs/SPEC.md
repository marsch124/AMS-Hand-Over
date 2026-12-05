# AMS Hand Over - Specification (0.2, build 2)

## Purpose
Send files, pictures, text and links from the iPhone to the Mac (and files from the Mac to the iPhone) reliably through iCloud Drive. No file is lost: it is copied into the shared folder and checked before the sender deletes anything. One Mac, one iPhone, one person.

## Targets
- `AMSHandOver`: iOS 18+, iPhone only (`TARGETED_DEVICE_FAMILY 1`), `com.schabbauer.AMSHandOver`.
- `AMSHandOverShare`: Share extension, `com.schabbauer.AMSHandOver.Share`. Accepts files, images, movies, web links, text.
- `AMSHandOverMac`: macOS 15, menu bar app (no Dock icon), `com.schabbauer.AMSHandOverMac`. Sandboxed in Release. Declares document types (`public.item`) so "Open With" and `NSWorkspace.open(_:withApplicationAt:)` (used by AMS Quick Mark) reach it.
- Team D24ENP83QQ. Version 0.2, build 2. Colour: deep green (Palette.send; Quick Mark is the light green).

## Transport (Core, `Transport.swift`)
Protocol `HandOverTransport` with one folder `root` and these items:
`Inbox/<file>` (phone to Mac), `Inbox/<file>.handover-meta` (JSON: kind, createdAt), `Inbox/<file>.receipt` (JSON: name, savedAs, receivedAt), `Outbox/<file>` (Mac to phone), `heartbeat.json` (`{"lastSeen": epoch}`), `Sent/<uuid>.json` (the phone's Sent list, shared by app and extension without an app group).
Two implementations of `FolderTransport`: iCloud (`<ubiquity container iCloud.com.schabbauer.AMSHandOver>/Documents`) and a local folder (`HANDOVER_LOCAL_ROOT` or `-handoverLocalRoot <path>`; dev builds fall back to a folder inside the app).
Writing (`put`): chunked copy (4 MB, with progress) to `.partial-<uuid>`, byte comparison with the original, then the meta file, then rename to the final name. The meta is written first so the Mac never sees the file without its flag. A name is "taken" if the file or its receipt exists.

## Rules (one small test each, `Core/Tests`)
- Name clash: `Name.ext` becomes `Name 2.ext`, `Name 3.ext` ... (`NameClash.unique`). Never overwrite.
- Half-uploaded: hidden/partial names, receipts, metas, iCloud placeholders and items not fully downloaded are skipped (`InboxRules.readiness`).
- Receipt: after moving a file the Mac writes `<name>.receipt`; the phone marks the file Delivered and removes the receipt.
- Never lose: the sender deletes its temporary copy only after the verified copy; a failed move leaves the file in the inbox.
- Day folder (0.2): `DayFolder.name` = `yyyy-MM-dd`; the Mac puts files in `<destination>/2026-12-05/`.
- Screenshot rename (0.2): `ScreenshotName.renamed` = `Screenshot 2026-12-05 20.15.30.png` (extension lowercased, png if none). An item is a screenshot if the phone flagged it (`kind: screenshot`) or its name starts with "Screenshot" and it has no other flag. Other files keep their name.
- Clipboard routing (0.2): `ItemRouting.route`: kinds `text` and `link` go to the clipboard (`Receiver` calls its `textSink`, then removes the inbox file); `file` and `screenshot` go to the day folder. A `.webloc` gives its URL. The receipt says savedAs "Clipboard".
- Retry (0.2): `RetryPolicy.run` retries 3 times (waits 1, 2, 4 s), so 4 tries in all, then throws. Used by `Sender.sendWithRetry` (app and extension) and by the Mac's send to the iPhone.
- Big files (0.2): `BigFile.needsWarning`: over 100 000 000 bytes the phone asks Send or Cancel (app: alert; extension: alert).
- Heartbeat (0.2): the Mac writes `heartbeat.json` at launch and every 60 s. `Heartbeat.text` gives "Mac last seen just now / 2 min ago / 2 h ago / 2 days ago" or "Mac not seen yet"; fresh = 150 s or less.
- History (0.2): the Sent list and the From Mac list keep 30 days (`History`).
- Item flags (0.2): the phone sets `kind` from: Mark/strip screenshot, the photo's screenshot subtype, a PNG exactly screen-sized (`ScreenshotGuess`), `.webloc` (link), `.txt` from text (text), else file. If the meta has not synced yet the Mac falls back to the name.

## iPhone app
Main screen (compact list, green accent, SF Symbols): big full-colour Send button (Photos and Videos picker, multiple; Files picker, multiple); "Mac last seen ..." line (green tick when fresh, orange clock when not, "files wait in iCloud"); progress bar while sending (name, percent); Problems box (red); "Last screenshots" strip of the 5 newest screenshots (tap = Mark then send, press and hold = send now); "From your Mac" list; "Sent" list (orange clock Waiting, green tick Delivered, "Delivered as <name>" or "to the Mac clipboard"). Settings (gear): How it works, Signs in this app, What's new, version. Refreshes on open, pull and every 20 s.
Sending: one picked picture opens Mark first; several pictures or a video go straight away. Photos are sent as the original file. Files over 100 MB ask first. Failures retry quietly 3 times, then show a plain-words error; nothing is deleted.
From your Mac: the app imports `Outbox/` into `Documents/From Mac/` (copy, compare, then clear from iCloud); tap opens Quick Look, the share button shares, swipe removes; 30 days.
Photos access (`NSPhotoLibraryUsageDescription`) is needed only for the strip and for telling screenshots apart.

### Mark screen (`MarkView.swift`, `MarkModel.swift`)
Custom SwiftUI `Canvas`, no PencilKit. Header: Cancel, Undo (button, shake, Command-Z), Send to Mac (full colour). Tools: Arrow, Box (rounded rectangle), Line, Pen (3-pass smoothing, drawn through midpoints), Text (coloured box, bold, tap then type), Number (1, 2, 3 by order; "Start at" 1-20; Letters A B C), Crop (drag a rectangle; Reset crop; the outside is dimmed). Each tool has its own colour to begin with (arrow red, box orange, line blue, pen purple, text black, number green) from 7 colours (red, orange, yellow, green, blue, purple, black; no teal), remembered per tool; 3 thicknesses; a one-line hint under the picture says what the tool does. Positions are fractions of the picture, so the marks render the same at full size. Done renders with `ImageRenderer` at the picture's pixel size, crops, writes PNG "<name> marked.png" and sends it in one go; with no marks the original file is sent untouched.

## Share extension
Sends at once, no Send/Cancel screen: a small centred note (reading, sending with progress, "Handed over"). Web link becomes `.webloc` (kind link), text becomes `.txt` (kind text), files and pictures are copied (screenshot-sized PNG flagged). Over 100 MB: Send/Cancel alert. On an error the note shows the message and a Close button.

## Mac app
Menu bar item (symbol `tray.and.arrow.down`; files dropped on it go to the iPhone): Last received (5; files reveal in Finder, texts copy again), Send to iPhone... (file chooser), Open folder, Settings..., Quit AMS Hand Over (last). Watching: NSFilePresenter on the inbox, NSMetadataQuery in iCloud mode, 5 s timer as safety net.
Arrival: file moved to the day folder (coordinated move, first free name); receipt written; meta removed; the inbox file is gone at once; notification banner (Show in Finder action); quiet sound ("Tink" at 35% volume, setting "Quiet sound when something arrives", on); never opened automatically.
Mac to iPhone: drop on the menu bar icon (`DropView` over the status button), "Send to iPhone...", or open a file with the app (`application(_:open:)`; AMS Quick Mark uses this). Files are copied (retry 3 times) into `Outbox/` in the iCloud container; folders are refused with a plain message. Sandbox-safe: only user-chosen or dropped files are read.
Destination default `~/Downloads/Hand Over/`, changeable (bookmark). Open at login (SMAppService). Settings: General (folder, login, sound; Cancel/Save, Escape = Cancel), How it works, What's new.
Launch arguments for demos: `-handoverLocalRoot`, `-handoverDestination`.

## Docs inside the apps
Both apps: How it works (parts with three one-sentence lines and a picture placeholder), Signs in this app, What's new (0.2, then 0.1), version "Version 0.2 (2)".

## Configurations and signing
- `Release`: entitlements with iCloud container `iCloud.com.schabbauer.AMSHandOver` (unchanged). `Local`/`Debug`: empty entitlements, local-folder transport.

## Icon
`Tools/make-icon.py`: flat deep-green, white hand-drawn arrow into a tray, 1024 RGB opaque. Writes both asset catalogs.

## Not in 0.2 / known limits
Real pictures in How it works (placeholders), background sending, widgets, Control Centre, Action Button, several Macs or iPhones, sending folders from the Mac. If a text/link's meta has not synced when the Mac sees the file, it is saved as a file instead of going to the clipboard.
