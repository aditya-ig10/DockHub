You are building "DockHub" — a Flutter app that combines Google Docs, Sheets, and Slides 
into one neo-brutalist themed app. This is PHASE 1: Frontend only. No Firebase, no backend. 
Use hardcoded/mock data where auth or API data is needed.

═══════════════════════════════════════
APP IDENTITY
═══════════════════════════════════════
App name: DockHub
Theme: Neo-Brutalism
Fonts: Bebas Neue (headings/display), Space Mono (body/labels)
Colors (Light):
  - Background: #FFFBF0 (off-white)
  - Primary: #000000 (black)
  - Accent: #FFE500 (hard yellow)
  - Surface: #FFFFFF
  - Border: #000000 (2-4px hard borders)
  - Shadow: #000000 (hard offset box shadows, no blur)
  - Error: #FF3333

Colors (Dark):
  - Background: #0A0A0A
  - Primary: #FFFFFF
  - Accent: #FFE500
  - Surface: #1A1A1A
  - Border: #FFFFFF
  - Shadow: #FFE500 (yellow shadows in dark mode)
  - Error: #FF5555

Neo-Brutalism rules:
  - All cards/buttons: solid border 2-3px, hard offset shadow (4px 4px 0px)
  - No border-radius EXCEPT 0px or max 4px
  - Bold chunky UI, thick strokes
  - High contrast, raw aesthetic
  - Hover/press states: shadow collapses (translate 4px 4px)

═══════════════════════════════════════
FLUTTER SETUP
═══════════════════════════════════════
Run these commands first:
  flutter create dockhub --org com.dockhub --platforms android,ios
  cd dockhub

Add these dependencies to pubspec.yaml:
  go_router: ^14.0.0
  flutter_riverpod: ^2.5.0
  riverpod_annotation: ^2.3.0
  webview_flutter: ^4.7.0
  google_fonts: ^6.2.1
  flutter_svg: ^2.0.10
  shared_preferences: ^2.2.3
  flutter_animate: ^4.5.0
  lottie: ^3.1.0
  cached_network_image: ^3.3.1
  shimmer: ^3.0.0
  gap: ^3.0.1
  icons_launcher: ^2.1.7

dev_dependencies:
  build_runner: ^2.4.9
  riverpod_generator: ^2.4.0

═══════════════════════════════════════
FILE STRUCTURE TO CREATE
═══════════════════════════════════════
lib/
├── main.dart
├── config/
│   ├── routes.dart
│   ├── theme.dart          ← full light+dark neo-brutalist ThemeData
│   └── constants.dart
├── models/
│   ├── app_user.dart
│   ├── drive_file.dart
│   └── app_type.dart       ← enum: docs, sheets, slides
├── providers/
│   ├── theme_provider.dart ← toggles light/dark, persists to shared_prefs
│   └── mock_data_provider.dart ← fake files, fake user
├── widgets/
│   ├── neo_card.dart
│   ├── neo_button.dart
│   ├── neo_text_field.dart
│   ├── neo_bottom_nav.dart
│   ├── neo_app_bar.dart
│   ├── file_list_tile.dart
│   ├── file_grid_card.dart
│   └── loading_brute.dart
└── screens/
    ├── auth/
    │   ├── splash_screen.dart
    │   ├── onboarding_screen.dart
    │   ├── login_screen.dart
    │   ├── register_screen.dart
    │   └── forgot_password_screen.dart
    ├── home/
    │   ├── home_screen.dart       ← shell with bottom nav
    │   └── search_screen.dart
    ├── docs/
    │   ├── docs_home_tab.dart
    │   ├── docs_editor_screen.dart
    │   └── docs_template_picker_screen.dart
    ├── sheets/
    │   ├── sheets_home_tab.dart
    │   ├── sheets_editor_screen.dart
    │   └── sheets_template_picker_screen.dart
    ├── slides/
    │   ├── slides_home_tab.dart
    │   ├── slides_editor_screen.dart
    │   └── slides_template_picker_screen.dart
    └── settings/
        ├── settings_screen.dart
        ├── profile_screen.dart
        └── about_screen.dart

═══════════════════════════════════════
SCREEN SPECS
═══════════════════════════════════════

── SPLASH SCREEN ──
- Full screen background: Accent yellow (#FFE500)
- Center: "DOCKHUB" in Bebas Neue, 72px, black, letter-spacing 8px
- Subtitle: "DOCS · SHEETS · SLIDES" in Space Mono, 12px
- Hard black border box around logo text (neo-brutalist frame)
- Animate: logo slams in from top (flutter_animate), then after 2.5s navigate to onboarding 
  (if first launch) or login (if returning)
- Use shared_prefs key "onboarding_done" to decide

── ONBOARDING SCREEN ──
- 3 pages, PageView
- Each page: full-screen, alternating bg colors: #FFE500 / #000000 / #FFFBF0
- Page 1: Title "ONE APP." Sub "Google Docs, Sheets & Slides unified."
- Page 2: Title "NEO BRUTAL." Sub "Bold UI. Zero clutter. Pure productivity."
- Page 3: Title "LET'S GO." Sub "Sign in with Google or email."
- Bottom: chunky page dots (squares not circles), "NEXT" neo button, skip link
- Last page: "GET STARTED" button → LoginScreen
- Font: Bebas Neue for titles (huge, 64px), Space Mono for subtitles
- Hard geometric illustrations (SVG rectangles/shapes, no images)

── LOGIN SCREEN ──
- Top: "DOCKHUB" wordmark small, back to splash vibe
- Big heading: "SIGN IN." (Bebas Neue 56px)
- NeoTextField: Email
- NeoTextField: Password (obscure, toggle visibility)
- "SIGN IN" NeoButton (full width, black bg, yellow text)
- Divider: "── OR ──" in Space Mono
- "CONTINUE WITH GOOGLE" NeoButton (white bg, black border, Google logo SVG inline)
- Links: "Forgot Password?" and "Create Account"
- Bottom padding for keyboard
- Form validation: show inline errors below fields in red

── REGISTER SCREEN ──
- Heading: "JOIN UP." (Bebas Neue 56px)
- Fields: Full Name, Email, Password, Confirm Password
- "CREATE ACCOUNT" NeoButton
- "── OR ──" divider
- "SIGN UP WITH GOOGLE" NeoButton
- "Already have account? Sign In" link
- Password strength indicator: 4 block segments, fills with yellow as strength increases

── FORGOT PASSWORD SCREEN ──
- Heading: "RESET IT."
- Single email field
- "SEND RESET LINK" NeoButton
- Success state: replace form with confirmation message block (bordered box)

── HOME SCREEN (Shell) ──
- Custom NeoBottomNav: 3 tabs: DOCS / SHEETS / SLIDES
  - Active tab: yellow background square indicator
  - Icons + label in Space Mono caps
  - Hard top border on nav bar
- FAB: "+" button, square shape, yellow bg, black border, hard shadow
  - On tap: bottom sheet with 3 options: New Doc / New Sheet / New Slide
- Top bar: "DOCKHUB" left, search icon + avatar right
- Each tab renders its respective HomeTab widget

── DOCS HOME TAB ──
- Section header: "RECENT" (Space Mono, bold, with horizontal rule line)
- Toggle: list/grid view (square toggle buttons)
- Grid view: 2 cols, FileGridCard with doc thumbnail placeholder, filename, date
- List view: FileListTile with doc icon (blue), filename, modified date, 3-dot menu
- Mock data: 6-8 fake document files
- "STARRED" section below recent
- Pull to refresh (mock)
- Empty state: brutalist empty box with "NO DOCS YET." text

── SHEETS HOME TAB ── (same structure as Docs, green accent for sheets icon)

── SLIDES HOME TAB ── (same structure as Docs, yellow accent for slides icon)

── DOCS/SHEETS/SLIDES EDITOR SCREEN ──
- AppBar: filename (editable inline), back button, share icon, 3-dot menu
- Body: WebView loading the respective Google URL:
    Docs:   https://docs.google.com/document/d/MOCK_ID/edit
    Sheets: https://docs.google.com/spreadsheets/d/MOCK_ID/edit  
    Slides: https://docs.google.com/presentation/d/MOCK_ID/edit
- Loading state: NeoLoader (block pulse animation)
- Note: In Phase 1, WebView loads URL but auth not injected yet (Phase 2)
- Bottom bar: word count / zoom / last saved (mock values)

── TEMPLATE PICKER SCREEN ──
- Header: "TEMPLATES" Bebas Neue 48px
- Grid of template cards (mock): Blank, Resume, Budget, Proposal, etc.
- Each card: NeoCard with template name + category tag
- "USE TEMPLATE" button on each card

── SEARCH SCREEN ──
- Full screen overlay
- NeoTextField autofocused at top with X to close
- Filter chips (square): ALL / DOCS / SHEETS / SLIDES
- Results list: FileListTile items from mock data
- Recent searches (Space Mono, small)

── SETTINGS SCREEN ──
- Header: "SETTINGS" Bebas Neue 48px
- Sections with hard bordered group boxes:
  APPEARANCE:
    - Theme toggle: LIGHT / DARK / SYSTEM (3 square toggle buttons)
    - This must update app theme live via ThemeProvider
  ACCOUNT:
    - Profile tile (avatar, name, email)
    - "MANAGE ACCOUNT" button
    - "SIGN OUT" button (red border)
  APP:
    - App version
    - "ABOUT DOCKHUB" tile
    - "SEND FEEDBACK" tile

── PROFILE SCREEN ──
- Large avatar at top (circle with hard square border)
- Name: Bebas Neue 40px
- Email: Space Mono
- Stats row: X Docs / X Sheets / X Slides (mock numbers in bordered boxes)
- "EDIT PROFILE" NeoButton

── ABOUT SCREEN ──
- "DOCKHUB" large wordmark
- Version, build number
- "Built with Flutter" badge
- Open source licenses button

═══════════════════════════════════════
THEMING REQUIREMENTS
═══════════════════════════════════════
In lib/config/theme.dart create:

class AppTheme {
  static ThemeData light() — full ThemeData
  static ThemeData dark()  — full ThemeData
}

Both themes must configure:
- colorScheme (seed or manual)
- textTheme: all styles using Google Fonts (Bebas Neue + Space Mono)
- appBarTheme: no elevation, hard border bottom
- cardTheme: no elevation, hard border
- elevatedButtonTheme: square, hard shadow, no rounded corners
- inputDecorationTheme: hard border, no rounded, focus = yellow border
- bottomNavigationBarTheme: hard top border
- scaffoldBackgroundColor

In lib/providers/theme_provider.dart:
  - StateNotifier for ThemeMode (light/dark/system)
  - Persists to SharedPreferences key "theme_mode"

In main.dart:
  - Wrap with ProviderScope
  - MaterialApp.router with GoRouter
  - Listen to ThemeProvider for themeMode

═══════════════════════════════════════
ROUTING (go_router)
═══════════════════════════════════════
/splash
/onboarding
/login
/register
/forgot-password
/home  ← ShellRoute with bottom nav
  /home/docs
  /home/sheets
  /home/slides
/editor/:type/:fileId
/templates/:type
/search
/settings
/settings/profile
/settings/about

═══════════════════════════════════════
WIDGETS SPECS
═══════════════════════════════════════
NeoCard:
  - Container with border: Border.all(2px, black/white)
  - BoxShadow: offset 4px 4px, color black/yellow, blurRadius 0
  - borderRadius: BorderRadius.zero
  - onTap: AnimatedContainer collapses shadow to 2px 2px

NeoButton:
  - Same shadow treatment
  - onPressed animation: translate 4,4 + shadow collapse
  - variants: primary (black bg yellow text), secondary (white bg black text), danger (white bg red border+text)

NeoTextField:
  - InputDecoration with hard OutlineInputBorder (2px)
  - focusedBorder: 3px yellow (light) / white (dark)
  - No border radius
  - Space Mono font for input text

NeoBottomNav:
  - Custom painted widget
  - Hard top border 2px
  - Selected item: yellow square behind icon+label
  - Unselected: transparent

═══════════════════════════════════════
MOCK DATA
═══════════════════════════════════════
Create lib/providers/mock_data_provider.dart with:
- MockUser: { name: "Alex Doe", email: "alex@dockhub.app", photoUrl: null }
- MockDocs: 6 DriveFile objects with fake ids, names like "Q3 Report", "Meeting Notes"
- MockSheets: 6 DriveFile objects like "Budget 2024", "Inventory Tracker"
- MockSlides: 6 DriveFile objects like "Product Pitch", "Team Update"

═══════════════════════════════════════
FINAL CHECKLIST BEFORE DONE
═══════════════════════════════════════
□ flutter pub get runs clean
□ flutter analyze returns no errors
□ App launches on android emulator
□ All screens navigable
□ Light/dark theme toggle works live
□ Bottom nav switches tabs
□ WebView loads in editor screens
□ NeoCard press animation works
□ Onboarding → Login → Home flow works
□ Settings theme toggle persists after hot restart