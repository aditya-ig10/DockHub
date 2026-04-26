# DockHub — Codebase Reference

DockHub is a Flutter app that brings Docs, Sheets, and Slides into a single
neo-brutalist surface. It runs on iOS and Android, syncs through Firebase Auth
and Google Drive, and falls back gracefully to local-only storage when no
network or Drive access is available.

> Phase 3.1 status: editors are local + autosaving. Sheets and Slides have
> their own grid / canvas editors with view + edit modes. Docs has view + edit
> modes layered on top of the existing Quill editor.

---

## 1. App architecture

```
lib/
├── main.dart                  Firebase init + ProviderScope + MaterialApp.router
├── config/
│   ├── routes.dart            GoRouter with auth-redirect + email-verification gate
│   ├── theme.dart             Light + dark neo-brutalist themes
│   ├── accent_colors.dart     User-selectable accent palette
│   └── constants.dart         Colors, strings, shared keys
├── models/
│   ├── app_type.dart          docs / sheets / slides enum + helpers
│   ├── editor_mode.dart       view / edit enum (passed via ?mode= query)
│   ├── drive_file.dart        Common file shape used by all three apps
│   ├── sheet_data.dart        Cell, format, tab, sheet
│   ├── slide_data.dart        Element, slide, theme, presentation
│   └── app_user.dart          Lightweight wrapper around FirebaseUser
├── providers/                 Riverpod state for auth, files, themes, editors
├── services/                  Auth + Drive + Formula engine + WebView cookies
├── screens/                   Auth, home tabs, editors, settings
└── widgets/                   NeoCard / NeoButton / NeoTag / NeoContextMenu …
```

State is Riverpod top-to-bottom; all editors reach for state through
`ref.watch` / `ref.read`. There is no global singleton outside of
`GoogleAuthService.instance`.

---

## 2. Routing

`config/routes.dart` is the single source of truth.

| Path                               | Purpose                                          |
| ---------------------------------- | ------------------------------------------------ |
| `/splash`, `/onboarding`           | First-run + warmup                               |
| `/login`, `/register`              | Email/password + Google sign-in                  |
| `/forgot-password`                 | Send password reset email                        |
| `/verify-email`                    | Gate for email/password users until verified     |
| `/home/recent`                     | Default tab — mixed Docs + Sheets + Slides feed  |
| `/home/docs`, `/home/sheets`, `/home/slides` | Per-type home tabs                     |
| `/editor/:type/:fileId`            | Opens the editor; `?mode=view\|edit` selects mode |
| `/templates/:type`                 | Template picker for new files                    |
| `/search`                          | Cross-type search via Drive + local cache        |
| `/settings`, `/settings/profile`, `/settings/about` | Settings tree                |

### Auth redirect rules

1. Public routes (login, register, splash, etc.) are reachable when signed out.
2. Email/password users are forced to `/verify-email` until `emailVerified`
   is true.
3. Once verified (or signed in via Google), the user lands on `/home/recent`.
4. `_AuthRefreshNotifier` listens to `FirebaseAuth.userChanges()` so the router
   refreshes when a user verifies their email or rotates a token.

---

## 3. Authentication

### Email + password (`services/auth_service.dart`)

- `signInWithEmail`, `registerWithEmail`, `sendPasswordReset`, `signOut`.
- `registerWithEmail` calls `sendEmailVerification()` and writes the user
  document to Firestore (`users/{uid}`).
- All Firebase errors are mapped to `AuthException` with friendly copy.

### Email verification (`screens/auth/verify_email_screen.dart`)

- After registration the user lands on this screen.
- Buttons: **Resend Email**, **I have verified**, **Sign out**.
- The screen polls `user.reload()` periodically and pushes the user to
  `/home/recent` once `emailVerified` is true.
- The router treats `/verify-email` as a hard gate: every protected route is
  redirected back here for unverified email/password accounts.

### Google sign-in (`services/google_auth_service.dart`)

- `GoogleAuthService.instance` is a singleton.
- Scopes requested: `email`, `profile`, `drive.file`, `documents`,
  `spreadsheets`, `presentations`.
- iOS clientId is hard-coded; Android picks it up from `google-services.json`.
- `getAccessToken({bool forceRefresh = false})`
  - Returns the cached token unless `forceRefresh: true`.
  - On force refresh the cached token is dropped and `clearAuthCache()` is
    called on the live `GoogleSignInAccount` so a fresh OAuth token is fetched.
- `clearCachedToken()` lets services nuke the cache after a 401 without
  signing the user out.
- `disconnect()` revokes Drive scope; `signOut()` removes the Firebase session
  and clears the cached token.

---

## 4. Drive integration

`services/drive_service.dart` wraps `googleapis/drive/v3.dart`.

Key behaviour:

- Every API call goes through `_withRetry`, which:
  1. Builds an authed HTTP client.
  2. Catches `DetailedApiRequestError` 401/403, clears the cached token,
     refreshes via `getAccessToken(forceRefresh: true)` and retries once.
  3. Wraps any other failure in a friendly `DriveException` so UI never sees
     raw `DetailedApiRequestError(status: 401, ...)` blobs.
- `listFiles({type})` returns docs, sheets, or slides MIME-filtered.
- `searchFiles(query)` queries the union of all three MIME types.
- `createFile`, `syncFileName` are used for empty-file create + rename flows.
- **Real content uploads** (multipart media):
  - `backupDoc({name, plainText, driveFileId?})` uploads plain text and asks
    Drive to convert it into a Google Doc. Returns the resulting `DriveFile`.
  - `backupSheet({name, csv, driveFileId?})` uploads CSV → Google Sheet.
  - `backupSlide({name, driveFileId?})` creates / renames a Google
    Presentation (no PPTX conversion path).
  - When `driveFileId` is supplied the existing Drive file is updated in
    place; otherwise a fresh file is created and its id returned.

`providers/drive_link_provider.dart` keeps a `localId → driveId` map in
shared_preferences (`drive_link_map_v1`). Each editor links the local file
to its Drive id after the first successful backup so subsequent backups
overwrite the same Drive entry instead of creating duplicates.

`services/google_auth_service.dart` exposes `signInInteractive()` so editors
can prompt the user to re-grant scopes when the silent refresh path keeps
returning expired or insufficient tokens. The Backup snackbar surfaces a
**RECONNECT** action that calls this helper.

`providers/files_provider.dart` merges Drive results with local files. If the
Drive call fails for **any** reason it falls back to the locally persisted
content silently. UI never crashes on auth issues — it shows local state and
offers a *Connect Google* affordance instead.

---

## 5. Editors

All three editors accept an `EditorMode` parameter (`view` or `edit`) read
from the `?mode=` query string. Tapping a file opens **view** by default; the
3-dot menu and the FAB-create flow open **edit**.

### Docs editor (`screens/docs/docs_editor_screen.dart`)

- Wraps `flutter_quill` 11. The Quill controller drives both modes.
- Edit mode: full ribbon (`TEXT / STYLES / PARAGRAPH / INSERT`), the Page
  Settings sheet, and the rich color picker stay intact.
- View mode: ribbon + side panel are hidden. The editor is wrapped in
  `AbsorbPointer`, so the document is selectable but not editable. The header
  shows `EDIT` instead of `DONE` and surfaces a "Read-only · N words ·
  ~M min read" sub-line.
- Autosave: 1-second debounce on title or document changes; persists via
  `docs_draft_provider` (file written to local app docs / external storage).

### Sheets editor (`screens/sheets/sheets_editor_screen.dart`)

- Top: title, mode toggle, more menu (Backup to Drive, Export CSV mock).
- Formula bar with `fx` + cell address + raw editor field.
- Toolbar (edit mode only): bold/italic/underline, alignment, text + fill
  color pickers, number format dropdown, clear cell.
- Sheet grid: 30 × 16 cells. Tap selects, double-tap opens the inline editor
  dialog. Active row/column headers tint to accent.
- Bottom tab bar with `+` to add a new sheet tab in edit mode.
- Formula engine (`services/formula_engine.dart`): `=SUM`, `=AVERAGE`,
  `=COUNT`, `=MAX`, `=MIN`, `=IF`, arithmetic, `&` concatenation, range
  references (`A1:A5`). Unknown formulas resolve to `#FORMULA`.
- Persistence (`providers/sheets_provider.dart`): each sheet is serialized to
  JSON under `<doc dir>/DockHub/Sheets/<id>.json`. Boot loads everything off
  disk on first read.

### Slides editor (`screens/slides/slides_editor_screen.dart`)

- 16:9 canvas centered in the viewport. In edit mode, elements can be tapped
  to select, dragged to reposition, and **edited inline** (text elements
  expose a transparent `TextField` overlay — no popup dialog).
- Toolbar (edit mode):
  - Add Text, Add Shape (rect / circle / triangle / arrow / star), Add Image
    placeholder.
  - Text controls: B / I / U, alignment, font size, **text color picker**.
  - Shape controls: fill color, border, opacity.
  - Arrange: bring forward / send back, delete, duplicate slide.
  - Theme switcher: Default / Dark / Ocean / Forest / Sunset / Corporate.
- Thumbnail panel (≥ 600 px viewports) with **NEW SLIDE** at the bottom.
  Below 600 px, thumbnails appear at the bottom strip alongside `+ NEW
  SLIDE` so the strip remains reachable on narrow phones.
- Speaker notes: collapsible bottom drawer; read-only in view mode.
- Present mode: full-screen 16:9 letterbox, tap-left/tap-right to navigate,
  slide counter + close in the corners.
- Persistence (`providers/slides_provider.dart`): each presentation
  serializes to `<doc dir>/DockHub/Slides/<id>.json`.

---

## 6. Home shell

`screens/home/home_screen.dart` is a `ShellRoute`. The floating nav has four
tabs: **RECENT**, **DOCS**, **SHEETS**, **SLIDES**. Horizontal swipes step
through the tabs. The FAB opens the Create sheet — Docs go through the
template picker; Sheets and Slides create a new file directly in edit mode.

### Recent tab (`screens/home/recent_tab.dart`)

- Pulls `filesProvider(docs|sheets|slides)`, merges, sorts by modified time.
- Splits into **TODAY** and **EARLIER** sections.
- For email-only users, surfaces a *Connect Google for Drive sync* banner
  with a one-tap **CONNECT GOOGLE** action.
- Long-press / 3-dot menu uses `NeoContextMenu` (Open / Edit / Share /
  Delete).
- Drive errors never bubble to the UI: `filesProvider` catches all
  exceptions and keeps the local list visible.

### Per-type tabs (`screens/home/file_home_tab.dart`)

- Sections, top → bottom:
  - **RECENT** — newest 6 files (grid or list).
  - **STARRED** — starred files in list form.
  - **MY DRIVE** — files marked as Drive-backed (remote files + linked local files).
  - **ON THIS DEVICE** — local-only files that have not been backed up.
- 3-dot menu actions: Open, Edit, Rename, Star/Unstar, Delete.
- Tap = view mode, 3-dot Edit / FAB = edit mode.

### Recent tab additions

- A separate **MY DRIVE** sliver appears after the time buckets, listing every
  file marked as Drive-backed regardless of recency.

### Tile widgets

- `widgets/file_grid_card.dart` and `widgets/file_list_tile.dart` show a
  type-coloured `NeoTag` (DOC / SHEET / SLIDE) along with the modified date.

---

## 7. Settings & profile

### Settings (`screens/settings/settings_screen.dart`)

- Theme mode (light / dark / system) and accent color swatches.
- Account row links to the Profile screen.
- **Sign out** clears the Google cache + Firebase session.

### Profile (`screens/settings/profile_screen.dart`)

- Live header with avatar (`photoUrl` if Google, otherwise initial),
  display name, email, and **GOOGLE/EMAIL** + **VERIFIED/UNVERIFIED** badges.
- Three stat cards backed by `filesProvider` for Docs, Sheets, Slides — they
  show a spinner while loading and refresh on pull-to-refresh.
- For email-only accounts, a **CONNECT GOOGLE DRIVE** card lets the user
  attach a Google account in place; on success every `filesProvider` is
  invalidated so the new Drive content shows up immediately.

---

## 8. Shared widgets

| Widget                           | Purpose                                             |
| -------------------------------- | --------------------------------------------------- |
| `NeoCard`                        | Bordered surface with offset shadow + tap state     |
| `NeoButton`                      | Brutalist button with `primary/secondary/accent/danger` variants |
| `NeoTextField`                   | Squared bordered text input                         |
| `NeoAppBar`                      | Editor-style top bar                                |
| `NeoFloatingNav`                 | 4-tab pill nav with sliding indicator               |
| `NeoTag`                         | Pill-shaped badge (DOC / SHEET / SLIDE)             |
| `NeoContextMenu` / `showNeoContextMenu` | Modal sheet of menu items                    |
| `LoadingBrute`                   | Branded loading state                               |

---

## 9. Persistence summary

| Data            | Where                                                          |
| --------------- | -------------------------------------------------------------- |
| Quill drafts    | `<doc dir>/DockHub/Docs/<id>.quill.json` + meta                |
| Sheets          | `<doc dir>/DockHub/Sheets/<id>.json`                           |
| Slides          | `<doc dir>/DockHub/Slides/<id>.json`                           |
| User preferences| `shared_preferences`                                           |
| Google token    | `flutter_secure_storage` key `google_access_token`             |
| User document   | Firestore `users/{uid}` (created during email registration)    |

Every editor autosaves while the user types — there is **no Done button**.
The header shows a `Saving…` ↔ `Saved ✓` indicator instead.

---

## 10. Mock data shipped with the app

- `providers/sheets_provider.dart` ships **Budget 2024** and **Inventory**
  sample sheets so the Sheets editor is never empty.
- `providers/slides_provider.dart` ships a 5-slide **Product Pitch** deck.
- Seed data is loaded only the first time `getOrCreate(id)` is called for a
  blank ID; persisted edits override on next launch.

---

## 11. Phase 3.1 quick verify checklist

- [x] Recent tab default with type badges and TODAY / EARLIER sections.
- [x] 4-tab floating nav with smooth indicator and per-tab icon.
- [x] Tap a file = view mode; long-press / 3-dot menu offers Edit.
- [x] Sheets editor renders mock data, supports formulas + cell formatting.
- [x] Slides editor renders mock data, supports drag, inline text edit,
  shape/text colors, present mode, theme presets.
- [x] Docs editor exposes a clean view mode with toolbar hidden.
- [x] Email/password registration triggers a verification email and gates
  the rest of the app until the address is confirmed.
- [x] Drive 401s no longer crash the UI — auto-refresh, then fall back to
  local files; user is offered a *Connect Google* CTA.
- [x] Profile screen reflects realtime file counts + Google connection state.
