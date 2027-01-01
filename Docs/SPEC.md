# AMS Hand Over - Specification (Mac 0.58.3, build 80, 1 January 2027; iPhone/iPad 0.58.2, build 79, 1 January 2027)

**0.58.2 (79), iPhone/iPad:** the two Quick send fields in Settings > Marking (`settings.qs.name`, `settings.qs.address`) use the seen box, named Name and Send to (`.textFieldStyle(.seen)`, `iOS/Sources/SeenBox.swift`, also in the Share extension).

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
Text sizes (0.37): saved number to factor of picture width: 0 S 0.034, 1 M 0.048, 2 L 0.065, 3 XS 0.025, 4 XXS 0.018 (new ones added at the end so saved marks, styles and `mark.textSize` keep meaning). Picker shows them smallest first, XXS XS S M L (`MarkPalette.textOrder`), 210 pt wide; an unknown number draws as M (`textFactor`). Dragging the size handle chooses among all five.
Custom SwiftUI `Canvas`, no PencilKit. Header: Cancel, Undo (button, shake, Command-Z), Send to Mac (full colour). Tools: Arrow, Box (rounded rectangle), Line, Pen (3-pass smoothing, drawn through midpoints), Text (coloured box, bold, tap then type), Number (1, 2, 3 by order; "Start at" 1-20; Letters A B C), Crop (drag a rectangle; Reset crop; the outside is dimmed). Each tool has its own colour to begin with (arrow red, box orange, line blue, pen purple, text black, number green) from 7 colours (red, orange, yellow, green, blue, purple, black; no teal), remembered per tool; 3 thicknesses; a one-line hint under the picture says what the tool does. Positions are fractions of the picture, so the marks render the same at full size. Done renders with `ImageRenderer` at the picture's pixel size, crops, writes PNG "<name> marked.png" and sends it in one go; with no marks the original file is sent untouched.

## Share extension
**Since 0.37:** 1 to 10 pictures (and nothing else) skip the offer screen and open the Mark screen at once (`MarkSequence`, after the sheet has a window, up to 2 s). The Mark header shows, instead of the Send button, one icon-only button per place from `ShareRule.sendTargets(device:)` = [other device, "Mac"] (iPhone: iPad, Mac; iPad: iPhone, Mac), SF Symbols `ShareRule.symbol` (`ipad`, `iphone`, `desktopcomputer`), 22 pt semibold, full green `Palette.send`, ids `mark.send.<place>`, VoiceOver "Send to <place>". A tap stores the place (`handover.target`) and finishes the picture (unmarked = original file). Each picture carries its own place into `deliver(_:to:)`, so several pictures may go to different places; the done note joins the places used ("Handed over to iPad and Mac"). Cancel with nothing sent closes the sheet (no offer screen to return to). Non-picture shares unchanged: at once, to the last place. Safety: place buttons switch off after the first tap (`sentOnce`), and `markDone` ignores a result whose picture URL is not the one on screen; if the sheet has no window after 5 s, the old offer screen shows instead. `UploadNote.line` handles "iPad and Mac" ("the iPad and the Mac take it").

Since 0.21 the offer screen (one or 2 to 10 pictures) has the "To" switch and the Share sheet no longer always sends to the Mac (see Release 0.21). Other shares send at once, no Send/Cancel screen, to the last chosen target (default Mac): a small centred note (reading, sending with progress, "Handed over"). Web link becomes `.webloc` (kind link), text becomes `.txt` (kind text), files and pictures are copied (screenshot-sized PNG flagged). Over 100 MB: Send/Cancel alert. On an error the note shows the message and a Close button.

## Mac app
Menu bar item (since 0.11 the whole sign is drawn in system green from an arrival until the menu is opened — before, a 7 pt green dot at the top right; drawn template image `TrayPen` (pen in a tray, made by `Tools/make-icon.py`; since 0.21.2 thinner line 1.8 units and a pen at 0.8 size); files dropped on it go to the iPhone): Last received (5; files reveal in Finder, texts copy again), Send to iPhone... (file chooser), Open folder, Settings..., Quit AMS Hand Over (last). Watching: NSFilePresenter on the inbox, NSMetadataQuery in iCloud mode, 5 s timer as safety net.
Arrival: file moved to the day folder (coordinated move, first free name); receipt written; meta removed; the inbox file is gone at once; notification banner (Show in Finder action); clear sound (one of four at full volume, or a spoken text since 0.57, once or twice; setting "Sound when something arrives", on); never opened automatically.
Mac to iPhone: drop on the menu bar icon (`DropView` over the status button), "Send to iPhone...", or open a file with the app (`application(_:open:)`; AMS Quick Mark uses this). Files are copied (retry 3 times) into `Outbox/` in the iCloud container; folders are refused with a plain message. Sandbox-safe: only user-chosen or dropped files are read.
Destination default `~/Downloads/Hand Over/`, changeable (bookmark). Open at login (SMAppService). Settings: General (folder, login, sound; Cancel/Save, Escape = Cancel), How it works, What's new.
Launch arguments for demos: `-handoverLocalRoot`, `-handoverDestination`.

## Docs inside the apps
Both apps: How it works (parts with three one-sentence lines and a picture placeholder), Signs in this app, What's new (0.2, then 0.1), version "Version 0.2 (2)".

## Configurations and signing
- `Release`: entitlements with iCloud container `iCloud.com.schabbauer.AMSHandOver` (unchanged). `Local`/`Debug`: empty entitlements, local-folder transport.

## Icon
`Tools/make-icon.py`: flat deep-green, white hand-drawn pen into a tray, 1024 RGB opaque. Writes both asset catalogs.

## Not in 0.2 / known limits
Real pictures in How it works (placeholders), background sending, widgets, Control Centre, Action Button, several Macs or iPhones, sending folders from the Mac. If a text/link's meta has not synced when the Mac sees the file, it is saved as a file instead of going to the clipboard.

## Quick Mark inside Hand Over Mac (0.4)

The former separate Mac app AMS Quick Mark (spec: `/Users/martinschabbauer/Developer/AMS-Quick-Mark/Docs/SPEC.md`, versions 0.1 to 0.3) is merged into AMS Hand Over Mac. One app, one menu bar icon (the tray symbol). Quick Mark's capture, mark tools, hotkeys and text capture live in the same menu and the same Settings window (new pages "Quick Mark" and "Keys"). There is no second app and no second bundle.

- "Send to iPhone" in the editor hands the picture straight to the iPhone send path of Hand Over (Outbox in the iCloud container). It no longer opens another app, so the former "AMS Hand Over is not on this Mac" window is gone. The pill says "Sent to iPhone" or "Could not send".
- Needs the Mac's Screen Recording permission (`CGPreflightScreenCaptureAccess`); the app asks once and shows a plain window with "Open System Settings" and "Cancel".
- Entitlement added: `com.apple.security.files.user-selected.read-only` stays for Open picture; `com.apple.security.assets.pictures.read-write` (pictures read-write) is new, for saving in Pictures, Quick Mark.
- The Quick Mark version history 0.1 to 0.3 moved into What's new as "Quick Mark 0.x".
- The Quick Mark hotkeys are Carbon hot keys (signature "AMSQ"), kept as they were. Menu entries Quick Mark adds to the Hand Over menu: the five actions, Open picture..., Recent pictures.

### QM 1. Purpose

Mark a part of the screen (or a picture you have) with a few clean tools, and have the picture on the clipboard at once: key, drag, mark, Return. PNG only.

### QM 2. Capture

Five actions, each with a key that works in every app (Carbon hot keys, ids 1 to 5 in the order of `CaptureAction.allCases`). All five can be changed in Settings > Keys (QM 7).

| Action | Default key | What it does |
|---|---|---|
| Capture area | ⌃ ⌥ Q | dimmed screen, drag a rectangle |
| Capture window | ⌃ ⌥ W | dimmed screen, click a window: it is taken whole |
| Capture full screen | ⌃ ⌥ F | the screen the pointer is on, at once |
| Text capture | ⌃ ⌥ Ö | drag an area; the words in it are read (QM 6) |
| Repeat last area | ⌃ ⌥ R | the last area or window frame again, at once |

- Menu bar menu (Hand Over's tray icon): the Quick Mark actions (with their keys shown), Open picture..., Recent pictures, then Hand Over's own entries, Settings..., Quit. The actions start 0.25 s after the click so the menu is not in the picture. The menu is built again every time it opens (so changed keys show).
- Permission: Screen Recording. If missing, the app asks the Mac once and shows a plain window ("Quick Mark cannot see the screen yet", buttons "Open System Settings" and "Cancel"). The same message shows if a picture cannot be taken.
- Overlay: one borderless window per screen at the screen-saver level, black at 35 %. Esc cancels. A hint stands in the middle ("Drag over the area to mark." / "Click a window to take it whole." / "Drag over the text to read." plus "Esc cancels.").
- Area: crosshair cursor; the chosen area is clear, edged in white. A drag under 5 x 5 points cancels. The drag stays on the screen where it started.
- Window: pointer cursor; the window under the pointer is clear and edged in light green (3 points). The list comes from `CGWindowListCopyWindowInfo` (on screen, layer 0, at least 40 x 30 points, front to back, this app's own windows left out). A click takes it with `SCContentFilter(desktopIndependentWindow:)`, size = frame x the screen's scale, no cursor, no shadow. A click on no window cancels. Click-through rule: the overlay sets `ignoresMouseEvents = false` and the window hole is filled with white at alpha 0.02, because macOS lets clicks pass through fully transparent pixels.
- Full screen / area picture: ScreenCaptureKit display filter, `sourceRect` = the area, size = area x scale, no cursor. Retina gives 2 pixels per point; the picture is never scaled afterwards. The dimming leaves the screen 0.15 s before an area is taken.
- Aids while dragging (Settings > Quick Mark, each a switch): size in pixels (on from the start; pixels = points x scale), crosshair lines (off), magnifier (off; a round loupe 96 points wide next to the pointer showing 24 x 24 points four times bigger with a small cross; needs a still picture of each screen, taken just before the overlay shows).
- The last area (area, window or full screen, not text) is stored (`lastArea`) for Repeat last area. With nothing stored it beeps.
- Open picture...: an open panel (images only) or a picture dropped on the menu bar icon. Hand Over's own drop on the icon is for sending files; a dropped picture goes to the Quick Mark editor only through Open picture... (menu). The picture opens centred on the main screen at pixels / scale points (Retina pictures at half the pixels), reduced to at most 90 % x 80 % of the visible screen; the file is never changed.
- A new capture while an editor is open: if that editor is finished (copied) or has no marks it closes and the new capture starts; otherwise the editor comes to the front.

### QM 3. Editor

- A borderless window exactly over the picture (same place, same size in points; may cover the menu bar for a full screen). Thin blue edge (not part of the picture). Level "floating".
- Toolbar: a separate rounded panel (892 points wide with the grey keys, 793 without since 0.21 — computed by `BarWidth` in QMCore from what is switched on; 800 and 710 in 0.20, 1050 before; not able to take the keys, so the editor keeps them), centred below the picture, above it when there is no room, inside it when there is no room either way. Two rows since 0.20 (three before; see Release 0.20):
  0. At the left end: a dotted handle that moves the bar (since 0.20).
  1. Top row: the ten tools as symbols only with the key letter in small grey beside each (V Select, H Pan, Z Zoom, A Arrow, R Rectangle, L Line, P Pen, T Text, N Counter, C Crop); the name of the chosen tool in its colour; the colour dot menu and the thickness menu (only for tools that have them); the options of the shown tool and its one-line hint (below). Since 0.27.1 the tool name, colour, thickness and options sit together in one rounded frame (8 pt corners) tinted in the chosen tool's colour (fill 4 %, edge 22 % since 0.27.3), always as wide as the rest of the top row, contents aligned right, id `tool-settings`; it replaces the grey divider. While a mark is selected, a capsule "Selected" (white on the tool colour, id `tool-selected`) follows the tool name: the settings change that mark.
  2. Bottom row, symbols only, each with its small grey key (`keyHint`): Send to iPhone ⌘I, To iPhone Photos ⇧⌘I, Send to <name> ⇧⌘M, Save ⌘S, Drag picture (picture under a hand; a drag source), Beautify ⌘B (switch: tinted and framed green while on), Style (palette, opens its list), Settings (gear; each of these can be switched off in Settings); then the zoom slider with percent, Undo ⌘Z and Redo ⇧⌘Z (purple; grey when there is nothing to step to); at the right end Copy (green, two sheets, ⌘C, Return; a tick after copying) and Close (cross, ⌘W, Esc).
  Resting the pointer on any symbol shows, after 1/3 second, a label under the bar: name in bold, key in grey, one plain line (see Release 0.20).
- The tool icons carry the tool's own colour (Arrow red, Rectangle orange, Line black, Pen green, Text blue, Counter pink, Crop indigo); the chosen tool has a tinted plate and an edge in its colour.
- After one mark the tool STAYS. Esc: drops a text being typed; else if Copy was pressed, closes; else leaves the tool (back to Select); else lets go of the selected mark; else closes the window.
- Colours: six (red, orange, yellow, green, blue, black). Each tool remembers its own colour (stored in the preferences, `colour.<tool>`): defaults Arrow red, Rectangle orange, Text blue, Line black, Pen green, Counter red. Since 0.20 the bar shows one dot in the current colour; pressing it drops a list of the six names with a tick on the chosen one (before: six dots in a row, the chosen one with a ring). With a mark selected the dot shows and changes THAT mark's colour.
- Thickness: three choices, Thin 2 / Medium 4 / Thick 7 points; since 0.20 one line symbol in the bar shows the current one, and pressing it lists the three, each drawn as a line of that thickness, a tick on the chosen one (before: a three-part switch with the words) (`Thickness`). Used by Arrow, Rectangle (outline), Line, Pen; for the Counter it sets the circle size (radius 10 / 13 / 18). With a mark selected it changes that mark.
- Options per tool (with a mark selected they change that mark; otherwise the next one):
  - Rectangle: See-through fill (the colour at 25 %), Rounded corners; since 0.26 a Corner slider (2–80 pt, shown only while Rounded is on, value in pt beside it) — radius = min(chosen, half the short side). Stored per mark (`Mark.corner`, `marks.json` field `corner`; old marks without it open with 12). Default for new boxes in UserDefaults `rectCorner` (12). One slider drag on a selected box = one undo step (edits within 0.8 s join the last step via `touchWithoutUndo`, which still counts as a change). Before 0.26: radius = a quarter of the short side + 6, at most 18.
  - Line: Dashed (2.2 x / 1.8 x the width), end caps Plain / Dot / Bar (`Geometry.capShape`: dot radius 1.5 x width; bar 4 x width long, square to the line; on both ends).
  - Text: Background box (box in the colour, writing black on light colours and white on dark ones), Bold (on), Size follows picture (off), size XXS / XS / S / M / L (8 / 11 / 14 / 18 / 28 points; XXS and XS since 0.37; with "follows picture" x the picture width / 800, between 0.75 and 2.5; `TextSizing`).
  - Counter: style 1 2 3 / A B C, and a stepper "Next: n" (changes what the next circle carries, 1 to 999).
  - Crop: hint text and "Reset crop" when a crop exists.
- Arrow: drag tail to tip; shorter than 4 points in both directions draws nothing. Filled triangular head (`Geometry.arrowHead`); the shaft stops at the middle of the head.
- Rectangle: drag between two corners, any direction (`Geometry.box`).
- Line: straight, drag between the ends.
- Pen: freehand; points closer than 1.5 points are skipped; drawn as smoothed curves through the middle of each pair of points, round ends. Fewer than 2 points draws nothing.
- Text: a click starts a text box at that point, in the chosen colour, size and bold/box options; it runs to the right edge. Enter = new line. ⌘Return, a click outside, a switch of tool or Copy finishes it. Esc drops it. Empty text is dropped. While typing ⌘Z undoes the typing.
- Counter: a click puts a filled circle with its number or letter (white or black writing for contrast). Numbers go on 1, 2, 3 ...; letters A ... Z, AA ... (`CounterSequence`). ⌘Z takes the circle away and gives the number back (the sequence is part of every undo step).
- Crop: with the Crop tool, drag a frame (at least 16 x 16 points, kept inside the picture); then its eight handles or edges can be dragged (`CropRule`). In Select, the picture's own edges (and the crop frame's) can be dragged inward without choosing Crop (a 5 point zone, when no mark is under the pointer). The crop is not destructive: the part outside the frame is shown darker (55 %) and cut away only in the finished picture. "Reset crop" and ⌘Z bring it back.
- Select (Esc or V): click a mark to select it (the topmost mark under the click: lines and outlines by their stroke +/- 5 points, filled shapes, text and counters by area). A dashed blue frame shows it. Drag moves it. Handles: Arrow and Line, a round handle on each end; Rectangle, eight square handles to resize and a green round handle above it to turn it (snaps to straight within 4 degrees); Text, a green handle above to turn and a round handle at the bottom right that scales the font; Counter, a round handle at the right that scales the circle; Pen, move only. Delete or Backspace removes the selected mark; the arrow keys nudge it 1 point (⇧ 10). Moving, resizing, turning, recolouring and deleting are each one undo step.
- Undo ⌘Z / Redo ⇧⌘Z (Edit menu keys, also the toolbar buttons): every change (add, move, resize, turn, delete, recolour, option change, crop, counter number) is one step, up to 200.
- Keys with no modifier: A R L P T N C V pick the tool (also when the focus is not in a text).

### QM 4. After the marks: Copy, Send, Save, Drag, Recent

- Copy (green two-sheets symbol at the right end of the bottom row, left of Close, since 0.20; Return or ⌘C; turns to a tick after copying): flattens (QM 5), puts the PNG on the clipboard (the old clipboard is replaced), shows a green pill "Copied" with a tick for 1.4 s and plays the soft sound "Tink" (Settings switch, on). The window STAYS OPEN until Esc. The symbol then shows a tick. Pressing Copy again copies again. If the setting "Also save a PNG in the Save folder" is on, Copy also saves.
- Send to iPhone: writes the PNG to a temporary file and hands it straight to Hand Over's iPhone send path (copy into the iCloud Outbox, same retry and rules as any file sent from the Mac). No second app is opened. A pill says "Sent to iPhone" or "Could not send".
- Save (⌘S; since 0.29 at the right end of the bottom row, left of Copy, always shown, no Settings switch): writes a PNG into the Save folder — default `~/Downloads/Quick Mark/` since 0.29 (was `~/Pictures/Quick Mark/`; made when needed; real home folder, not the sandbox container; downloads read-write entitlement), or the folder chosen in Settings — and shows "Saved in Downloads, Quick Mark" (or the chosen folder's name). Rule + test: `SaveRules` (QMCore), `testSaveGoesToDownloadsBesideCopyAndClose`. File name `Quick Mark yyyy-MM-dd at HH.mm.ss.png` (local time).
- Drag picture: the picture-under-a-hand symbol in the toolbar (since 0.20; the drawing hand is the Pan tool's) is a drag source (`NSDraggingSource`, copy). It carries one pasteboard item with the PNG data and a file URL to a PNG in the temporary folder, so Mail, Notes, Slack and Finder all accept it. The drag image is a thumbnail of at most 160 points.
- Recent pictures: every Copy stores the finished PNG in the app's Application Support > Recent folder, one file per editing session (copying again replaces it); only the newest five stay. The menu bar menu lists them (date and a small thumbnail); a click opens the picture again as a new picture to mark (marks already baked in).
- Setting "Thin edge and soft shadow round the finished picture" (off from the start): the PNG gets a see-through margin of 18 points, a 0.5 point edge in black at 25 % and a soft shadow.

### QM 5. Flattening

- `MarkDrawing.flatten`: a bitmap of the crop's pixel size (the whole picture without a crop) in the picture's colour space (sRGB if that fails); the captured picture is drawn 1:1, then the marks in points with a scale of pixels per point. The crop in pixels is `CropRule.pixelRect` (points x pixel/point, rounded, kept inside).
- Rules in the Core package: `Flatten.pixelSize` (points x scale rounded, at least 1), `Flatten.fileName`, `Thickness`, `TextSizing`, `CounterSequence`, `CropRule`, `Geometry`.
- The picture's pixel size is never changed; a picture opened from a file keeps all its pixels even when it is shown smaller.

### QM 6. Text capture

- Key ⌃ ⌥ Ö or "Text capture" in the menu: the area overlay (hint "Drag over the text to read. Space moves the frame. Esc cancels." since 0.21). The area is taken like any area (not stored as the last area).
- Since 0.21 the same pass also reads QR codes (see Release 0.21: block "QR code", Open link, Copy). Before, only words.
- The words are read on this Mac with Apple's Vision (`VNRecognizeTextRequest`, accurate, language correction on). Language (Settings > Quick Mark > Text capture): Automatic, English, Swedish, German. `TextCaptureRule.recognitionLanguages` gives the list: Automatic, or a language this Mac's reader does not list, gives an empty list and `automaticallyDetectsLanguage` is used; otherwise the code (en-US, sv-SE, de-DE).
- The text goes on the clipboard at once (soft sound if on) and shows in a small panel below the area: a green tick line "Copied to the clipboard", the words (selectable), buttons Copy (full colour), Translate to English / Swedish, Close (Esc). Nothing found: an orange "No words found in that area", nothing copied.
- Translate uses Apple's Translation framework (`translationTask`, macOS 15): the language is worked out with `NLLanguageRecognizer`; the target is English, or Swedish when the text already is English (`TextCaptureRule.translationTarget`). The translation replaces the shown words and goes on the clipboard; the line says "Translated to English/Swedish". If the Mac cannot translate (language not downloaded and no download wanted), an orange note says where to look.

### QM 7. Settings (pages Quick Mark and Keys)

Hand Over's Settings window gets two pages next to General, How it works and What's new. Changes take effect at once.

- **Quick Mark:** When you copy: soft sound and tick (on), also save a PNG in Pictures, Quick Mark (off), thin edge and soft shadow (off). While you drag an area: size in pixels (on), crosshair lines (off), magnifier (off). Text capture: language picker. Screen Recording status (green tick or orange triangle with a button "Open System Settings").
- **Keys:** the five actions, each with a record-a-key box (click it, press the new keys; Esc leaves it as it was). A combination without ⌃, ⌥ or ⌘ is refused ("Use ⌃, ⌥ or ⌘ together with the key."); a combination another action already uses is refused ("... already starts ..."; `KeyRule.conflict`). "Back to the standard keys". Changes are registered at once (`.keysChanged`) and the menu shows them.
- **How it works:** gets Quick Mark's seven parts (Capture an area, Window or whole screen, Mark it, Select move crop, Read text, Copy send drag out, Keys), each a title, one picture (day and night; click for a bigger one) and exactly three one-sentence lines numbered like the numbered circles on the picture; "Signs in this app" gets Quick Mark's signs (QM 8).
- **What's new:** Quick Mark's versions 0.1 to 0.3 are listed as "Quick Mark 0.x", below the Hand Over versions.

### QM 8. Signs added to "Signs in this app"

A tool's colour (and the colour its marks start in); ring round a colour; dashed blue frame with handles (selected mark); square handle (resize) and round handle (end point / size); green round handle (turn); white frame with darker picture outside (crop); numbered circle (Counter); Copy button green with a tick for 2 s after copying, and "Copied" pill; purple Undo/Redo; light-green "Drag picture" box; thin blue edge round the picture; light-green frame while choosing a window; white crosshair lines and loupe; green tick (allowed / text copied); orange triangle or note (not allowed yet / to fix). The numbered circles in the guide are dark green (`Palette.badge`) and mean "line n".

### QM 9. Look

Quick Mark's windows (overlay edges, window pick frame, Copy button, "Drag picture" box) keep their light green; Hand Over's own screens keep Hand Over's deep green. SF Symbols only inside the app; the app icon is Hand Over's (white pen in a tray on flat deep green).

### QM 10. Tests and checks

- Core package tests move with the code: one test per rule (arrow-head geometry, pixel size and file name, counter numbering and undo, line cap geometry, crop rectangle, text-capture language choice and translation target, key conflict, text size). Seconds; GitHub runs them on every push.
- Demo hooks (the app is sandboxed, so the folder must be one the app may write, for example under `~/Pictures`): `--demo <folder>` (real capture, editor over a made-up picture, every kind of mark, Copy in code, writes `demo.log` and pictures) and `--guide <folder>` (the seven "How it works" pictures, day and night, from made-up content).
- Not pressed by hand in the build check: the global keys, the window-pick click, a real drag with the loupe, dragging the picture into Mail/Slack, Send to iPhone (it would really send), and Translate (needs downloaded languages).

### QM 11. Not in 0.4

Double-click to edit a text again; turning a pen stroke or a counter; a Windows or iPhone version; GIF or video; uploading. The separate AMS Quick Mark app is retired.

### QM 12. Curved arrow, Pan and Zoom (0.4)
- **Arrow** is always a curve: a quadratic curve from tail to tip, `bend` = how far the middle is pushed sideways in chord lengths (new arrows start at 0.3; 0 is straight). The head follows the end of the curve. Selected: blue end handles, an **orange round handle** in the middle of the curve; dragging it sets the bend (it keeps its shape when an end moves). Clicking an arrow hits the curve, not the chord.
- **Pan (H)** and **Zoom (Z)** are tools next to Select. Zoom: click = in x2, Option-click = out, drag a frame = zoom to it. Range 1x to 16x; the picture always fills the window. Pinch, two-finger scroll (pans when zoomed in), Option/Command + wheel (zoom), Command + and Command - and +/- keys zoom in every tool; Command 0 or 0 shows all. Space + drag pans with any tool. Handles and click tolerances keep their size on screen. A grey badge bottom left shows the zoom. The Text tool first returns to the whole picture. Copy, Save and Send always use the whole marked picture, never the zoomed view.
- Select still selects, moves (drag or arrow keys), resizes and turns marks.

### QM 13. Release 0.5 additions (Mac)
- **Straight help:** Shift while drawing an arrow/line, or dragging one of its ends, snaps the direction to 5° steps (0.23; was 45°; length kept); the arrow is made straight (bend 0), when drawn and when an end is dragged.
- **Straighten** button in the options row while an arrow is selected (bend 0).
- **Copies:** Option-drag on a mark in Select moves a new copy (new id, one undo step); ⌘D duplicates the selected mark 12 pt down-right and selects it. ⌘C stays "Copy picture".
- **Zoom slider** in the tool row: 1x–8x (the canvas itself allows 16x by pinch/keys), percentage shown, "Fit" when zoomed.
- **Style sets** (`StyleSet`, UserDefaults key `styleSets`, JSON): name, colours per tool, thickness, rectangle fill/rounded, line dashed/caps, text box/bold/size. Style menu: apply, Save current style as… (alert with name), Remove ▸ name. The bar shows the name last applied.
- **Beautify** (bar tick, remembered in `beautify`): the flattened picture is put on a background (Settings › Quick Mark › Beautify: grey, white, blue, violet, sand), padding 6% of the longer side (40–160 px), corner radius 2% of the shorter side (min 8 px), soft shadow. When on, the thin-edge setting is ignored.
- **History** (`Application Support/AMS Hand Over/History/<session>/`: base.png, marks.json, finished.png): written on Copy, Save, Send, To iPhone Photos, Send to Anna, and on Close when there are marks; newest 20 kept. Menu "Recent pictures" lists them with a thumbnail; choosing one reopens the editor at the stored point size with marks and crop, tool Select.
- **To iPhone Photos:** the PNG is sent with the file-name prefix `ToPhotos-`; the iPhone saves such files into Photos and strips the prefix.
- **Send to Anna (Quick send):** Settings › Quick Mark › Quick send: name (default Anna) and phone/email. The button opens Messages (NSSharingService composeMessage) with the picture and that recipient; nothing is sent until he presses Send in Messages. Without an address an alert says where to set it.
- **Timer capture** (menu ▸ Timer capture): area in 1/3/5 s (drag first, then countdown), full screen in 1/3/5 s (1 s added in 0.36).
- **Scrolling capture** (menu): drag an area, frames every 0.15 s while he scrolls down himself, stitched by row overlap (max 20000 px), Done delivers one tall picture to the editor.
- **Record an area** (menu): ScreenCaptureKit recording to `~/Movies/Hand Over/Recording yyyy-MM-dd HH.mm.ss.mp4` (h264, 30 fps), floating panel with red dot, time and Stop; the menu item turns into "Stop recording". Entitlement movies read-write. Before 0.21 Finder opened by itself when the recording ended; since 0.21 it does not: the panel "Recording saved" appears instead (see Release 0.21).

## iPhone 0.6 — marking parity with the Mac
- **Select** tool (first): tap hits any mark (finger tolerance ~22 pt); drag moves; handles: box 4 corners, line/arrow ends (+ arrow orange bend handle), text/number one size handle; dashed blue frame. Tap empty space deselects.
- While selected: colour dots and thicknesses change the mark (one undo step each); buttons Duplicate (offset copy, new id, selected), Delete (red), Straighten (arrows).
- Options (new marks and the selected one): Box Fill/Rounded; Line Dashed + ends Plain/Dot/Bar; Text Box/Bold/size S M L. `MarkItem` fields filled, rounded, dashed, cap (0/1/2), box, bold, textSize (0/1/2). Drawn as on the Mac.
- Undo and **Redo** stacks (a new change clears Redo).
- **More** menu (top bar, word "More"): Style ▸ saved sets (UserDefaults `markStyleSets`: colours per tool, thickness, options), Save current style… (name alert), Remove ▸; Beautify toggle (`beautify`); Send to Anna (MFMessageComposeViewController with the recipient from Settings › Marking; disabled text when Messages can't send; nothing goes until he presses Send).
- **Beautify**: same sizes as the Mac (padding 6% of the longer side, 40–160 px; radius 2% of the shorter side, min 8 px; soft shadow; background from Settings › Marking: grey, white, blue, violet, sand).
- **Recent marks**: `Application Support/Mark History/<session>/` original, marks.json, thumb.jpg; written when a marked picture is sent to the Mac or to Anna (main app only, not the Share sheet); newest 20. "Recent marks, still editable" under Last screenshots opens a grid; a tap copies the original to a temporary folder and opens the Mark screen with the marks (same session id, so sending again replaces the entry).
- **Settings › Marking** page with Cancel and Save.

### Release 0.7 (7 Dec 2026): names
Mac app display name and product name: "AMS Hand Over Mac" (bundle id unchanged, so the Mac's Screen Recording permission and all data carry over). iPhone app display name: "Hand Over iPhone"; TestFlight/App Store Connect names: "AMS Hand Over Mac" and "AMS Hand Over iPhone". The Share extension keeps "Hand Over". The "cannot see the screen" box names AMS Hand Over Mac and asks for one quit and reopen after the switch is turned on.

### Release 0.8 (7 Dec 2026)
Mac marking bar, bottom row: ⌘C Copy, ⌘I Send to iPhone, ⇧⌘I To iPhone Photos, ⇧⌘M Send to Anna, ⌘S Save, ⌘B Beautify toggle, ⌘W Close (SwiftUI keyboardShortcut on the buttons; the key shows in each hint). Return and Esc keep working. While a text mark is being typed the text field takes ⌘C first.
iPhone, "From your Mac" list: each row starts with a 44 × 44 pt thumbnail from QLThumbnailGenerator (any file type Quick Look knows); symbol (doc / photo.badge.checkmark) until it arrives or when there is none. Thumbnails are made on screen, not stored.

### Release 0.11 (7 Dec 2026), iPhone build 13: green New marks in "From your Mac"
- Rule (Core `NewFromMac.unseen(current:seen:)`, one test): an item is new when its name is listed now and not in the seen set. The item id is its file name (names are unique, see NameClash).
- Storage: UserDefaults key `handover.seenFromMac`, a string array of file names. The very first time (key absent) everything already listed is stored as seen, so an update does not turn old items green. Names no longer listed drop out of the stored set at the next mark.
- When seen: the model's `markAllSeen()` runs when scenePhase leaves `.active` (inactive or background): it stores every name currently listed and clears the new set. So an item that arrives while the app is open stays new until the person leaves the app. Computed on every `loadFromMac()` (open, pull, every 20 s).
- Look: while at least one item is new the section heading "From your Mac" uses `Palette.delivered` (green) instead of `Palette.folder` (purple). Each new row shows a 6 pt green dot with the word "New" (caption, semibold, `Palette.delivered`) beside the file name. Identifiers: `frommac.header`, `frommac.new`.
- Guide: new sign "New" (green); From your Mac lines updated. Version 0.11 (13); the Mac 0.11 (12) is unchanged.

### Release 0.12 (7 Dec 2026), build 14: iPad
- Targets: `TARGETED_DEVICE_FAMILY` "1,2" (iPhone and iPad) for the app and for the Share extension. Before: iPhone only (an iPad ran it as a small iPhone window). Mac app unchanged (0.11, build 12).
- Orientations: all four on iPad (portrait, upside down, landscape left and right); also usable side by side and in Split View.
- Name: `CFBundleDisplayName~ipad` = "Hand Over iPad"; the iPhone name stays "Hand Over iPhone".
- Main screen layout: two columns when the width is at least 700 points (left: Send button, "Mac last seen" line, Last screenshots, Sent; right: From your Mac); below 700 points (iPad mini upright, side by side) one list, as on the iPhone.
- Screenshot thumbnails keep their own aspect ratio at a height of 96 pt (iPad screenshots are wider than iPhone ones).
- Share sheet works on iPad. The Mark screen works on iPad with a bigger picture; Apple Pencil draws like a finger.
- Multi-device outbox (files from the Mac): each device has an id, a UUID kept in UserDefaults key `handover.deviceID`. At every refresh it registers itself in iCloud as `Devices/<id>.json` (fields lastSeen, kind iPhone or iPad).
- After copying an outbox file the device writes `Outbox/<name>.taken-<id>` (JSON with the file size). A device skips files that already carry its own taken-mark whose size matches.
- Removal: the outbox file and all its taken-marks are removed when every device seen in the last 30 days has a matching mark (rule `OutboxShare.canRemove` in Core, one data test), or when the file is older than 30 days. Before: the first device to take a file cleared it.
- Taken-marks are ignored by the inbox rules (`InboxRules.readiness`).
- Remove (swipe left) on a device removes the file on that device only.
- Known limits: a device that was never opened before a file was taken by all the others does not get that file; a device not opened for 30 days no longer holds files back.
- Guide: new part "iPad"; From your Mac gets the line about both devices and "remove it from this iPhone or iPad only"; What's new 0.12. No new signs.

## 0.13 (15), 7 Dec 2026: Share sheet offer screen
Shown only for exactly one picture (other shares still send at once). Top: SF Symbol `photo`, 110 pt (before 34 pt), `Palette.mark` (new colour, blue: day 0.00/0.42/0.90, night 0.35/0.62/1.00; before `Palette.news` pink, which read as a warning). Title "Send this picture to your Mac". Buttons stacked vertically, max width 320, spacing 10, both `.borderedProminent`, `.large`, title3 semibold, symbol image scale large: 1) "Mark" (`pencil.tip.crop.circle`, blue, id `share.mark`), 2) "Send" (`paperplane.fill`, deep green `Palette.send`, id `share.send`). Before: side by side, Mark left as a pale bordered button, Send right. Cancel (plain, secondary) below. Signs in this app: blue Mark = mark before sending.

### Release 0.14 (7 Dec 2026), build 16: Sent list shows the sending device; green tray
- iPhone and iPad, Sent list: every item has a line "From [symbol] iPhone  To [symbol] Mac". The Sent list is shared by iPhone and iPad through iCloud (always was), so each item now says which device sent it. Before: no way to tell.
- Data: `SentRecord.from` ("iPhone" or "iPad"), set from `DeviceKind.current` at app start and at Share extension start. Records written before 0.14 have no value and default to "iPhone" (the iPad did not exist in the app then); the displayed value is `fromShown`.
- View: `SmallIconLabel` (small SF Symbol plus word): device symbol (iphone or ipad) for From, Mac symbol for To; symbols and words grey (`.secondary`).
- Guide (iOS): Sent list gets the line "Each item says From iPhone or iPad, To Mac, with small symbols."; new sign: small grey iPhone/iPad symbol = the device that sent it, small Mac symbol = where it went; What's new 0.14 entry.
- Mac menu bar sign (pen in a tray): when something arrives only the tray turns green; the pen keeps its normal colour. Before (0.11): the whole sign turned green. Back to normal when the menu opens.
- Code: a tray-only image "Tray" (asset `Tray.imageset`, drawn by `Tools/make-icon.py` with `only='tray'`) painted `systemGreen` over the normal `TrayPen` image.
- Guide (Mac): the green-sign entry now says only the tray turns green and the pen keeps its colour until the menu opens.
- Version: Mac jumps from 0.11 to 0.14 (0.12 and 0.13 were iPhone/iPad only); Mac What's new 0.14 also notes that 0.12 brought an iPad app and files sent from the Mac now reach both iPhone and iPad.

### Release 0.15 (7 Dec 2026), build 17: iPhone <-> iPad
- iPhone and iPad app only. The Mac app is unchanged (stays 0.14). Before: everything went to the Mac only.
- Target choice "To" above the Send button, two parts with small symbol plus word: on the iPhone "Mac" and "iPad", on the iPad "Mac" and "iPhone". Kept in UserDefaults key `handover.target` ("Mac", "iPad" or "iPhone").
- Send button title follows the target: "Send to Mac", "Send to iPad", "Send to iPhone". The line under it: "iPad last seen 2 h ago · files wait in iCloud"; the Mac line works as before.
- Device "last seen": read from `Devices/<id>.json` (kind + lastSeen) via `FolderTransport.lastSeen(kind:)`. A device counts as seen while Hand Over is open on it. `Heartbeat.text(name:)` and `isFresh` are reused (fresh = within 150 s).
- Everything follows the target: Photos and Videos, Files, the Last screenshots strip (tap to mark, hold to send as it is), Recent marks, and the Mark screen button ("Send to iPad" / "Send to iPhone" when chosen). The Share sheet extension was unchanged in 0.15 and always sent to the Mac; since 0.21 it has its own "To" switch (see Release 0.21).
- Channels: folders in the iCloud container root `To iPad/` and `To iPhone/`. Each is a `FolderTransport` with its own `Inbox/`, meta and receipt files, same rules as the Mac inbox. `DeviceKind.other(of:)` gives the other device; `DeviceChannel.folderName(for:)` gives the channel folder name.
- Receiving: the device copies the file, checks the copy, writes a `Receipt`, then removes the inbox file and its meta. Files are taken when Hand Over opens and every 20 seconds while it is open; until then they wait in iCloud. Kept 30 days.
- Receiving device list: local folders "From iPhone" (on the iPad) and "From iPad" (on the iPhone) in the app's Documents. List "From your iPhone" / "From your iPad" appears only when something has arrived. Same as From your Mac: small picture, green New until you leave the app, tap to open, share button, swipe left to Remove (this device only).
- Text and web links sent to an iPhone or iPad arrive as a small file in that list; on the Mac they still go to the clipboard. Names are kept; a name clash gets " 2", " 3".
- Sent list: `SentRecord.to` (nil = Mac) and `toShown`; line "From iPhone To iPad" (or the other way) with small symbols (`SmallIconLabel`). `SentStore.channels` reads the receipts of device sends: green tick = the other device has taken it, orange clock = still waiting.
- Guide (iOS): new part "iPhone and iPad" (after "iPad"); Send, Mark, Share sheet, Mac reachable? and Sent list lines updated; new sign "To  Mac | iPad"; What's new 0.15.
- Test: `testDeviceChannel` (data test).

### Release 0.16 (7 Dec 2026), build 18: window capture no longer locks
- Mac only; iPhone and iPad stay 0.15 (17). The Mac jumps from 0.14 to 0.16 (0.15 was iPhone/iPad only).
- Before: "Capture window" (⌃ ⌥ W or the menu line) dimmed the screen and framed the window under the pointer in green, but a click on it did nothing for the app: the click went to the app underneath, the screen stayed dimmed, Esc no longer worked, and the only way out was to quit the app.
- Cause: the hovered window was drawn as a fully transparent hole in a non-opaque borderless overlay window. macOS passes mouse clicks through fully transparent pixels to the window below, which also takes key focus from the overlay, so its Esc keyDown never arrived.
- Fix 1 (`CaptureController.makeOverlayWindow`, Mac/Sources/QuickMark/Capture.swift): sets `ignoresMouseEvents = false` explicitly, which switches off the transparent-pixel click-through; in window mode the hole is filled with white at alpha 0.02 (invisible, but it keeps the click). A click on the framed window now takes it whole.
- Fix 2 (`EscapeHotKey`, Mac/Sources/QuickMark/HotKey.swift): registers Esc as a system-wide key with no modifiers, only while the dimmed screen is up; unregistered in `CaptureController.end()`. Esc now always cancels (area, window, text capture), also when another app has the keyboard. The overlay's own keyDown Esc stays as a fallback.
- Debug only: launch argument `-qmHitCheck` checks that a click in the hole reaches the overlay; it prints the result and exits.
- Guide (Mac): "Window or whole screen" gets the line "Esc cancels, also when another app has the keyboard."; What's new 0.16.

### Release 0.17 (7 Dec 2026), build 19: Start page device symbols, keys on the bottom row
- Mac only; iPhone and iPad stay 0.15 (17).
- Before (Start page, Settings): the three steps had numbered blue circles 1, 2, 3, which read like one process in order, although they are three separate things. Now: each step starts with a symbol for the device where you do it. Step "On the iPhone or iPad, share ..." (before: "On the iPhone, share ...") gets `ipad.and.iphone`; the two Mac steps (press ⌃⌥Q to take a screenshot; press Copy or Send to iPhone) get `desktopcomputer` (the Mac symbol the Sent list on the iPhone uses). Code: `startStep(symbol:_:)` in Mac/Sources/SettingsView.swift.
- Before (marking window, bottom row): the keys worked (since 0.8) but showed only as a hover hint. Now: each button shows its key in small grey letters after its name, as the top row does: Copy ⌘C, Send to iPhone ⌘I, To iPhone Photos ⇧⌘I, Send to Anna ⇧⌘M, Save ⌘S, Beautify ⌘B, Close ⌘W. On the green Copy button the key is white, slightly see-through. Drag picture and Style have no key. Code: `keyHint(_:onColour:)` in Mac/Sources/QuickMark/EditorToolbar.swift.
- Guide (Mac): Hand Over signs get "iPhone and iPad symbol" and "Mac symbol" (Start page); Quick Mark part "Copy, send, drag out" gets a fourth line listing the keys (no matching circle on its picture); Quick Mark signs get "Small grey letters after a button: its key"; What's new 0.17.
- Bar width 1010 → 1050 points so "To iPhone Photos" is not cut short by its key.
- Guide picture `guide-after` (day + night) replaced: the real 0.17 marking window with an invented sample page; circles 1 Copy, 2 Send to iPhone, 3 Close with its grey key. Guide part "Copy, send, drag out" stays at three lines (line 3: grey letters = keys; Esc closes).
- Debug only: launch arguments `-qmOpenPicture <path>` (opens a picture in the marking window) and `-qmDark` (night look) for guide pictures.

### Release 0.18 (7 Dec 2026), build 20: keys on Undo and Redo
- Mac only; iPhone and iPad stay 0.15 (17).
- Before (0.17, marking window, top row): only the tools and the bottom row showed their keys; Undo and Redo showed theirs only as a hover hint. Now: Undo and Redo show their keys in small grey letters after their names, like every other button: Undo ⌘Z, Redo ⇧⌘Z. Code: `keyHint(_:onColour:)` reused in Mac/Sources/QuickMark/EditorToolbar.swift.
- Guide (Mac): What's new 0.18.
- Guide picture `guide-after` (day + night) taken again so it shows the new keys.
- Zoom slider 80 → 56 points so "Redo ⇧⌘Z" stays on one line in the 1050-point bar.

### Release 0.19 (7 Dec 2026), build 21: Text capture moves to ⌃ ⌥ Ö, Swedish key names
- Mac only; iPhone and iPad stay 0.15 (17).
- Before: Text capture ran on ⌃ ⌥ T, which was also the key of AMS Text Mate (it cannot change its key); whichever app started second got nothing when the key was pressed. Now: Text capture runs on ⌃ ⌥ Ö (key code 41, the Ö key on the Swedish keyboard, right of L; before key code 17). Owner's pick. Code: `KeyRule.defaults[.text]` in QMCore/Sources/QuickMarkCore/Capture.swift.
- Other keys unchanged: Capture area ⌃ ⌥ Q, Capture window ⌃ ⌥ W, Capture full screen ⌃ ⌥ F, Repeat last area ⌃ ⌥ R. A key recorded by the owner in Settings, Keys is still kept; none is saved, so the new default applies straight after the update.
- Before: key names in Settings showed US signs (Ö showed as ";"). Now: for the keys that differ, the names follow the Swedish keyboard: Ö, Ä, Å, ´, +, ¨, -, ', <, §. Code: `KeyWords.keyName` in Mac/Sources/QuickMark/AppSettings.swift.
- For the record: earlier on 7 Dec ⌃ ⌥ F clashed with AMS Dictation Companion's "Fix a word"; Dictation Companion moved to ⌃ ⌥ Ä, Hand Over keeps ⌃ ⌥ F. AMS Code Check now warns every week when two of the owner's apps take the same key.
- Guide (Mac): Quick Mark parts "Read text" and "Keys" name ⌃ ⌥ Ö; What's new 0.19.

### Release 0.20 (8 Dec 2026), build 22: slimmer marking bar, ⌘, opens Settings, hover labels, Launch Mate link
- Mac only; iPhone and iPad stay 0.15 (17). Capture and the keys ⌃⌥Q/W/F/Ö/R unchanged.
- Before: ⌘, did nothing while the marking window was open. Now: ⌘, opens Settings on the page "Quick Mark", in front of the picture; closing it returns to the picture with the marks untouched.
- Before: bar 1050 points wide, 3 rows (tools; options; buttons), about 96 points high. Now: 800 points with the grey keys, 710 without (`ToolbarView.barWidth`; the extra 10 is the handle), 2 rows, about 65 points: a quarter narrower, a third lower. The middle row is gone.
- Top row now holds only: the ten tools as symbols with grey keys (before: symbol, word, letter), the chosen tool's name in its colour, the colour dot (a menu of Red, Orange, Yellow, Green, Blue, Black, tick on the chosen; before: six dots in a row), the thickness symbol (a menu of Thin, Medium, Thick drawn as lines, tick on the chosen; before: a three-part switch with words), and the tool's choices and hint. Colour and thickness show only for tools that have them and change a selected mark, as before. Hints shortened: Select "Click a mark; drag moves it, Delete removes it."; Zoom "Click zooms in, Option-click zooms out; drag a frame to zoom to it."
- Bottom row, symbols with grey keys, no words (before: every one had its word). Left to right: Send to iPhone ⌘I, To iPhone Photos ⇧⌘I, Send to <name> ⇧⌘M, Save ⌘S, Drag picture, Beautify ⌘B, Style; zoom slider + percent, Undo ⌘Z, Redo ⇧⌘Z (before: right of the top row, with words); at the right end Copy and Close ⌘W.
- Copy: before, a large light-green button at the far left reading "Copy"/"Copied". Now a green two-sheets symbol, ⌘C, next to Close; a tick after copying, no words. Return and ⌘C still copy.
- Beautify: before, a tick box with the word. Now a sparkles switch, tinted and framed green while on.
- Drag picture: before, the drawing hand in a green box. Now a small picture under a hand, no green frame (the drawing hand is the Pan tool's symbol: one symbol, one meaning). Green frame now means only "chosen / switched on".
- Hover labels: before, the Mac's own yellow tip after about 1.5 s, name only. Now, resting on any symbol of the bar (tools, colour dot, thickness, bottom row, zoom) shows after 1/3 s a small label under the bar: name bold, key grey, one plain line (e.g. "Send to iPhone  ⌘I — Into the Hand Over list on the iPhone."). Moving along the bar the next one shows at once; a click or key press hides it. Code: Mac/Sources/QuickMark/HoverTip.swift (`TipCenter`, `HoverCatcher`, `.hoverTip`).
- Link for other apps: `amshandover://capture/area` starts an area capture like ⌃⌥Q (also /window, /full, /text, /repeat); `amshandover://open` shows the app's window. Before: only the keys or the menu bar sign. Scheme registered in project.yml (CFBundleURLTypes); parsed by `HandOverLink.parse` in QMCore/Sources/QuickMarkCore/Capture.swift; handled in AppDelegate `application(_:open:)` (files still go to the iPhone; a link waits 0.35 s, then runs). Test: `RulesTests.testHandOverLinks`. Made for AMS Launch Mate 0.18 ("Capture area", "Open AMS Hand Over Mac"; type capture, screenshot, shot, mark, hand over ...).
- Number keys: before, colour and thickness only by the lists. Now 1 to 6 pick the colour (red, orange, yellow, green, blue, black) and 7 8 9 thin, medium, thick, for the tool in use or the selected mark; a tool without colour or thickness beeps. The lists show each choice's number and their labels say so. Code: `EditorCanvas.keyDown`.
- Move the bar: before, always under the picture. Now a dotted handle at the bar's left end (`GripView` in EditorToolbar.swift); dragging moves the bar and the place is kept for every next picture if it is still on a screen (`AppSettings.barPlace`, key "barPlace"; applied in `EditorController.placeToolbar`). Double-click on the handle, or Settings > Quick Mark > "Put it back under the picture", clears it.
- Grey keys switch: Settings > Quick Mark > "The marking bar" > "Show the grey keys beside the symbols" (on; `AppSettings.barKeysKey`, "barShowKeys"). Off: the bar is 710 points wide instead of 800; the hover label still shows each key; the bar resizes at once while open.
- Choose the buttons: one switch per bottom-row button (`enum BarButton`, keys "barButton.<name>"): Send to iPhone, To iPhone Photos, Send to <name>, Save, Drag picture, Beautify, Style, Settings. A switched-off button's key still works; Copy and Close always show. All bottom-row keys (⌘I, ⇧⌘I, ⇧⌘M, ⌘S, ⌘B, ⌘W) are handled in `EditorCanvas.performKeyEquivalent`, so they work when the button is hidden.
- Gear symbol in the bottom row after the palette: Settings on the Quick Mark page, same as ⌘,.
- Settings page Quick Mark (QMSettingsPages.swift): new section "The marking bar" (heading in Arrow red) above Beautify; the Beautify caption says "the sparkles in the marking bar" (before: a tick).
- Launch Mate 0.18 lines: Capture area, Capture window, Capture full screen, Text capture, Repeat last area, Open AMS Hand Over Mac (type capture, screenshot, hand over, handover, quick mark); links amshandover://capture/area, /window, /full, /text, /repeat and amshandover://open.
- Debug-only picture arguments: -qmTool:<name>, -qmLight, -qmDark, -qmQuiet, -qmTip:<id>, -qmBeautifyOn.
- Guide (Mac): Quick Mark parts "Capture an area" (Launch Mate), "Mark it", "Beautify, history, sending", "Copy, send, drag out" (one line each) and "Keys"; signs: sparkles, frame round a symbol = chosen / on, two-sheets Copy, picture under a hand, the label under the bar, grey letters beside a symbol, new colour-dot and thickness signs; What's new 0.20. Guide pictures still show the 0.19 bar until taken again.

### Release 0.21 (8 Dec 2026), build 23: Hide, Pin, QR codes, taken keys, Share sheet "To", Sent pictures, notices
- Mac AND iPhone/iPad are 0.21 (23) (before: Mac 0.20 (22), iPhone/iPad 0.15 (17); 0.16 to 0.20 were Mac only). `project.yml`: MARKETING_VERSION "0.21", CURRENT_PROJECT_VERSION "23". iPhone also: `UIBackgroundModes` fetch and `BGTaskSchedulerPermittedIdentifiers` com.schabbauer.AMSHandOver.refresh.
- Nothing in this release was tried by hand; builds green, tests as listed below. To check by hand: paste an arrived picture into Notes/Finder; Send clipboard with text, picture and file; the menu lines; the notice buttons; a 2000-01-01 folder going to the Bin under the sandbox; the notices on a real iPhone (background refresh cannot be tried elsewhere); the bar widths (check the Select hint is not cut off; 892/793 are estimates from `BarWidth`).

#### Mac: marking window
- Hide tool (H3): name "Hide", symbol `eye.slash`, key B, colour brown (`QMPalette.hide`, day 0.55/0.36/0.16, night 0.82/0.62/0.40), hint and hover "Drag over what should not be readable." No colour and no thickness (the number keys beep). Mosaic: block = max(10, shorter side / 60) rounded down, grid from the top-left, average colour per block, opaque; the same rule as on the iPhone. Select: move, 8 handles, Delete, duplicate; undo. It is part of flattening (Beautify, Copy, Save, Send, Drag) and History stores kind "hide".
- Change a text (H6): double-click a text (with Select or Text) opens the same box with the old words; ⌘Return or a click outside finishes, Esc leaves it as it was, an emptied text is removed, one undo takes the change back. Select hint now "Click a mark; drag moves it, Delete removes it, double-click a text to change it." (0.20: "Click a mark; drag moves it, Delete removes it.")
- Tools in the top row (H7): Settings > Quick Mark > "The marking bar" > sub-heading "Tools in the top row": Pan, Zoom, Arrow, Rectangle, Line, Pen, Text, Counter, Crop, Hide (keys "barTool.<name>", all on). Caption: "A button or tool you switch off still works with its key. Select, Copy and Close always show." plus the rest of the caption in the code.
- Pin (H10): bottom-row button "Pin" (symbol `pin`, ⌘P), before Settings; hover "Pin ⌘P — Keeps the finished picture floating above all windows."; switch "barButton.pin" (on). The pin is a borderless window above all windows on every desktop, at most 40 % of the screen, bottom-right, each new pin offset from the last; drag moves it; the lower-right corner resizes and keeps the shape; hovering shows "Close" (cross and word); right-click: Copy, Close, Close all pins. The marking window stays and shows the pill "Pinned". Pin also stores the picture in History.
- Bar width (computed, `BarWidth` in QMCore): everything on with keys 892 points (before 800), no keys 793 (before 710). Estimates.
- Tests: `EditorLaneRulesTests.testHideBlockSize`, `testTextEditPinAndBarWidth` (QMCore, 11 tests, not run by hand).

#### Mac: capture
- Taken key (H4): Settings > Keys shows under a key another app already uses an amber triangle and "Another app uses ⌃ ⌥ F already. This key does nothing until you change it here or in the other app." The menu gets, at the top of the Quick Mark items and only while a key is taken, an amber-triangle line "A capture key is taken by another app — open Keys…" that opens the Keys page. Checked at start, after a key is changed and after "Back to the standard keys". Rule in `CaptureRules021` (QMCore).
- Space moves the frame (H8): while dragging an area or a text capture, holding Space moves the frame. Hints: "Drag over the area to mark. Space moves the frame. Esc cancels." and "Drag over the text to read. Space moves the frame. Esc cancels."
- QR codes in Text capture (H11): block "QR code" with the full content (selectable), a full-colour "Open link" only when the content is an http or https address with a host, and "Copy". Words and QR code: both shown, words first, the clipboard holds the words. Only a QR code: its content goes on the clipboard, the tick line says "QR code copied to the clipboard", and only a Close button shows.
- Recording saved (H20): after Stop recording a floating panel "Recording saved" shows the file name in grey and the buttons "Show in Finder" (full colour), "Send to iPhone", "Copy" and "Close" (Esc); then the line "Sent to iPhone" (green) or "Could not send" (red). Finder no longer opens by itself after a recording (before 0.21 it did).
- Test: `CaptureRules021Tests.testLinkFrameAndTakenKey`.

#### Mac: the app
- Arriving picture on the clipboard (H1): Settings > General switch "Put an arriving picture on the clipboard" (key `pictureToClipboard`, default on), below the arrival sound. The clipboard item holds png, tiff and a file URL; the newest by creation date wins; a picture lands after text from the same scan.
- Day folders to the Bin (H15): Settings > General switch "Move day folders older than 30 days to the Bin" (key `binOldFolders`, default off), grey line "Only folders named like 2026-12-05 inside your Hand Over folder; they go to the Bin, nothing is deleted for good." Runs at start, every 24 hours, and once right after Save when switched on. Exactly 30 days old stays; 31 is moved. If `trashItem` fails the folder is left alone.
- Send clipboard to iPhone (H12): menu line "Send clipboard to iPhone" (symbol `arrow.up.doc.on.clipboard`) under "Send to iPhone…"; with nothing on the clipboard it is grey: "Send clipboard to iPhone (clipboard is empty)". Order: files first, else a picture named "Screenshot yyyy-MM-dd HH.mm.ss.png", else text named "Text yyyy-MM-dd HH.mm.ss.txt".
- Last seen in the menu (H13): grey lines "iPhone last seen 2 min ago" and "iPad last seen just now" above "Send to iPhone…"; a green tick circle when seen within 150 seconds, else a clock in the normal colour; no line for a device never seen.
- Arrival notification (H14): with a small picture; buttons for pictures Mark, Copy, Show in Finder; other files Copy and Show in Finder; text none. Mark calls `quickMark.openPicture`.
- Tests: `Release021Tests.testPictureAndClipboardNames`, `testDayFolderCleanup` (Core, 17 tests).

#### iPhone and iPad
- Hide (H3): tool "Hide", `eye.slash`, `Palette.brown` (day 0.59/0.39/0.24, night 0.78/0.59/0.41), last in the row; hint "Drag over what should not be readable." No colour dots, no thickness. Select: move, 4 corners, Duplicate, Delete, undo/redo. Opaque blocks of the average colour; block = max(10, shorter side / 60) rounded down, grid from the top-left; the same in the preview and in the sent PNG (Beautify and crop included). Stored as tool "hide" in `marks.json`; old marks open. The Share sheet preview is downscaled, so blocks may look a different size there. Rule `HideBlocks.blockSize` (Core). Test `HideBlocksTests.testBlockSize` (300x400 gives 10, 1170x2532 gives 19, 4032x3024 gives 50).
- Keyboard (H19): V A R L P T N C B pick tools; ⌘Z, ⇧⌘Z, ⌘Return sends; Esc lets go of the selected mark or returns to Select; Delete removes it. Off while a text or style alert or the Messages sheet is open. A small grey letter at the top right of each tool button while a hardware keyboard is connected.
- Tool row: 9 tools, no sideways scroll; spacing 2, symbol 18 pt, titles shrink to 70 % — tight on a small iPhone.
- Sent rows (H18): each row starts with a 44x44 picture (the kept copy, Quick Look on tap) or a symbol (photo, text.alignleft, link, doc); the tick or clock is in the status line. "Send again" (`arrow.clockwise`) only when a copy exists and this device sent it; it resends to where it first went. Copies live in Caches/"Sent copies", at most 100 MB, cleared after 7 days. Problems box: "<name>: <reason>" with "Try again" beside each; the file is kept until sent or "Dismiss". Test `testSentCopies`.
- Notices (H9): Settings sheet, first section, switch "Tell me when something arrives" (`bell.badge`, key `handover.notify`, default on); grey line "The iPhone decides when it looks — often within the hour, sometimes later. Open Hand Over to get things at once."; when denied, an amber "Notifications are off for Hand Over in the iPhone's Settings" and "Open the iPhone's Settings". Background refresh at least 15 minutes apart; one notice: "From your Mac: Report.pdf", "From your Mac: 2 new things" or "From your Mac and iPad: 3 new things", body "Open Hand Over to get it."; no repeats. Permission is asked at the first open after the update. Only checkable on a real iPhone. Test `testArrivalNotice`.
- Share sheet "To" (H16): the offer screen has a two-part switch "To" (Mac / iPad on the iPhone; Mac / iPhone on the iPad), id `share.target`, above the buttons. Send reads "Send to Mac", "Send to iPad" or "Send to iPhone"; so does Send on the Mark screen ("Send to <target>"). Notes "Sending to iPad…" then "Handed over to iPad", with the line "It shows as Waiting in the app until the iPad has it." Shares with no screen use the last choice (the extension's own `handover.target`, default Mac). The Sent record carries `to`, shown "To iPad".
- Several pictures (H17): 2 to 10 pictures: title "Send these 3 pictures", buttons "Mark each one" (blue) and "Send all" (green). One picture: "Send this picture" (no longer "to your Mac") with Mark and "Send to <target>". Marking round: a thin bar above the Mark header with "Picture 1 of 3" (blue, left) and "Skip" (right, id `share.skip`). Send sends that one in the background and opens the next; Skip leaves it unsent; Cancel stops (nothing sent yet: back to the offer screen). Final note "Handed over 2 of 3 to Mac" or "Handed over to Mac"; all skipped: the sheet closes. One picture is loaded at a time. Test `testShareRule` (`ShareRule` in Rules.swift; Core, 16 tests).
- Not run on a device: everything above in this part.

#### Guides and signs (0.21)
- Mac Hand Over parts: Receiving, Day folders, Text and links, Send to iPhone and The menu got one line each. Quick Mark parts: Capture an area, Mark it, Select/move/crop, Record, Read text, Copy/send/drag out and Keys got one line each; new parts "Hide what is private" (picture `guide-hide`) and, in the same release, Pin is described in "Copy, send, drag out" (no own part).
- iOS parts: Send, iPhone and iPad, Mark, Share sheet and Sent list updated; new parts "Hide what is private" and "Tell me when something arrives".
- New signs: brown Hide (`eye.slash`); Pin; amber triangle "key taken by another app" (Mac) and amber triangle for notifications off (iPhone); QR code block; Send again / Try again (`arrow.clockwise`, green); the Share sheet "To" switch (blue); small grey letters on tool buttons with a keyboard; menu clock for "last seen"; Send clipboard symbol. Rule kept: green tick = fine or done, amber = needs your attention, red = went wrong.

#### 0.21 review fixes (second reviewer, 12 points)
- Share sheet: the item is staged (written to a local copy first) before sending; the URL is written back after staging.
- History / Recent marks store the base picture with Hide areas already mosaicked, never the clear original.
- Recording panel: "Sending to iPhone…" until the transfer ends, then "Sent to iPhone" (green) or "Could not send" (red).
- Send clipboard: the menu line checks only the pasteboard types (no reading); a Finder file that cannot be read gives a message.
- Select hint: "Click a mark; drag moves it; double-click a text to change it."
- Text capture: words and QR codes are two separate Vision performs.
- `DayFolderCleanup.mayRun(inFolderNamed:)` is true only for a folder named "Hand Over" (test testDayFolderCleanupOnlyInHandOverFolder).
- ArrivalNotifier: honours task cancellation; marks items announced only after the notice was posted.
- Problem list: Try again keyed by a UUID per problem, not by file name.
- `SentCopies.keep` sets the copy's dates to now, so the 7 days count from the copy (test testSentCopyGetsNewDate).
- Temporary notification picture files are cleaned up.

### Release 0.22.1 (8 Dec 2026), build 27, Mac only: marking bar stays on top
- His report: the bar vanished while marking a tall area (Dive Log window, nearly full screen height).
- Cause: no room below or above the area, so `placeToolbar` put the bar inside the area; the picture window and the bar were both at level `.floating`, and a click on the picture (key window) ordered it over the bar.
- Fix: `EditorController` sets the bar at level floating + 1 (Settings opened from the bar is also floating + 1 and comes to the front when opened; hover labels stay at floating + 2).
- Also carries the 0.22 Core change (coordinated writes into iCloud) to the Mac.
- iPhone/iPad not uploaded.

### Release 0.21.2 (8 Dec 2026), build 25, Mac only: thinner menu bar sign, smaller pen
- His ask: thinner lines in the menu bar sign, and a smaller pen so it does not stick out so much.
- `Tools/make-icon.py`: menu bar images (`TrayPen`, `Tray`) drawn with `BAR_STROKE` 1.8 grid units (before 2.6; 18-pt image = 0.75 pt per unit, so about 1.35 pt instead of 1.95) and `BAR_PEN` 0.8 (pen 20 % shorter and slimmer, nib stays in the tray at 9, 16.5). The crop window moves down 44 px of 880 (1.2 units), so the sign is centred. App icons unchanged (same script, pen size 1, stroke 1.9 / 2.9).
- iPhone/iPad not uploaded.

### Release 0.21.1 (8 Dec 2026), build 24, Mac only: pop-ups stay in the picture
- His report: pressing a capture key made the open pop-up menu or list of the app in front disappear; ⌘⇧4 keeps it.
- Cause: `CaptureController.begin` called `NSApp.activate(ignoringOtherApps:)` and made the dimming window key, so the front app lost focus and closed its menus.
- Fix: `begin` no longer activates the app. It first grabs a still picture of every screen (`grab(screen.frame)`, all screens, always — before only with the magnifier), then shows the dimming. `OverlayView` draws the still under the dimming; a dragged area (area and text mode) is cut from that still with `CaptureRules.pixelRect(of:inScreen:imageWidth:imageHeight:)` (test `testCutFromFrozenScreen`). If no still exists, the old fresh capture runs. The window list for window mode is read before the stills. Window mode still takes the clicked window fresh with ScreenCaptureKit (window alone).
- `OverlayWindow` is an `NSPanel` with `.nonactivatingPanel`, `hidesOnDeactivate = false`, `canJoinAllSpaces` + `fullScreenAuxiliary`. Esc via the global `EscapeHotKey` as before. Space is also read with `CGEventSource.keyState(.combinedSessionState, key: 49)`, since key events may stay with the front app.
- `pickHandler` captures (timer, scrolling, recording) and full screen / repeat area are unchanged (fresh pictures).
- iPhone/iPad not uploaded; their code is unchanged (they show 0.21.1 only from the shared version number at their next upload).
- Reviewer points fixed: the cursor is set by hand in mouseMoved/mouseDown (cursor rects work only for the active app); the still is drawn only in the dirty rect from a cached NSImage.
- QMCore tests 13 (before 12).

### Release 0.22 (8 Dec 2026), iPhone/iPad build 26: files reach iCloud at once, "Putting it into iCloud..."
- iPhone and iPad only; the Mac app is unchanged (it gets the shared Core fix at its next release).
- Fixed: a picture shared to the Mac could wait 30 minutes or more on the iPhone (seen 8 Dec: two screenshots landed 28 and 39 minutes late). Cause: the iPhone wrote files into the iCloud folder with plain file calls, so iCloud noticed them only on its next look round. Now every write, move and removal in the iCloud folder is coordinated, which tells iCloud at once.
- New Core file `CoordinatedFiles.swift` (uses NSFileCoordinator): `write` (coordinated write of data/file into the iCloud folder), `move` (coordinated move into place), `remove` (coordinated removal), `isUploaded` (true when the file's iCloud upload has finished; used to wait).
- The copy is made and checked (size, readable) outside the iCloud folder first, in a temp folder; then moved into the iCloud folder in one coordinated step. iCloud never sees a half-written file. Before: the file was written straight into the iCloud folder.
- The same code serves the main app's Send button, iPhone to iPad sends, receipts and the Sent list, so all of them gain the fix.
- Share sheet: after Send the screen shows "Putting it into iCloud..." and waits until `isUploaded` is true, at most `UploadNote.maxWait` = 20 seconds. `UploadNote.line` gives the text: uploaded in time: "It is in iCloud now; the Mac takes it within seconds when it is awake." (under the green tick "Handed over to Mac"); not in time: "iCloud is slow just now. It is safe on this iPhone and goes on its own; it shows as Waiting in the app until the Mac has it." Rule `ShareRule.uploadingNote` decides which note shows while waiting and after.
- The green tick screen stays 2 seconds (before 0.9).
- Known: the Share sheet itself can take a few seconds to open after tapping Hand Over (iOS starting the extension); not changed.
- Guide: How it works part "Share sheet" has four new lines (waiting step, the two tick lines, slow opening); Signs in this app: the green tick also means "in iCloud / handed over" in the Share sheet; What's new 0.22 (New, Changed, Fixed, Not tried yet).
- Not tried on a real iPhone: the waiting step, both tick lines, and the speed to the Mac.

### Release 0.23 (8 Dec 2026), Mac build 28: 5° Shift steps, quiet Copy button, Space + drag moves the window
- Mac only; iPhone/iPad stay 0.22 (26).
- Shift straight help: `Geometry.snapped(from:to:stepDegrees:)` in QMCore (default 5°; before 45° via `Snap.to45`). `Snap.toStep` in Extras.swift calls it. Used while drawing an arrow/line and while dragging an arrow/line end. With Shift, an arrow gets bend 0 both when drawn and when an end is dragged (before only when drawn). Bar hints read "Shift: 5° steps". Test `testShiftSnapsToFiveDegrees`.
- Copy button: `EditorState.justCopied` is true for 2 s after Copy (`copiedRound` guards older timers). Then the button is green (`QMPalette.done`) with a white tick and white key; otherwise it looks like the other bottom-row buttons (primary colour on a light grey fill, two-sheets symbol). `finished` (used by Esc and the next capture) is unchanged. Before: always full green, tick from the first copy until the window closed. His ask, overruling the "main button always full colour" rule for this button.
- Space + drag / Pan tool at zoom 1: `EditorCanvas.mouseDown` calls `window.performDrag(with:)` (the borderless picture window moves). Space is read from `spaceDown` or `CGEventSource.keyState(.combinedSessionState, key: 49)`. After the move, `onWindowMoved` re-places the bar if `AppSettings.barPlace` is nil; `placeToolbar` now uses the window's current frame instead of the capture rect. Zoomed in: pans the view as before.

### Release 0.23.1 (8 Dec 2026), Mac build 29: colour and thickness lists show their rows
- His report (screenshots): the colour and thickness lists opened with blank rows. Cause: a SwiftUI `Menu` holding an inline `Picker` with `Label` image rows, inside the non-activating bar panel, drew empty rows.
- Fix: both are plain buttons (dot or line + small `chevron.down`) that pop up an AppKit `NSMenu` under the pointer (`BarMenu.pop` in EditorToolbar.swift): each row = picture (colour dot 14 pt / line image), name, its number key as the key equivalent (1–6, 7–9, no modifier), tick (`state = .on`) on the current one. Targets are kept alive via `representedObject`.
- Not seen on screen yet (the test copy could not be driven in the background).

### Release 0.24 (9 Dec 2026), Mac build 30: copied at once, every capture in Recent pictures, history folder
- Mac only; iPhone/iPad stay 0.22 (26).
- Setting "Copy each picture at once" (Settings, Quick Mark), key `copyAtOnce`, default true. With it on, the picture is put on the clipboard as a PNG the moment a capture shows in the marking window: area, window, full screen, repeat last area, timer and scrolling capture. A short "Copied" tick shows on the picture. Before 0.24 the clipboard got the picture only on Copy (or Return).
- Esc with `copyAtOnce` on: if the picture has marks or a crop, Esc flattens and copies the marked picture first, then closes. An untouched picture is already on the clipboard, so Esc only closes. With the switch off, Esc behaves as before (closes without copying). The Esc order of QM 4 is otherwise unchanged.
- Recent pictures: every capture is stored, marked or not; the newest 40 stay (before: the newest 20, marked pictures only). A click opens the picture with its marks still changeable.
- History folder: `~/Pictures/Hand Over history`, the newest 40 captures as ordinary PNG files named "Screenshot yyyy-MM-dd 'at' HH.mm.ss.png" (e.g. "Screenshot 2026-12-09 at 07.12.33.png"). Kept in step with Recent pictures: when a session leaves Recent pictures (older than the newest 40), its file is removed from the folder too. AMS Launch Mate lists this folder when "hist" is typed in its bar.
- Hidden index file `~/Pictures/Hand Over history/.sessions.json`: maps each file name to its editing session, so a file can be reopened with its marks. A file without an entry opens as a plain picture to mark.
- Link `amshandover://history/<file name>` (file name URL-encoded): opens that history picture in Hand Over with its marks still changeable. AMS Launch Mate sends it on Command-Return on a history line. An unknown file name does nothing and shows no picture.
- Not included: text capture and screen recordings do not go into Recent pictures or the history folder.
- Hide blocks stay baked into what is stored, as in 0.23.
- Guide: What's new 0.24; the Hand Over part "Day folders" has one line about the history folder; Signs in this app: "Copied" tick. The Quick Mark parts "Capture an area", "Mark it", "Beautify, history, sending" and the sign for Copy live in Mac/Sources/QuickMark/QMGuide.swift and still say Recent pictures keep 20 and Copy puts the picture on the clipboard.

### Release 0.25 (9 Dec 2026), Mac build 31: History window and its key
- Mac only; iPhone/iPad stay 0.22 (26). `project.yml` has one shared version: MARKETING_VERSION 0.25, CURRENT_PROJECT_VERSION 31 (as for 0.24).
- Key: `CaptureAction.history` (QMCore), "Open history", default Control-Option-H in `KeyRule.defaults` (key code 4, modifiers 3). It is the 6th key on Settings, Keys (before 5); it can be changed there like the others, and "Back to the standard keys" resets it. It works from any app, without AMS Launch Mate. The conflict check (amber triangle) covers it too. Pressing it while the window is open brings the window to the front.
- Menu: new line "Open history" with the same key shown.
- Window: `HistoryWindowController` / `HistoryView` / `HistoryModel` / `ShotTextStore` in `Mac/Sources/QuickMark/HistoryWindow.swift`. Title "History". Search field "Find by the text in the picture". Grid of small pictures, 4 in a row, newest first, up to 40 (the history folder `~/Pictures/Hand Over history`), each with its time ("Today 07:52", "Yesterday 16:40"). The chosen picture has a coloured outline. Key line at the bottom: "Return Copy the picture, Cmd-Return Change its marks, Space Look at it, arrows Move, Esc Close".
- Search: typing narrows the grid to pictures whose recognised text contains every typed word. Rule `HistoryRules.fits` (QMCore): capitals and accents ignored, a word may sit inside a longer word. `HistoryRules.excerpt` (QMCore) gives the shown text excerpt. Text is read with Apple's Vision text recognition on this Mac (English, Swedish, German); nothing leaves the Mac. Each picture is read once (the time was not measured) and stored in `shot-text.json` in Application Support, AMS Hand Over (`ShotTextStore`). While pictures are still being read and words are typed, the line "Reading the pictures... 12 of 40" shows (not with an empty search). A picture that cannot be opened counts as a picture without text and is read again when its file changes.
- Keys in the window: arrows move the choice; Return copies the picture to the clipboard and closes the window (paste with Cmd-V); Cmd-Return opens it in the marking editor with its marks still changeable (same as the link `amshandover://history/<file>`); Space, when the search field is empty, shows the chosen picture big inside the window, Space or Esc goes back; Esc closes the window, but the first Esc clears the search when it has words.
- Link: `amshandover://history` (no file name) opens the History window. Before 0.25 only `amshandover://history/<file name>` existed.
- Test: `testHistoryRules` (QMCore).
- Guide: What's new 0.25 (GuideData.swift); How it works, Quick Mark: new part "History" (no picture yet, `picture: ""` shows the placeholder) and the part "Keys" now says six keys and names Control-Option-H (QMGuide.swift). Signs in this app: unchanged.
- Not seen on screen and not tried by hand yet.

### Release 0.25.2 (9 Dec 2026), Mac build 33: clipboard follows every change
- Before: with copyAtOnce on, the picture was copied only when it opened (and on Esc if changed), so ⌘V right after drawing pasted the bare capture. Now: `EditorState.changeCount` didSet calls `onChanged` → `EditorController.scheduleRecopy()`: 0.35 s after the last change, unless the canvas is still dragging (`isBusy`), the flattened PNG goes on the clipboard again and into History; no tick. Covers add, move, crop, undo, redo. Not tried by hand.

### Release 0.25.1 (9 Dec 2026), Mac build 32: History window comes to the front
- Before: ⌃⌥H from another app could open the History window behind that app (the app has no Dock icon and is not the active app when the key is pressed). Now: the window level is floating and `bringToFront` calls activate, makeKeyAndOrderFront and orderFrontRegardless, both when it opens and when it is already open (a minimised window comes back). Not tried by hand.

### Release 0.26 (10 Dec 2026), Mac build 34: corner slider + clipboard catches up
- Corner slider for rounded rectangles (see Toolbar, Rectangle).
- Clipboard: `scheduleRecopy` waits 0.15 s (was 0.35) and calls `flushCopy(showTick: true)` (tick "Copied"). `flushCopy` also runs on `NSApplication.didResignActiveNotification` and the picture window's `didResignKey`, so leaving the picture always copies the latest state first. Clipboard item = PNG + TIFF (was PNG only).

### Release 0.27 (10 Dec 2026), Mac build 35: fill strength + rounded on by default
- Fill strength slider 0–100 % (shown while See-through fill is on, % beside it). Per mark `Mark.fill` 0…1 (json `fill`, old marks 0.25); default UserDefaults `rectFillPercent` (25). Slider drags join one undo step like Corner.
- `rectRounded` default true; `rectRounded`, `rectFilled`, `rectFillPercent` stored in UserDefaults and remembered between pictures.

- Settings window: the version line (e.g. "Version 0.27.2 (37)") sits at the bottom left under the page list (id `settings.version`), since 0.27.3.

- Save folder (0.27.4): Settings › Quick Mark › "Save (⌘S) puts pictures in" — path, Choose… (NSOpenPanel, security-scoped bookmark in UserDefaults `saveFolderBookmark`), Default (removes it → ~/Downloads/Quick Mark since 0.29; was ~/Pictures/Quick Mark). Used by ⌘S and by "Also save a PNG". The tick note says "Saved in <folder name>". Show in Finder (0.44.3, symbol folder, id `set-save-folder-show`): `AppSettings.showFolderInFinder()` makes the folder if missing, then opens it in the Finder (falls back to showing its parent).

## Drag out of Last received (0.28)
- Each received FILE in the menu is a custom row (`DragFileRow`, AppDelegate.swift): 20-pt picture (the file itself, else its Finder icon), name (truncated in the middle), "Copy" button at the right.
- Since 0.38 the picture in each row is 48 × 48 pt in a 54 pt row (`MenuThumb` in QMCore; 0.28 to 0.37: 20 pt in a 26 pt row), scaled to fit, files that are no picture show their Finder icon at that size. The row stretches to the menu's final width (autoresizing), so the name fills the middle and every Copy button sits 12 pt from the right edge (before, each row was built at the width the menu had so far, so the buttons stepped).
- Since 0.39 the size is a choice: Settings › General › "Pictures in the menu", segmented Small / Large (`MacSettings.largeMenuPictures`, default true, missing in old saved settings = true; saved with the page's Save). Large = 48 pt picture, 54 pt row; Small = 20 pt, 26 pt row (`MenuThumb.side(large:)`, `row(large:)`). The same choice sizes the pictures in the Recent pictures submenu: longest side 48 pt (Large) or 28 pt (Small, as before 0.39) (`MenuThumb.recentSide(large:)`).
- Press and move more than 3 pt = drag session with the file URL (operation Copy): drop into Finder, the desktop or any app that takes files. The menu closes when the drag ends.
- Click without moving = show in Finder (as before 0.28).
- Copy = the file URL on the clipboard (paste with ⌘V in Finder or an app); the button turns green "Copied", the menu closes after 0.6 s.
- Text items (copied text/links) stay plain rows: click copies again.

## iPhone/iPad: marking options remembered (0.28)
- Mark screen options are kept in UserDefaults (@AppStorage): mark.filled, mark.rounded, mark.dashed, mark.cap, mark.textBox, mark.bold, mark.textSize. Defaults as before (all off, Bold on, size M).
- The app and the Share sheet keep their own copy (no shared App Group).

## Clipboard guard (Mac 0.28.1)
- Cause found 10 Dec 2026: AMS Text Mate's MouseWatcher sees every drag (> 5 pt) and, 0.09 s after mouse-up, calls SelectionReader.readByCopy: snapshot clipboard → press ⌘C in the front app → restore snapshot. In the editor ⌘C = Copy (done()), so the marked picture was copied and set lastCopied, then Text Mate restored the bare picture; recopy/leave-flush saw nothing changed.
- Fix: Editor.toClipboard → guardClipboard: 0.5 s after each copy, if the editor is open, the pasteboard changeCount moved, its PNG differs from ours and it holds a picture (PNG or TIFF), ours is written back once (no further guard). Text on the clipboard is never replaced.
- Test (DEBUG): `-qmOpenPicture <png> -qmDragRect` draws a box with simulated mouse events, imitates Text Mate's copy-and-restore, and writes the clipboard to /tmp/qmtest-clip.png after 1.5 s.


## 0.30 (43) — Info box tool (11 Dec 2026)
- His sketch: a small semi-transparent box with words and a thin line pointing at something.
- Tool `Tool.info` "Info box", key I, SF Symbol `text.bubble`, tool colour `QMPalette.info` coral (day 0.93/0.40/0.33, night 1.0/0.58/0.50); marks start `MarkColour.orange`; Settings switch `barTool.info` (top row; key works when hidden).
- Mark: a `.text` kind with `box: true`, `bold: false`, plus `Mark.info = true` and `Mark.tip: CGPoint?` (nil = no line). Saved in `MarkRecord` as `info` + `tip` [x, y] (older files: absent = plain text).
- Making one: press at the thing, drag, let go where the box's top left should be → typing box opens there; drag shorter than `InfoBoxRule.minLine` (10 pt) = click → box at the click, no line. While dragging: dashed blue line preview. While typing: the box and line are drawn live by the canvas (text view has no background).
- Drawing (`MarkDrawing.drawInfoBox`): line from `InfoBoxRule.lineStart` (middle of the side facing the tip; nearest corner when diagonal) to the tip, width max(1.25, box height / 22), dot radius 2.2 × width at the tip; box rounded 5 pt: white at `InfoBoxRule.frost` 0.72, then the colour at `InfoBoxRule.tint` 0.16, edge in the colour. Words: the colour darkened 25 %, or near-black when the colour is light (yellow).
- Select: whole box + the line are clickable; handles = scale (corner, resizes words) and the tip dot (`HandleKind.end(1)`); no turn handle (`canRotate` false). Move/arrow keys/Option-drag move the tip too.
- Bar options for Info box: one hint line + size XXS/XS/S/M/L (shares Text's size and "follows picture").
- Rule + test: `InfoBoxRule` (QMCore), `testInfoBoxLineStart`. Guide part "Info box" (picture guide-info day/night), sign line, What's new 0.30.


## 0.31 (44) — app name tab on the marking bar (11 Dec 2026)
- His ask: he forgets that Quick Mark is part of AMS Hand Over → a small semi-transparent tab on the bar's top right edge.
- `ToolbarView.nameTab`: text `AppNameTab.text` "AMS Hand Over app + Quick Mark" (QMCore), caption semibold in `QMPalette.app` green; top corners rounded 6, ultra-thin material + green 10 % tint, 1 pt edge like the bar (primary 15 %), whole tab at `AppNameTab.opacity` 0.85; 14 pt in from the bar's right end; overlaps the bar's edge by 1 pt (VStack spacing −1). Hover tip explains it. Not clickable. Identifier `app-name-tab`.
- The bar panel's height follows fittingSize: 71 → 88 pt. Placement unchanged (bottom left kept for a moved bar).
- Test `testAppNameTab`. Guide: line in "Copy, send, drag out", sign line, What's new 0.31.

## 0.32 (45) — window pictures without white space below (11 Dec 2026)
- His report: a window capture with Beautify showed a large white area under the window (picture 1120 × 1400 px, window only ~720 px high; the rest see-through, painted white by Beautify's card).
- Fix (Capture.swift `captureWindow`): the size asked from ScreenCaptureKit is the SCWindow's own frame (was the CGWindowList rectangle); then `trimSeeThrough` cuts fully see-through rows/columns (alpha ≤ 8) off the edges and moves the screen rectangle to match (top edge kept). Rules in QMCore `WindowTrim` (contentBounds, trimmedRect), test `testWindowTrimCutsSeeThroughSpaceBelow`.

## 0.36 (49) — timer capture in 1 second (12 Dec 2026)
- His ask: take a screenshot with a timer of 1, 3 or 5 seconds.
- Menu ▸ Timer capture now lists Area in 1 / 3 / 5 seconds and Full screen in 1 / 3 / 5 seconds (before 3 and 5 only). Rows come from QMCore `TimerCapture` (seconds [1, 3, 5], title, tag 100+s area / 200+s full screen); countdown unchanged (`CaptureExtras.countdown`, shows "1", then takes the picture). Test `testTimerCaptureOffersOneThreeFiveSeconds`.

## 0.35 (48) — each tool remembers its size (11 Dec 2026)
- His ask: remember the last choice (he picked Small circles), for all tools.
- `EditorState.thickness` is now computed from `sizes: [Tool: Thickness]`, loaded at start and saved on every change via QMCore `ToolSize` (UserDefaults key `size.<tool rawValue>`, missing = Medium). Before: one `@Published thickness = .medium` shared by all tools, reset with every new editor. Changing the size of a selected mark (Select tool) does not change the remembered size. Style sets still set the size of the tool in use. Test `testEachToolRemembersItsSize`.

## 0.34 (47) — smaller numbered circles (11 Dec 2026)
- His ask: small, medium and large numbered circles all smaller.
- QMCore `CounterSize.radii` 10 / 13 / 18 → 7 / 9 / 12 picture points (about −30 %). Number font still `r × 1.15` (one character) / `r × 0.95` (two), so it shrinks with the circle. Bar sign diameters unchanged (7 / 10 / 13). Fallback radius for an old saved counter with no size: 13 → 9. Saved circles keep their own radius. Test `testCounterSizeCircleSign` updated.

## 0.33 (46) — Counter size shows as a circle (11 Dec 2026)
- His ask (screenshot of the bar with Counter chosen): the thickness sign should be a circle, not a line, when Number/Counter is used.
- `ToolbarView.thicknessMenu`: when `state.barTool == .counter` the button and its NSMenu rows use `circleImage(index)` — an outlined template circle (stroke 1.6) of diameter `CounterSize.signDiameters` 7 / 10 / 13 pt in a 20 × 15 tile — and the names `CounterSize.names` Small / Medium / Large. Hover tip "Circle size: …", accessibility label "Circle size" (identifier stays `thickness`). Every other tool keeps the line (Thin / Medium / Thick).
- QMCore `CounterSize`: radii 10 / 13 / 18 (new circles, same as before), `nearestIndex(radius:)`. A selected counter shows its nearest size; `setThickness` on a selected counter sets its radius (before it set the unused stroke width, so nothing changed).
- Guide: Counter line names the size circle; sign "empty circle = circle size" (sample `.ring`). Test `testCounterSizeCircleSign`.

## 0.40 (53) — How it works becomes a picture guide (15 Dec 2026)
Mac and iPhone/iPad. Each part of How it works is now: a title, one picture of the real screen (day and night, invented
values only) with small numbered circles, and 2–7 lines of one sentence each; a numbered line explains the circle with
the same number. Under each picture a capsule "Click to see it bigger" (Mac) / "Tap to see it bigger" (iPhone/iPad)
opens the part big: picture, circles, lines and Done (Escape on the Mac). On the iPad (regular width) it covers the whole
screen; on the iPhone it is a sheet. Parts without their own screen are lines only.
- Shared code: `Shared/Guide.swift` — `GuideLine(n, text)`, `GuideMark(n, x, y)` (share of the picture, from the top
  left), `GuidePart(picture:marks:)`, `GuideNumber` (black by day, white by night), `GuidePictureView`, `GuideLinesView`,
  `GuideViewer`. Identifiers: `guide.how`, `guide.picture.<name>`, `guide.viewer`, `guide.viewer.done`.
- Pictures: asset catalogue image sets (day + night as the dark appearance), 256 colours, made by
  `Tools/guide-pictures.py ios|mac <folder>` from real screenshots:
  - iPhone: own simulator, DEBUG launch arguments `-hoDemo` (invented screenshots, files from the Mac, Sent list, Mac
    line; nothing read from iCloud or Photos), `-hoDemoMark -hoDemoSelect` (Mark screen on an invented order page,
    the arrow selected), `-hoDemoSettings`; `simctl io screenshot`, light then dark.
    Sets: guide-send, guide-shots, guide-frommac, guide-sent, guide-mark, guide-settings.
  - Mac: test copy (own bundle id), DEBUG `-hoGuideMenu <png>` (the real menu with invented files, texts and device
    lines, opened and photographed by `screencapture -l`) and `-hoGuideSettings <png>` (the real Settings window, General).
    Sets: guide-menu, guide-menu-received, guide-menu-send, guide-mac-settings (cut right of the sidebar and below the
    folder line). The Mac screen must be unlocked for these.
- Mac parts (5): Receiving, Day folders (Settings picture), Text and links, Send to iPhone, The menu (menu pictures).
- iPhone/iPad parts (15): pictures for Send, iPhone and iPad, Last screenshots, Recent marks, Mark, Hide what is private,
  Select and change, Curved arrow, From your Mac, Sent list, Mac reachable?, Tell me when something arrives;
  lines only: iPad (one iPhone simulator only), More (a menu), Share sheet (runs in other apps).
- Quick Mark side (Mac): already had pictures for 9 of its 15 parts. Now: capsule under each picture, Done (was Close),
  plain dots instead of numbers 1, 2, 3 before the lines (its pictures carry no circles, so a number meant nothing);
  the 6 parts with no picture (Zoom and pan, Curved arrow, Copies, Timer/scrolling/recording, Beautify/history, History)
  show lines only instead of a grey placeholder box.
- Signs in this app (both): new sign "numbered circle".
- Screen tests (one per app, by identifier): `iOS/UITests` and `Mac/UITests`, `testHowItWorksShowsPictureGuide`.
  The Mac app's Debug build now has its own bundle id `com.schabbauer.AMSHandOverMac.debug`; launch argument
  `-uiTestGuide` opens only Settings on How it works (no capture keys, no menu bar symbol); iPhone `-uiTest` skips the
  notification question.

### The guide's old full wording (before 0.40), kept here for every detail
**Mac, Hand Over side**

#### Receiving
- The app sits in the menu bar and watches the iCloud Drive inbox.
- A file is taken only when it has fully arrived; the inbox copy is removed at once.
- A clear sound and a notice tell you it arrived; nothing ever opens by itself.
- The notice for a picture has Mark, Copy and Show in Finder; other files have Copy and Show in Finder.

#### Day folders
- Files go into Downloads/Hand Over/2026-12-05, one folder per day.
- Screenshots are renamed "Screenshot 2026-12-05 20.15.30.png"; other files keep their name.
- Same name twice? " 2", " 3" is added. Nothing is overwritten.
- In Settings you can move day folders older than 30 days to the Bin; it is off until you switch it on.
- Quick Mark also keeps your newest 40 captures as PNG files in Pictures, Hand Over history.

#### Text and links
- Text or a link sent from the iPhone goes straight onto the Mac clipboard.
- A notice says "Copied to the clipboard"; paste it anywhere.
- The menu keeps the last five; click a text to copy it again.
- A picture that arrives goes on the clipboard too, so you can paste it at once; Settings, General switches it off.

#### Send to iPhone
- Drop files on the menu bar icon, or choose Send to iPhone in the menu.
- In the Quick Mark editor, Send to iPhone carries the marked picture the same way.
- They wait in iCloud; the iPhone app lists them to open or share.
- Send clipboard to iPhone, under it in the menu, sends what you copied last: files, else a picture, else text.

#### The menu
- The menu shows the last five items; click one to find it in Finder.
- Drag a file from the menu into a folder or an app; Copy puts it on the clipboard.
- Menu pictures too big or too small? Settings, General, Pictures in the menu.
- Every minute the Mac tells the phone it is there ("Mac reachable?").
- Grey lines above Send to iPhone say when the iPhone and iPad were last seen: a green tick if just now, a clock if not.
- Settings and Quit AMS Hand Over are at the end of the menu.

**iPhone and iPad**

#### Send
- Tap Send, which says where it goes (Mac, iPad or iPhone), then pick Photos and Videos or Files; pick as many as you like.
- Photos go as the original. Over 100 MB the app asks first.
- A bar shows how far a big file is; a failure is tried again quietly 3 times.
- If it still fails, a red line with Try again stays until it is sent or you tap Dismiss.

#### iPad
- On a wide iPad screen the main screen has two columns: Send, Last screenshots and Sent on the left, From your Mac on the right.
- When the window is narrow, it is one list, like on the iPhone.
- Send, Mark and Share work the same; the name under the icon is Hand Over iPad.

#### iPhone and iPad
- Above Send, pick To: Mac, or your other device (iPad on the iPhone, iPhone on the iPad).
- It arrives in From your iPhone or From your iPad when Hand Over is opened there.
- The Share sheet has the same To switch; with no screen it uses your last choice.

#### Mark
- Pick one picture and the Mark screen opens: Arrow, Box, Line, Pen, Text, Number, Crop, Hide.
- Each tool has its own colour; pick another colour or one of 3 thicknesses.
- Undo, or shake the phone. The bottom button (Send to Mac, iPad or iPhone) sends it in one tap.
- With a keyboard on the iPad, V A R L P T N C B pick the tools and ⌘Return sends; small grey letters show the keys.

#### Hide what is private
- Hide (brown, last tool): drag over a name, a number or a face.
- It becomes solid blocks that cannot be read, in the preview and in the sent picture.
- Select moves it, drags its corners, duplicates or removes it; the Share sheet preview may show the blocks in a different size.

#### Select and change
- Select (first tool): tap any mark; drag to move, drag its handles to change it.
- A colour or thickness now changes the selected mark; Duplicate copies it, Delete removes it.
- Box: Fill, Rounded. Line: Dashed, ends. Text: Box, Bold, size S M L. Undo and Redo at the top.

#### More: style, beautify, Anna
- More (top) holds Style: save your colours and options under a name, and put them back.
- Beautify puts the picture on a calm background with rounded corners and a shadow.
- Send to Anna opens Messages with the picture; set her in Settings, Marking.

#### Recent marks
- Recent marks (under the screenshots) keeps your last 20 marked pictures.
- Tap one: it opens with its marks still editable.
- Send it again to the Mac, or to Anna.

#### Curved arrow, zoom
- Every arrow is curved; tap it and drag the orange middle handle to bend it.
- Straighten makes the selected arrow straight again.
- Pinch to zoom, two fingers to move; Fit shows the whole picture.

#### Last screenshots
- The strip shows your 5 newest screenshots.
- Tap one to mark it and send it.
- Press and hold to send it as it is.

#### Share sheet
- In any app, tap Share and choose Hand Over.
- A picture opens straight in Mark; mark it, or leave it as it is.
- Top right, two green buttons: the iPad sends it to the iPad, the Mac sends it to the Mac.
- Several pictures (2 to 10): one by one, each with its own iPad or Mac button; Skip leaves one out.
- Cancel closes the Share sheet; nothing is sent.
- Text and web links sent to the Mac land on its clipboard.
- After Send, it says “Putting it into iCloud…” and waits until iCloud has the file (20 seconds at most).
- Green tick “Handed over to Mac”: it is in iCloud now; the Mac takes it within seconds when it is awake.
- If iCloud is slow, the note says so: the file is safe on this iPhone, goes on its own, and shows as Waiting until the Mac has it.
- The Share sheet itself can take a few seconds to open; that is the iPhone starting it.

#### Tell me when something arrives
- Settings has a switch “Tell me when something arrives” (on).
- The iPhone looks now and then, often within the hour; a notice says “From your Mac: Report.pdf”. Open Hand Over to get things at once.
- If notifications are off for Hand Over in the iPhone’s Settings, an amber line says so and opens them.

#### Mac reachable?
- The Mac tells the phone every minute that it is there; an iPad or iPhone counts as seen while Hand Over is open on it.
- Green tick: "Mac last seen 2 min ago" (or "iPad last seen 2 h ago"). Orange clock: that device is away.
- If it is away, files wait safely in iCloud until it is back or opened.

#### Sent list
- Every file you send shows in the Sent list for 30 days, with a small picture or symbol first.
- Waiting (clock): on its way. Delivered (green tick): the other device has it, and the list says what it is called there.
- Each item says From iPhone or iPad, To Mac, iPad or iPhone, with small symbols.
- Send again sends it once more to where it first went, for 7 days after it was sent.

#### From your Mac
- Drop a file on the Mac's menu bar icon and it shows here, with a small picture of itself.
- Something new from the Mac shows in green with the word New, and the heading turns green.
- The green goes away when you leave the app after seeing it.
- Tap it to open it, or use the share button.
- A file from the Mac reaches both your iPhone and your iPad.
- Swipe left to remove it from this iPhone or iPad only.


## 0.41 (54) — Numbers is the start tool (17 Dec 2026)
- His ask: "Make Numbers the default choice, not Arrows."
- Mac: `EditorState.tool` starts as `Tool.counter` when the bar switch `barTool.counter` is on (default on); when he switched Counter off the bar, it starts as `.arrow` (before 0.41: always `.arrow`). Rule `StartTool.name(counterOnBar:)` in QuickMarkCore; test `RulesTests.testStartToolIsNumbers`.
- iPhone/iPad (app and Share sheet Mark): `MarkView.tool` starts as `.counter` ("Number"); before: `.arrow`. There is no bar switch on iOS.
- Not remembered between pictures: every new picture starts on Numbers again.
- Guide: Mac Quick Mark "Mark it" line and iPhone "Mark" line 1 say so. Mac fix shipped here too: day menu guide picture retaken (commit d03e02c).

## 0.42 (55) — small text box, text turns in 15° steps (17 Dec 2026), Mac only
- His ask (screenshot of the Text tool): "Make the text area smaller when I activate it before actually entering text" and "turn the text in 15° increments".
- Typing box: `EditorCanvas.openTextBox` starts the `MarkTextView` at `TextBoxWidth.width(textWidth: 0, …)` = font size × 1.2 + padding × 2 (≈ 22 pt for M); `textDidChange` sets the width to the used line width + padding × 2 + 4 pt, never past `textRoom` (the room to the picture's right edge, at least 60 pt), where the words wrap. Before: the box was always the whole room wide. Text container width stays `textRoom`.
- Turning: `EditorState.textAngle` (degrees, starts 0 per picture, not remembered). `turnText(by: ±1)` turns the selected text mark (`Mark.angle`, radians) one step, or sets `textAngle` for the next text when nothing is selected; an Info box beeps and stays straight. New text gets `textAngle` at commit (`commitText`). Typing is always straight; the turn shows once committed. Rule `TextTurn` (step 15, `snapped` to −165…180, `turned`, `label`) in QuickMarkCore.
- Bar: Text options end with "Turn ↺ [  0°  ↻ ]" (`opt-turn-left`, `opt-turn-angle`, `opt-turn-right`; SF Symbols rotate.left / rotate.right, Text blue), hover tips. Keys `[` and `]` with the Text tool, also when typed with Option (Swedish ⌥8 / ⌥9); with a non-text mark selected they beep (selected text or next text).
- Bar width: `BarWidth.top` room for the options grows 470 → 620 pt (bar with grey keys and all 12 tools: 927 → 1077 pt; without keys 969 pt), room for the "Selected" label too; Box, Bold, Size follows picture never squeeze to "B…".
- Green turn handle: a text mark snaps to 15° steps; rectangles keep turning freely (small snap to 0 as before).
- Test `RulesTests.testTextTurnsIn15DegreeStepsAndBoxStartsSmall`.
- iPhone/iPad unchanged (stay 0.41 (54)).

## 0.43 (56) — eleven Quick Mark picks (17 Dec 2026), Mac only
- His picks: both 0.42 ideas (turn while typing; 15° for boxes) + 10 new ideas, all ticked; "Option-drag copy" already existed (Select, since 0.21) — told him, not rebuilt.
- Rules in `QuickMarkCore/MarkingExtras.swift`: `MarkerRule` (width = pen points × 4, opacity 0.4), `HideStyle` (mosaic/blur/solid, blur sigma = max(14, spot px height / 3, picture px width / 60); blurred pieces cached per picture (held strongly) and per spot), `FocusKind` (spotlight/magnifier, dim 0.5, zoom 2, smallest lens 60 pt), `StampKind` (numbers/letters/tick ✓/cross ✕), `TextChoices` (UserDefaults `text.choices`: box, bold, follows, outline, size), `RecentWords` (`text.recent`, 8 newest, no repeats ignoring case, ≤ 60 characters), `AlignGuide.snap` (nearest of left/middle/right × others within tolerance). Test `RulesTests.testMarkingExtras`.
- `Mark` new fields: `outline`, `marker`, `focus: FocusKind?` (a `.rect` that is a Focus mark → `Mark.tool == .focus`, never turns), `hideStyle`. Saved in history as `MarkRecord.extra` ([String: String], optional, old records read as before).
- Turn while typing: `MarkTextView.turn` sets the layer's affine transform round the box middle, re-applied in setFrameSize/layout/draw (AppKit resets it otherwise — seen 17 Dec); the dashed edge is drawn turned. Box rotation handle snaps `.rect` and `.text` to 15° (`TextTurn.snapped`); keys [ ] act on any selected turnable mark.
- Focus tool `Tool.focus` (key F, `scope`, `QMPalette.focus` plum day 0.60/0.22/0.52 night 0.88/0.56/0.80, bar switch `barTool.focus`, options Spotlight | Magnifier, `focus.kind` remembered). Spotlights are drawn first as one dark layer with rounded holes (transparency layer + clear blend). Magnifier: circle of min(width, height), clips the base picture piece × 2 (clamped inside the picture), then draws every Hide mark again under the same scale, white + colour ring.
- Pen options Pen | Marker (`pen.marker`), Marker colour separate (`marker.colour`, default yellow); drawn with multiply blend at 0.4 in one transparency layer.
- Counter options 1 2 3 | A B C | ✓ Tick | ✕ Cross (`EditorState.stamp`, not remembered); stamps are counter marks with label ✓ (green) / ✕ (red), the sequence does not move; Next stepper hidden while a stamp is chosen.
- Hide options Mosaic | Blur | Solid (`hide.style`, and the selected mark). Blur: CoreImage gaussian on the cropped piece, last one cached.
- Text options: Outline toggle (off while Box is on; stroke 30 % of font size, contrast colour, round joins), Recent button (NSMenu via `BarMenu.pop`; "Remove all"; label "Click to place" while armed). Choices saved through `TextChoices`.
- Line-up guides while moving with Select: `AlignGuide` on x and y separately (spotlights ignored), tolerance 4 pt / zoom, ⌘ held = off; thin blue lines across the picture.
- Bar: `BarWidth.top` options room 620 → 700 pt (bar with keys and all 13 tools: 1077 → 1192 pt).
- DEBUG hook `-qmExtras` (+ `-qmNoSpot`) shows one of each on the invented Orders page with a turned, filled typing box.

## 0.44 (57) — Magnifier beside its spot, two fixes (17 Dec 2026), Mac only
- His ask: the Magnifier always covered the spot it showed; he wants it beside the spot with a line.
- Rule `LensRule` (QuickMarkCore/MarkingExtras.swift): drag from spot `a` to `b`, distance d. d ≤ `besideRadius` (60 pt): lens centred on the spot, radius max(30, d), no line (a click = 60 pt lens, as before). d > 60: lens radius 60 centred at `b`, `Mark.tip` = the spot. `lineStart` = point on the ring facing the spot; nil when the spot lies under the lens (then no line). Test `testLensBesideItsSpot`.
- Drawing (`MarkDrawing.drawLens(_:spot:…)`): the source square (lens diameter / 2) is centred on the spot (or the lens middle without one); line width max(1.5, ring / 2) in the mark's colour with a 2 pt white edge, dot radius line × 2.2, drawn under the lens. Hide marks near the spot's square are redrawn inside the lens at the same scale (unchanged rule, now around the spot).
- Select: `Mark.moved(by:)` keeps a magnifier's `tip` (drag, arrow keys, Option-drag copy, Duplicate); the spot gets a round `.end(1)` handle; clicking the line selects the lens. Box handles still resize the lens.
- History: `MarkRecord.extra["spot"] = "x,y"` (`LensRule.spotText` / `spot(from:)`); records without it load as a lens over its own spot; 0.43 ignores the key.
- Fix: `EditorState.turnText` calls `onTextAngle` after turning a selected text; `EditorCanvas.followTextAngle` no longer needs `editingID == nil` — while editing it takes the edited mark's own angle (new text: `textAngle`).
- Fix: `EditorState.markerB` on a selected stroke changes only `marker` and width (× 4 / ÷ 4); the colour stays the stroke's own both ways (before: Marker colour / Pen colour). New strokes still use the Pen colour or the Marker colour.
- Reviewer fixes: every other non-Focus mark (not only Hide) is redrawn inside the lens at 2× round the spot, so whatever covers the spot covers it in the lens; `flatten` with a crop sets `lensLimit` so a lens never shows picture from outside the crop (empty lens part instead); `LensRule.place(…, picture:)` keeps a beside lens on the picture (centred when the picture is smaller than 120 pt), `LensRule.onPicture` keeps the spot handle on it; the spot handle is checked before the box handles.
- Known: while a text box is open, [ and ] type brackets (the bar's Turn arrows turn it); Esc after Turn keeps the turn (it is its own undo step).
- Bar option text: "Drag from a spot to where the lens goes, or click the spot." (about the old length, fits the 700 pt options room).

## 0.44.2 (60) — bar labels show all their words (17 Dec 2026), Mac only
- `TipView` (HoverTip.swift) had `.frame(maxWidth: 380).fixedSize()`: the outer fixedSize measured the line text at its one-line height, so a long tip (Focus) was clipped top and bottom.
- Now `TipWidth.width(tip)` = longest of title(+key) and line, measured with the callout-semibold / caption fonts, at most 380 pt; the label gets that fixed width and `.fixedSize(horizontal: false, vertical: true)`, so it grows as tall as the wrapped words.
- Reviewer fixes: the label is kept inside the screen top and bottom (was only moved over the bar, unchecked); 4 pt slack on the measured width so a short label never wraps one word; `invalidateShadow()` after each new size.

## 0.44.1 (58) — Text options fit when a text is selected (17 Dec 2026), Mac only
- Found in the 0.44 picture round: Text options with "Selected" + colour + Box/Outline/Bold + Size follows picture + XXS–L + Turn + Recent were wider than the 700 pt options room; Recent was cut off (since 0.43).
- `EditorToolbar` Text case: "Size follows picture" and the size picker show only when nothing is selected (they bind to `textFollows` / `textSize`, the next text's size, never the selected mark's). With a text selected: Box, Outline, Bold, Turn, Recent.
- Reviewer fix: with the Text tool, a text changed by double-click stayed selected after it was finished, so the sizes would have stayed hidden (and Turn kept aiming at the old text). Now `commitText` clears the selection unless the Select tool is on, and `beginText` clears it for every new text.


## 0.45 (19 Dec 2026) — capture pointers
`CaptureCursor.for(mode)` (Capture.swift) builds one cached 56×56 pt NSCursor per CaptureMode, hot spot in the centre. Text and Area: crosshair 18 pt (white 3 pt under black 1.2 pt) + badge below right: SF Symbol `character.cursor.ibeam` (text) / `rectangle.dashed` (area), 12 pt semibold white on an app-green rounded pill with a white edge. Window: `macwindow` 18 pt on the pill, centred, no cross. Used by resetCursorRects and setCursor (mouseMoved/mouseDown). Before: crosshair for area + text, pointingHand for window.

Esc while typing (0.45): MarkTextView.keyDown 53 → onCommit, EditorCanvas.escape() → commitText() (was dropText). ⌘Z while typing still drops the open text.


## 0.46 (21 Dec 2026) — tool defaults, capture pointer offset, text capture buttons
Settings › Tool defaults (`QMToolDefaultsPage`, SettingsPage.tools): writes the keys the editor already remembers — `colour.<tool>` (AppSettings), `size.<tool>` (ToolSize), `text.choices` (TextChoices), `rectFilled`/`rectRounded`/`rectFillPercent`, `pen.marker`/`marker.colour`; new keys `line.dashed`, `line.cap` (EditorState now loads/saves them; before always plain). EditorState is made per picture, so open pictures keep their choices.
`CaptureCursor`: image 110 pt, cross at (24,24) = hot spot, green badge centred 40 pt right and 40 pt down (≈ 56 pt ≈ 2 cm); window mode now has the cross too.
TextResultView: Copy button removed (copy still runs on open and after a translation); `translate(to:)` with explicit `en` / `sv` buttons (text-translate-en / text-translate-sv); `TextCaptureRule.translationTarget` no longer used by the box (rule + test kept).

## 0.47 (21 Dec 2026)
`CaptureCursor.pointerCm` (UserDefaults `pointer.cm`, 0.5–4, default 2) sets the badge distance (diagonal = cm × 28.35 / √2 pt per axis); cache key includes it; Settings slider `set-pointer-cm`. Tool defaults: `resetAll()` removes colour.*, size.*, text.choices, rect*, line.*, pen.marker, marker.colour. TextResultView: after a translation "Copy the original instead" (text-copy-original).

## 0.48 (21 Dec 2026)
TextResultView: translate(to:) takes en/sv/de (text-translate-de), box width 540; `originalOnClipboard` toggles the one button text-copy-original between original and translation (reset to false after each translation). Settings: `set-pointer-preview` draws CaptureCursor.for(.area).image.

## 0.48.1 (21 Dec 2026)
TextResultView button row: caption "Translate:", buttons English/German/Swedish with `.fixedSize()` (ids text-translate-en/de/sv unchanged); each is also disabled when `translated && shownTarget` equals its code.

## 0.48.2 (24 Dec 2026)
Menu bar item length 18 (was `NSStatusItem.squareLength` = 22), the width of the 18-point picture; on screen plus the Mac's own spacing. `MacModel.applyLogin` does nothing unless the app sits in /Applications or ~/Applications (install.sh puts it in the second).

## 0.49 (68) - says why iCloud waits (27 Dec 2026), Mac + iPhone/iPad
Cause of the ask: the Mac sat on an iPhone hotspot with Low Data Mode on; iCloud Drive did not move and nothing said so.
- Core `Connection.swift`: `ICloudPause` (`lowData`, `offline`; offline wins; `from(connected:lowData:)`), `ConnectionWatch.shared` (one `NWPathMonitor` on the main queue; connected = status is not `.unsatisfied`, lowData = `isConstrained`). It covers this device only. DEBUG argument `-hoPause lowData|offline|none`.
- iPhone/iPad: row `icloud.paused` under the last-seen line (`wifi.exclamationmark`, Palette.waiting): the reason, then what to do.
- Share sheet: `UploadNote.line(uploaded:target:pause:)`; the upload wait is `UploadNote.wait`: 20 s, Low Data Mode 8 s, offline 3 s. Still waiting: orange clock, "Waiting to go to Mac" (`doneNote(paused:)`), the reason, shown 5 s (else 2 s). A file that did upload always gets the ordinary line.
- Mac: first line of the menu, with "open settings" (opens the network settings pane); the send notice reads "Waiting to go to your iPhone" with the reason as subtitle; the marking window and the recording panel say "Waiting to go to (your) iPhone".
- Limit: a network that is connected but has no working internet behind it is not recognised as offline.
- Test: `testICloudPauseSaysWhy`.

## 0.50 (69) - measured, not guessed (27 Dec 2026), Mac + iPhone/iPad. Replaces the Low Data Mode part of 0.49.
0.49 was built on a wrong finding: on 27 Dec the Mac moved iCloud files all evening in Low Data Mode (a send at 19:09:21 arrived 19:09:37). The stuck files arrived within a minute of Hand Over being opened on the iPhone, so most likely they had not left the iPhone.
- `ICloudPause`: `offline` (no path, or two Apple https addresses both fail in two rounds, asked together, at most 13 s; an answer from an earlier network is thrown away; needs `com.apple.security.network.client` on the Mac) and `stuck`. Low Data Mode is no longer looked at. DEBUG `-hoPause offline|stuck`, `-hoDemoAway`.
- `ConnectionWatch.check()`: on a new network, on every phone refresh and every Mac beat; a good answer counts 5 minutes, a bad one is asked again at the next call.
- iPhone/iPad `stuck`: a file this device sent, still in the inbox, not uploaded 60 s after Send (`PhoneModel.measureICloud`).
- Mac `stuck`: `heartbeat.json` not uploaded at three beats in a row (counted in tries and reset on wake, so sleep is no false alarm).
- Mac not seen: `Heartbeat.away` under the last-seen line. The Mac cannot tell the phone more, its news travels through iCloud too.
- Share sheet: tick only when iCloud has the files; else orange clock, "Waiting to go to ...", 5 s. Longest wait 20 s, offline 3 s. A partly failed round says "2 of 3 on the way to ...".
- Test: `testICloudPauseIsMeasured`.

## 0.51 (70) - Mark screen round (29 Dec 2026), iPhone + iPad only. The Mac stays 0.50 (69).

Files: `iOS/Sources/MarkView.swift`, `MarkModel.swift`, `MarkExtras.swift` (all three also in the Share extension), rules in `Core/Sources/HandOverCore/MarkRules.swift`, data test `testMarkToolsRememberAndCropFrameStaysInside`, screen test `MarkTextUITests.testTextBoxTakesTwoLines`.

**What each tool remembers.** `MarkPrefs` (MarkExtras) reads and writes UserDefaults `mark.colour.<tool>` (0...6) and `mark.size.<tool>` (0...2) through `MarkMemory.value` (Core): never saved or out of range = the tool's start colour / Medium. `MarkView.colours` and `MarkView.sizes` start from them; `setColour` / `setThickness` save at once, for the selected mark's tool or else the current tool. The Share sheet is its own program and keeps its own copy. Still remembered as before (`@AppStorage mark.*`): filled, rounded, dashed, cap, textBox, bold, textSize. Not remembered: Number's start and letters, zoom. Style sets gained `sizes` (tool name: 0, 1, 2); a set from before 0.51 has only `thickness`, which is then given to every tool.

**Tool choices** (`optionsRow`, one row that scrolls sideways): selected mark first, symbols only, 40 x 32 pt, symbol 20 pt: Duplicate (`plus.square.on.square`, blue), Remove (`trash`, red), for a text Change the words (`character.cursor.ibeam`), for an arrow Straighten (with its word). A thin divider, then the tool's choices: Box = segmented Outline | Filled and Square | Rounded; Line = segmented Solid | Dashed and Plain | Dot | Bar; Text = `MarkIconToggle` Box (`rectangle` off, `rectangle.fill` on) and Bold, then XXS XS S M L; Number = `counterOptions`. An on toggle is filled with the tool's colour, an off one has a grey outline.

**Number.** Two round signs in one grey pill: `1.circle` / `a.circle`; the one in use is the `.fill` symbol in the tool's colour with a tinted, outlined cell. Beside it the menu "Starts at" with the first label in a small full circle (1...20, or A...T). The hint reads "Tap to place A, then B, then C." with letters.

**Typing a text** (`textPanel`, replaces the tools while `askText`): Cancel (Esc) | "New text" or "Change text" | Done (Command-Return) in the text's colour; a field that grows from 1 to 5 lines (`TextField(axis: .vertical)`, Return = new line); one grey line of help; Box, Bold, sizes; the seven colours. The words are drawn live (`shownItems`). Before the first letter a short bar in the text's colour marks the place (`typingCaret`). A touch or drag on the picture moves a NEW text; it does nothing to a text being changed. Done: new text = one undo step; changed words = one undo step; words unchanged = none; a changed text left empty is removed (one undo step); a new text left empty adds nothing. Cancel leaves everything as it was. Words are trimmed of spaces and empty lines at both ends. Undo, Redo, Send and the tool keys of a hardware keyboard are off while typing.
Changing an existing text: with Select, a tap (finger moved under 8 pt) on a text that was already selected, or the I-beam button.

**Free text size.** `MarkItem.textScale` (share of the picture's width, nil = the picked size) wins over `textSize`; `MarkDrawing.textFactor`. A text's four handles sit on a frame 6 pt outside the words. Dragging one: `TextScaleRule.scaled(factor, from: start distance, to: distance now)` measured from the opposite corner, which stays in place; limits 0.012...0.30. Saved in `MarkItemRecord.textScale` (optional; marks saved before 0.51 open as before). The size switch shows nothing picked for a dragged size; picking one clears `textScale`.

**Box handles.** Four corners (17 pt) as before and, when the box is at least 64 pt wide / high on screen, one smaller handle (12 pt) in the middle of each side (`DragMode.edge`): that side follows the finger, the other three stay. Handles: white, thin blue edge, soft shadow. The frame of a selected mark is a solid 1.5 pt blue line on a white line; arrows and lines have no frame, only their end handles.

**Crop** (`cropLayer`, `CropRule` in Core). With the Crop tool the picture is drawn 14 pt smaller on every side so the corners show. The frame = `state.crop` or the whole picture. Outside is dimmed (62 %; 50 % with other tools). Corners 22 pt long, 4 pt thick, just outside the frame; a bar in the middle of a side when it is longer than 110 pt; a grid of thirds while a finger moves it. A touch within 28 pt of a side or corner holds it (`CropRule.grip`); inside, away from the sides, it moves the frame; `CropRule.resized` / `moved` keep the frame inside the picture and at least 44 pt on screen. A touch inside a frame that holds the whole picture, or further than 28 pt outside the frame, draws a new frame from the finger's path (min 24 pt), as before 0.51. A frame pulled back to the whole picture is no crop. Each drag is one undo step. "Whole picture" (was "Reset crop") removes the crop.

**Header.** Cancel | Undo, Redo, More as 36 pt circles with a 20 pt symbol (`MarkRoundIcon`: indigo on 15 % indigo; grey when there is nothing to undo) | Send. `MarkSendStyle`: capsule 36 pt high, gradient (0.11, 0.44, 0.30) to (0.05, 0.31, 0.20), white 22 % edge, soft shadow, white marks; the same by day and night; used for "Send to Mac" and the Share sheet's place buttons. More > Beautify has the second line "Background, round corners, shadow".

**Hints.** Pen: none. Select with a mark selected: one line for that kind of mark. Crop: "Drag a corner or an edge of the frame. Drag inside it to move it."

**Tool row.** Every symbol sits in a 22 pt high box, Select's arrow 1.5 pt up, so the words stand on one line.

DEBUG launch arguments (pictures, screen tests): `-hoTool <tool>`, `-hoSelect <tool>`, `-hoDemoType`, `-hoDemoCrop`, `-hoDemoTargets`; the demo picture has a text mark.

Not done on purpose: How it works and "Signs in this app" (paused until 31 Dec 2026); to bring up to date then: Mark part (line "Duplicate copies it, Delete removes it"), new signs (round 1 / A, full-colour toggle, crop corners, I-beam), guide-mark picture. The Mac's What's new needs a 0.51 line at its next release.

## 0.52 (71) - a note under the picture (29 Dec 2026), iPhone + iPad only. The Mac stays 0.50 (69).

His ask: "extra text description, but not on the picture itself, more like a prompt to Claude". His pick of three ways: the strip under the picture (one paste carries both).

- **Data.** `MarkState.note` (String, empty = none); so Undo/Redo, "nothing to send = the original file" (`isEmpty`) and Recent marks cover it. `MarkHistory.Saved.note` is optional (pictures marked before 0.52 open without one); a picture with only a note is kept in Recent marks too.
- **Rules** (`NoteBandRule`, Core; test `testNoteBandSizesAndCleanNote`): kept note = trimmed at both ends, at most 2,000 letters, every line end ("\r\n", "\r") becomes "\n" first, never two empty lines in a row, at most 60 lines (what follows is joined onto line 60 with spaces, so the band cannot grow without end and no word is lost) (`clean`); page width = max(picture width, 480 px); font = 3.6 % of the page width, rounded, held between 20 and 96 px; padding = 0.8 x font.
- **Long notes.** When the band would be taller than 0.75 x page width, the font shrinks in steps of 15 % down to 20 px at the least (memory in the Share sheet; a short note is never touched).
- **Drawing** (`NoteBand.apply`, MarkExtras): after the marks and the crop, before Beautify. The picture at the top (centred when narrower than the page), under it the band: paper (0.97, 0.96, 0.93), words (0.10 grey) in the system font, medium weight, line spacing 0.18 x font, wrapped by words; a line of 22 % black, 0.06 x font high, between picture and band. The page is not opaque (see-through parts of a picture stay) and uses ordinary colours (half the memory of wide colour, for the Share sheet); a narrow picture has paper on both sides. The quick send through Messages gets the band too.
- **Screen.** The grey hint line above the tools has at its right end the button Note (`text.below.photo` + word, 28 pt high, plum `Palette.note`: 15 % plum without a note, full plum with one; id `mark.note`). With a note, a paper box under that line shows up to two lines of it as it will be printed, by day and by night (`mark.note.preview`); a tap on either opens the typing box.
- **Typing box** (`notePanel`, in place of the tools): Cancel (Esc) | "Note under the picture" | Done (Command-Return), a field of 2 to 6 lines (1 to 2 with the iPhone on its side), Return = new line, one grey line of help. From 1,800 letters on an amber line counts "N of 2000 letters" (`mark.note.count`); past 2,000 it says "N letters too many. Shorten the note, then Done." and Done is off (the field itself cuts nothing). With the iPhone on its side the paper box above the tools is hidden (the Note button's full colour still says there is a note). Done = one undo step when the words changed; an empty box takes the note away; Cancel changes nothing. While it is open: no drawing on the picture, the top Cancel, Undo, Redo, More and Send are off.
- DEBUG launch arguments: `-hoDemoNote`, `-hoDemoNoteType`, `-hoDemoRender` (writes the finished picture to the app's Documents as render.png).
- Screen test `MarkNoteUITests.testNoteIsTypedAndShown`.
- Known, left as it was (same as for marks since 0.24): a Recent mark reopened, emptied of everything and sent goes out as the stored copy and its Recent entry keeps the old marks and note.
- Not done on purpose: How it works and Signs (paused until 31 Dec 2026): then add the Note button, the paper box and a picture of a sent picture with its band. The Mac does nothing new: the band is part of the picture it receives.

## 0.53 (72) - Mark screen: drawings in place of words (29 Dec 2026), iPhone + iPad only. The Mac stays 0.50 (69).

His seven asks after 0.52.

- **Note button.** Now the last thing in the tools row, after a 30 pt divider: `doc.text` (22 pt, plum `Palette.note`), 32 pt wide (the nine tools stand without gaps, so each keeps about 39 pt on a 402 pt iPhone and "Number" still fits at 320 pt), as high as the row, no word (his ask). With a note: `doc.text.fill` on 18 % plum. It is not a tool and never looks "in use" like one (those have a full ground). id `mark.note` as before. The typing box's heading uses the same symbol.
- **No help lines.** Gone: the hint line above the tools (`hintText`, `MarkTool.hint`), the grey line under the text typing box, the grey line under the note box. Kept: the amber count of letters in the note box (a warning), the placeholders in the two fields, the second line under Beautify in More.
- **Box and Line choices** (`MarkSegments`, `MarkBoxSample`, `MarkLineSample` at the end of MarkView): each choice is a row of drawn cells, 42 x 28 pt in a 2 pt frame = 32 pt high (the height of the segmented controls they replace; 90 pt wide for two, 134 for three; the word controls were about 130 and 160). The cell in use: the tool's colour as border (90 %) and ground (18 %), its drawing in the tool's colour; the others grey. Box: outline | filled and square | rounded; each pair draws the other pair's choice too. Line: solid | dashed and plain | dot | bar ends (drawn at both ends, dashed when Dashed is on). ids `mark.opt.fill.0/1`, `mark.opt.rounded.0/1`, `mark.opt.dashed.0/1`, `mark.opt.cap.0/1/2`; spoken names Outline, Filled, Square corners, Rounded corners, Solid line, Dashed line, Plain ends, Dot ends, Bar ends.
- **Starts at**: the `chevron.up.chevron.down` is gone; the chip is "Starts at" + the round sign.
- **Arrow, hold to straighten** (`HoldRule`, Core; test `testHoldAtTheEndOfAnArrow`; `watchRest` in MarkView): while a new arrow is drawn, a finger that stays within 6 pt for 0.5 s makes the arrow straight (bend 0) when the arrow is at least 24 pt long; a rigid tick is felt; a finger that then moves on more than 20 pt from where it rested draws the curve again and the watch starts anew (a pause while aiming is no wish), so only a rest at the end counts. A second finger (pinch) ends it with the drag. Drawn without resting: bend 0.3 as before. The Straighten button for a selected arrow stays.
- Not done on purpose: How it works and Signs (paused until 31 Dec 2026): then the Note button, the drawn choices and the hold are new there.

## 0.54 (73) - an arrival you hear (30 Dec 2026), Mac only. The iPhone/iPad stay 0.53 (72).

His ask: "Play more sound when a file is received so that I really get aware of it."

- `ArrivalRing` (Core): system sound "Hero", volume 1, 2 strikes, 1.1 s apart (the sound lasts 1.06 s), about 2.2 s in all. Before: "Tink" (0.56 s) once at volume 0.35. Measured over the loudest 0.3 s, one strike is about 6 times the old amplitude.
- `AppDelegate.playArrival` plays it for files, text and links alike. `ArrivalRing.mayStart`: arrivals within 2.2 s of the last start do not ring again; a clock set back never silences it.
- It follows the Mac's output volume and mute; it is played by the app itself, not by the notification.
- Settings > General: the switch reads "Sound when something arrives" (key `soundOnArrival` unchanged, so an earlier choice stays).
- Quick Mark's soft copy sound ("Tink") stays; the arrival no longer sets that same sound to 35 %.
- To do: the guide picture `guide-mac-settings` still shows the old name of the switch.

## 0.55 (74) - choose the arrival sound (30 Dec 2026), Mac only.

His ask: "Build the choice of four sounds straight away". Replaces the fixed sound of 0.54.

- Settings > General, under "Sound when something arrives": buttons Hero, Glass, Submarine, Funk; below them Once, Twice and "Click to hear it." The chosen ones are full colour (`Palette.folder`), the others quiet. With the switch off the block is pale and cannot be clicked. Identifiers `settings.sound.<Name>`, `.once`, `.twice`.
- Every click plays the sound as chosen, also on the button already chosen; a new click ends the sound before it, also its second strike. Cancel / Save as everywhere.
- Keys `arrivalSound` (system sound name) and `arrivalTwice` in `MacSettings`; missing = Hero, twice (as 0.54); an unknown name reads as Hero and the other settings stay.
- `ArrivalRing.gap` = 1.1 s to the second strike (all four have faded by 0.6 s). `ArrivalRing.length` = gap x strikes; arrivals within it do not ring again.
- `ArrivalPlayer` (AppDelegate.swift) plays arrivals and try-outs, always on its own copy of the sound at volume 1; if macOS lacks the sound, the alert sound plays.
- Loudness over the loudest 0.3 s: Hero is the strongest; Funk, Submarine and Glass are about 75, 70 and 60 % of it.
- To do: retake the guide picture `guide-mac-settings` with the new buttons and place its numbered circles again.

## 0.56 (75) - the folder line (30 Dec 2026), Mac only.

His question: how to see the complete file path; his yes to this design.

- Settings > General, "Received files go to": the folder in short words (`FolderWords.short`, Core), underlined in `Palette.folder`. The home folder's path, "Volumes" and the sandbox container are left out; iCloud Drive is named so, also in front of an app's folder in it (Obsidian); Dropbox, Google Drive and the like by the service's name; parts are joined by " › ". A very long one is still shortened in the middle.
- Hover: the full path as Finder knows it (`FolderWords.real`) and "Click to open it in Finder."
- Click: opens the folder shown (also one just picked and not yet saved). The default folder is made if it does not exist; any other that is missing or in the Bin gives a message with its path. An offline disk is never mounted just to show its name.
- Identifier `settings.folder`, as before. Saved settings unchanged.

## 0.57 (76) - a spoken text on arrival (30 Dec 2026), Mac only.

His ask: "an option to be able to enter a text that is read out loud instead" (of the sound).

- Settings > General, under "Sound when something arrives": a fifth button "Spoken text" beside the four sounds. Chosen: a text field and "Listen" appear below it. One of the five is chosen at a time; the last chosen sound is remembered. Identifiers `settings.sound.words`, `.text`, `.listen`.
- The field takes 100 letters (`ArrivalWords.limit`); line breaks and double spaces become one space. Empty: "Something has arrived" is said, and the page says so.
- Clicking Spoken text, Listen, Once or Twice says it as chosen; a new click ends what was sounding, and closing Settings ends a try-out (not a real arrival). A file landing during a try-out is announced at once. Twice = said again after 0.6 s of quiet.
- Voice (`ArrivalWords.language`): English, German or Swedish, recognised from the words; when the Mac's own language matches, or the words do not tell clearly (below 0.6), the Mac's own voice. A Mac without voices plays the chosen sound.
- Files landing while the words are being said do not start them again (at most 30 s held back). It follows the Mac's volume and mute.
- Keys `arrivalSpeaks` (missing = off) and `arrivalWords` in `MacSettings`; settings from before keep their sound.
- The Settings window is 520 high (was 460), `SettingsView.height`.
- To do: the guide picture `guide-mac-settings` (with the 0.55 and 0.56 changes).

## 0.58 (77) - a text per kind, voice and speed (30 Dec 2026), Mac only.

His ask: "Build both ideas, voice choice and different texts".

- Settings > General, with "Spoken text" chosen: three rows Picture, File, "Link, text", each a field (100 letters) and Listen; then Voice (menu) and Slow | Normal | Fast. Identifiers `settings.sound.text.<kind>`, `.listen.<kind>`, `.voice`, `.pace`. The single field of 0.57 is gone.
- `ArrivalKind.of` (Core): a screenshot or a file with a picture's name = picture; text and links = link; the rest = file. Arrivals in one go: each kind is said once, picture, file, link; 0.6 s between them.
- Empty field: the grey words are said (`ArrivalKind.standard`).
- Keys: `arrivalWords` = the picture's text; `arrivalWordsFile`, `arrivalWordsLink` (missing = `arrivalWords`, so the one text of 0.57 stays for everything); `arrivalVoice` (identifier, missing = Automatic); `arrivalPace` (unknown = Normal). Rates 0.42 / 0.5 / 0.57.
- Voice list (0.58.3): installed English, German and Swedish voices without Apple's novelty voices, sorted by name, with the country in short (UK, US) where a language has several, and Enhanced or Premium; read each time Settings opens. A voice removed from the Mac shows and speaks as Automatic. A chosen voice reads all three texts, whatever their language.
- Picking a voice or a speed, Spoken text, Once and Twice say the picture's text.
- A different kind landing while words are being said is said after them. The same kind is not said again while words are going on, nor within `ArrivalRing.length` of its last start. Words that hang are ended by an arrival after 30 s.
- With a German or Swedish voice chosen, an empty field's English words are read by that voice.
- `SettingsView.height` 610 (was 520).
- To do: the guide picture `guide-mac-settings`.

## 0.58.1 (78) - boxes to type in (31 Dec 2026), Mac only.
Every typed field in Settings stands in one box, `SeenBox` (`Mac/Sources/SeenBox.swift`, `.textFieldStyle(.seen)`), clear by day and by night: Quick send's two fields (name left of the box, example inside while empty) and the three spoken texts. The History search field keeps its own framed capsule; the style-name question keeps the system dialog. Nothing else changed.

## 0.58.3 (80) - a search in the list of voices (1 Jan 2027), Mac only.
- Settings, General, Spoken text: the Voice menu is now the shared list `SearchPick` (`Mac/Sources/SearchPick.swift`, copied unchanged from AMS-Claude-Rules), opened by a button that shows the chosen voice. Search field on top, ready to type in; arrows and Enter pick, Escape closes.
- Same choices and order: "Automatic" on top, then the voices under English, German, Swedish (`VoicePick`, `Mac/Sources/VoicePick.swift`). Typing a language finds its voices.
- A pick is saved in the draft and said at once, as before; a voice no longer on the Mac shows as Automatic.
- While the list is open, the page's Escape (Cancel) and Return (Save) wait. Identifier of the button: `settings.sound.voice`.
- The "Recent pictures" menu stays as it is: pictures with dates, nothing to type.
- Test: `Mac/Tests/SearchPickTests.swift` (no app, no window).
