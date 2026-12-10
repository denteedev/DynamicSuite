# DynamicMarker Changelog
*Author: Dentee-Frostmourne  |  Release: v2.13.3 (10/12/2026 - Retail 12.1.5 / 12.1.7 | Interface 120105, 120107)*

---

## DynamicMarker v2.13.3 (10/12/2026)

### Improved
* **Version & Coexistence Lockstep Parity (`10/12/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to lockstep `v2.13.3` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.13.2 (09/12/2026)

### Fixed
* **Secret Action-Bar Cooldown `EditMacro` Deferral (`09/12/2026`):** Added `CanSafelyEditMacroNow()` checks (guarding combat lockdown, active boss encounters, `C_Secrets.ShouldActionCooldownsBeSecret`, and secret action slot cooldown, charge cooldown, and loss-of-control cooldown values across slots `1..180`), skipped unchanged macro writes on talent and spec refreshes, and added bounded deferred macro retries after combat and encounters so `[DynamicMark]` and `[DynamicKick]` updates never trigger tainted `ActionButton*Cooldown:SetCooldown()` errors while still committing cleanly once safe.

### Improved
* **Version & Coexistence Lockstep Parity (`09/12/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to lockstep `v2.13.2` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.13.1 (09/12/2026)

### Improved
* **Version & Coexistence Lockstep Parity (`09/12/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to lockstep `v2.13.1` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.13.0 (09/12/2026)

### Fixed
* **Zero Phantom Scrollbars on Dropdowns & Modals (`09/12/2026`):** Fixed dropdown popovers and standalone Profiles/Changelog scroll panels showing a stray scrollbar on initial open when content fits without overflowing by calculating overflow deterministically (`totalH > viewH + 2`), explicitly hiding both track and thumb when `viewH <= 1` or `maxScroll <= 2`, calling `UpdateScrollChildRect()`, and scheduling a deferred frame-0 scrollbar refresh after show.
* **Live Preview Per-Tab Auto-Dismissal & Zone Pill Polish (`08/12/2026`):** Added per-tab relevance guards and workspace hide cleanup so Focus Icons and World Flares previews automatically close and reset their toggle button labels whenever you leave their owning tab or close the window, widened the Focus Icons preview zone simulation buttons so **Dungeons** renders in full without ellipsis truncation, and fixed **PvP** button casing.
* **1:1 Focus Icons & World Flares Live Previews & Auto-Hide Hygiene (`08/12/2026`):** Upgraded the top-anchored Focus Icons and World Flares previews to honour live horizontal/vertical orientation, border style (`Accent`, `Dark`, or `None`), custom icon/flare order, scale, opacity, and zone simulation, and automatically hide active previews on sub-tab switches, HUD Edit Mode entry, window close, or combat.
* **2-Way `Back to Settings` Jump & Highlight Pulse (`08/12/2026`):** Updated the standalone HUD Edit inspector's **Back to Settings** button with dynamic destination tooltips (`Return to Focus Icons settings` / `Return to World Flares settings`) that exit HUD Edit Mode, jump straight to Tab 1 or Tab 2, and pulse-highlight the corresponding HUD section in the Live Suite Accent.
* **Smooth `Hub Window Scale` Slider Drag (`08/12/2026`):** Deferred `SetScale()` until mouse release (`OnMouseUp`) while dragging the standalone Theme modal's **Hub Window Scale** slider so the thumb and percentage readout glide smoothly without mid-drag oscillation, while mousewheel stepping still applies immediately.
* **Auto-Hide Focus Icons by Zone 2-Row Layout (`08/12/2026`):** Converted the **Auto-Hide Focus Icons by Zone** sub-card into a clean 2-row layout with full-width title and description across the top row and all five zone checkbox pills (`Open World`, `Dungeons`, `Raids`, `PvP`, and `Delves`) arranged evenly on a full-width row underneath with zero overlap or label truncation at both `800x520` and `980x680`.
* **Uniform 4px Scrollbar Hover & Smooth Drag (`08/12/2026`):** Standardised hover-state tracking across all settings pages, dropdown menus, and changelog scrollbars so thumbs reliably highlight in the Live Suite Accent on mouseover and return to muted slate on leave, and added a matching 4px interactive scrollbar with smooth relative thumb drag to the standalone Profiles modal.

### Improved
* **Standardised Obsidian Header Status Bar (`09/12/2026`):** Standardised the header telemetry readout across standalone and integrated views to a crisp 3-stat Obsidian format (**Focus Icon | World Flares | Chat: On/Off**) with muted slate separators, semantic Emerald/Crimson status colours, secret-value guards, and clean single-line fit down to `800px` width.
* **Surface Palette & Embedded Panel Parity (`08/12/2026`):** Normalised all standalone `SURFACE_THEMES` presets (including **Pitch OLED**) to expose both numeric `[1..4]` and named `r, g, b, a` channels across `bg`, `panel`, `header`, `rail`, `card`, `cell`, `bevel`, and `border`, and added `BuildEmbeddedPanel` to the standalone shell's embedded renderer lookup.
* **Quick Guide Copy Polish (`08/12/2026`):** Updated the standalone `?` Quick Guide modal summary and first tip to note per-zone Focus Icon visibility alongside `[DynamicMark]` and `[DynamicKick]` macros.
* **Slim Sidebar Button Polish (`07/12/2026`):** Shortened the sidebar HUD button label to **HUD Edit** and widened the bottom **Changelog** and **Support** buttons inside the standalone sidebar so all labels display cleanly without ellipsis truncation.
* **Zone-Based Focus Icons & Top-Anchored 1:1 Live Previews (`06/12/2026`):** Added **Show Focus Icons by Zone** options (`Open World`, `Dungeons`, `Raids`, `PvP`, and `Delves` -- hiding Focus Icons in raids by default while keeping Dungeons and Delves active) alongside true-scale **Preview Bar Above Window** and **Preview Flares Above Window** controls with live zone testing.
* **Pitch OLED Theme, Readability, World-Peek & Standalone Parity (`06/12/2026`):** Added the **Pitch OLED** surface option, **Readability (+1pt)** larger text option, subtle window transparency while dragging scale and opacity sliders (**Slider World-Peek**), contextual **`?`** help badges, and consistent dark scrollbars, switch hovers, and collapsed `Customise` drawers matching the latest theme modal and slim footer layout.

---

## DynamicMarker v2.12.0 (06/12/2026)

### Added
* **Rolling 5-Slot Automatic Profile Backups (`06/12/2026`):** Upgraded the single-slot `!DS1!` import rollback into a rolling 5-snapshot Automatic Profile Backups history (`DD/MM/YYYY HH:MM` timestamps, non-destructive migration of existing backups, dedicated status messages inside the Backups section, clean version-upgrade version stamping, safe `Pre-Restore` undo, and combat-lockdown protection) captured automatically before major/minor version upgrades, `!DS1!` imports, `Reset Defaults`, and restores, plus a manual **Save Backup Now** button inside the Profiles window.

### Improved
* **Version & Coexistence Lockstep Parity (`06/12/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.12.0` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.11.6 (29/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity (`29/11/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.11.6` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.11.5 (29/11/2026)

### Fixed
* **Hidden Settings Workspace Background Refreshes (`29/11/2026`):** Updated the settings workspace reflow and action-bar/macro refresh guards to check actual on-screen visibility (`IsVisible()`) rather than `IsShown()`, preventing hidden settings panels from running full refreshes in the background after the window is closed.

### Improved
* **Version & Coexistence Lockstep Parity (`29/11/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.11.5` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.11.4 (29/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity (`29/11/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.11.4` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.11.3 (29/11/2026)

### Fixed
* **Shift + Left-Drag Bar Position Reload Persistence (`28/11/2026`):** Fixed the Focus Icons and World Flare bars reverting or snapping back after reloading when moved directly in-world with **Shift + Left-Drag**; releasing the mouse button now commits the exact dropped coordinates without a trailing drag-stop re-running snap calculations, mirrors coordinates cleanly across all bar position tables, and skips premature screen clamping while the interface is still loading.

### Improved
* **Version & Coexistence Lockstep Parity (`29/11/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.11.3` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.11.2 (26/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity (`26/11/2026`):** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.11.2` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.11.1 (26/11/2026)

### Fixed
* **Patch 12.1.7 Combat-Lockdown, Keybind Capture & Secret-Value Hardening (`26/11/2026`):** Added automatic combat abort and safe keyboard cleanup for active keybind capture and open modals (deferring keyboard release cleanly until combat ends when combat begins mid-capture); blocked Right-Click keybind clearing during combat with a plain-English notice; refreshed standalone Profile Import & Export `Apply` and `Undo` button states cleanly across combat transitions; guarded direct Shift-Drag finish calls; ensured secure World Flare buttons initialise before deferred syncs after a combat `/reload`; added a clear notice when `Reset Defaults` defers HUD and keybind syncs during combat; and hardened focus mark chat announcements and readable text helpers against Patch 12.1.7 secret values.

---

## DynamicMarker v2.11.0 (25/11/2026)

### Fixed
* **Bottom-Edge Shift-Drag Vertical Jump Fix (`25/11/2026`):** Fixed a Lua 5.1 multi-return truncation (`bar.GetCenter and bar:GetCenter()` discarding the vertical `Y` return value) in direct Shift-Drag and Edit Mode start paths that caused Focus Icons and World Flare bars parked at the bottom (or any) screen edge to jump to the vertical middle of the screen on mouse-down, and kept native `SetClampedToScreen(false)` disabled during active drag ticks so scaled bars (`60%`, `100%`, and `150%`) track smoothly with zero initial jump.

### Added
* **Automatic Pet Battle Auto-Hide (`25/11/2026`):** Added Pet Battle detection (`C_PetBattles.IsInBattle`) and `PET_BATTLE_OPENING_START` / `PET_BATTLE_OVER` / `PET_BATTLE_CLOSE` event handling (with `[petbattle] hide` state-driver coverage and combat-lockdown deferral) so both the **Focus Icons** and **World Flare Bar** automatically hide during Pet Battles (cleanly aborting active drags, alignment guides, and HUD Edit Mode and staying hidden across mid-battle `/reload`) and restore their configured `Always`, `Group`, or `Off` visibility when the Pet Battle ends.
* **Direct In-World Shift-Drag, Magnetic Snapping, Live Guides & `?` Quick Guide (`25/11/2026`):** Upgraded out-of-combat **Shift + Left-Drag** repositioning across both the **Focus Icons** and **World Flare Bar** to a scale-aware cursor `OnUpdate` loop with magnetic screen-edge/centre (`11 px`) and bar-to-bar (`9 px`) snapping, live Suite Accent alignment guide lines (`_G.DynamicSuiteSnapGuideOverlay`), temporary `Alt`-to-bypass fine-tuning (while `/dm hud` keeps `Shift` bypass intact), mandatory post-snap `0 px` screen clamping on every drag tick and drop, live Suite Accent hover and drag borders, `shift-type1/2 = "none"` secure button protection, automatic guide and drag cleanup on mouse release, hide, `Esc` (`ToggleGameMenu`), and `PLAYER_REGEN_DISABLED`, **Right-Click** on empty bar space or **Shift + Right-Click** on any icon/flare to open HUD Edit Mode (`/dm hud` standalone or `/ds hud` in Suite), uniform tooltip hints (`Alt` fine-tuning), a single-line Shift-Drag/snap tip inside the standalone inspector, and a `?` Quick Guide button and modal in standalone **DynamicMarker**.
* **Profile Import & Export (`!DS1!`) & Cross-Mode Sharing (`25/11/2026`):** Added a standalone Profile Import & Export modal (`Import & Export` in the Left Rail and Theme & Font Studio, plus `/dm export`, `/dm import`, and `/dm profiles`, while preserving `/dm migrate` and `/dm import focusmarker` for legacy migration) powered by native `C_EncodingUtil` (`!DS1!` CBOR, Zlib, and Base64), with optional HUD Bar Positions and Theme & Font toggles, live Import Preview, `Replace Selected` (default) vs `Merge` modes, persistent 1-slot `Undo Last Import` rollback across `/reload`, combat-lockdown blocking, strict secret-value and schema validation, and bidirectional compatibility with full `DynamicSuite` profile strings.

---

## DynamicMarker v2.10.3 (25/11/2026)

### Improved
* **Standalone Shell, Resize Grip & `800x520` Layout Clamping (`25/11/2026`):** Expanded standalone resize bounds to `760x480` through `1280x860`, added live Suite Accent outer border and corner resize grip hover highlighting with Right-Click size reset, added footer Scale and Opacity tooltips, compacted narrow header status readouts, reflowed section headers, descriptions, flare cycle controls, macro cards, and conflict banners cleanly for `800x520`, and added `Move or Resize` tips (`Use /dm hud or /ds hud`) to Focus Icon and World Flare bar tooltips in plain Australian English.
* **Patch 12.1.7 Combat & Secret-Value Hardening (`25/11/2026`):** Deferred Focus Icon Bar and World Flare Bar secure setup safely out of combat, guarded keybind capture during combat lockdown, protected macro, spell, specialisation, and character lookups with secret-value and error-safe checks, and standardised plain Australian English labels across UI modals and banners.

---

## DynamicMarker v2.10.2 (25/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.10.2` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.10.1 (25/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.10.1` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.10.0 (25/11/2026)

### Fixed
* **Live Suite Accent Sync Fallback:** Updated the shared accent lookup path so standalone and integrated overlays always resolve the live Suite Accent cleanly before falling back to local profile presets.

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.10.0` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.9.1 (24/11/2026)

### Fixed
* **HUD Edit Mode Toggle Fix:** Fixed an internal reference issue so toggling HUD Edit Mode resolves cleanly every time.

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and coexistence checks to `v2.9.1` for Retail 12.1.5 / 12.1.7 (`Interface 120105, 120107`).

---

## DynamicMarker v2.9.0 (24/11/2026)

### Changed
* **Patch 12.1.7 Dual-Interface & Secret-Safe Hardening:** Added dual-interface `120105, 120107` support in `DynamicMarker.toc`, wrapped `UnitGUID`, `UnitName`, `UnitClass`, and specialisation reads in `pcall` + secret-value guards for unspecialised or story-mode characters, and updated the standalone coexistence version fallback to `2.9.0`.

### Fixed
* **First-Open Blank Workspace & Conflict Banner Overlap:** Hoisted forward-referenced `DisableTexturePixelSnap` and `SafeReadableString` local helpers so workspace construction never hits a nil global error on first load, hid the inline conflict banner on creation so it never overlaps the 3-tab bar, and ensured Tab 1 (`Focus Icons`) opens with its active tab highlight and all cards visible alongside `UpdateScrollChildRect` and deferred reflow on `OnShow` / `OnSizeChanged`.

---

## DynamicMarker v2.8.2 (24/11/2026)

### Improved
* **Standardised `12x12` Live Accent Dropdown Chevrons:** Updated dropdown trigger chevrons (and the standalone HUD Edit selector) to `12x12` px with pixel-snap disabled, live Suite Accent tinting (`0.90` closed, `1.0` hover & open), and 4x-supersampled anti-aliased chevron icons.
* **EllesmereUI Quickdraw Conflict Parity:** Added `EllesmereUIQuickdraw` / `EllesmereUI_Quickdraw` to standalone DynamicMarker's conflict scanner.

---

## DynamicMarker v2.8.1 (22/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.8.1` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.8.0 (22/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.8.0` for Retail 12.1.5 (Interface 120105, Midnight Season 2).
* **True-4px Sleek Precision Sliders & Standalone Footer Parity:** Moved the `1px` track hairline strictly outside the `4px` `#090A0D` track in `DM:CreateSliderControl` so active Suite Accent fill bars render at a full `4px` thickness, and added matching outer `1px` hairlines and live Suite Accent hover/drag blade thumb highlights to the standalone `Scale` and `Opacity` footer sliders.

---

## DynamicMarker v2.7.1 (21/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.7.1` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.7.0 (21/11/2026)

### Improved
* **Live Suite Accent Consistency & Clean Header Anchoring:** Updated standalone DynamicMarker `Edit HUD` buttons, the HUD Edit Mode Inspector `[Apply All]` button, and conflict reload modals to follow the live Suite Accent colour rather than legacy orange accents, and anchored the Focus and World Flare section titles cleanly beside their `Edit HUD` buttons so headers never collide when resizing the window.

---

## DynamicMarker v2.6.9 (21/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.9` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.8 (21/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.8` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.7 (21/11/2026)

### Improved
* **Live Suite Accent Resize Grip & Lockstep Parity:** Updated standalone DynamicMarker's bottom-right resize grip hover highlight to track the active Suite Accent colour and synchronised standalone metadata and version-aware coexistence checks to `v2.6.7` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.6 (21/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.6` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.5 (20/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.5` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.4 (20/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.4` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.3 (20/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.3` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.2 (20/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.2` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.1 (20/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.1` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.6.0 (20/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.6.0` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.5.0 (19/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.5.0` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.4.0 (18/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.4.0` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.3.2 (18/11/2026)

### Added & Improved
* **Proactive `DecorVendor` `/tm` Taint Quarantine & Obsidian Modal:** Promoted `DecorVendor` (`Decor Vendor`) to a Tier-1 `HARD` conflict across Guided Setup and the Conflict Banner, and added a custom Midnight Pitch Black (`#06070A`-`#090A0D`) Obsidian modal (`Raid Marker Blocked by Addon Conflict`, safely deferred until out of combat) whenever `DecorVendor` is active on login/reload or whenever World of Warcraft blocks `SetRaidTarget()` / `SetRaidTargetIcon()`. Includes a 1-click `Disable <Addon> (Set to Never)` action, a session-throttled `Dismiss` button, and clear plain-English instructions to completely Exit & Restart World of Warcraft (`/reload` alone does not clear Blizzard's raid-marker lockout).
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.3.2` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.3.1 (18/11/2026)

### Fixed & Improved
* **Runtime `/tm` Taint Listener & `DecorVendor` Compatibility Guard:** Registered `ADDON_ACTION_FORBIDDEN` for `SetRaidTarget` calls in both bundled and standalone modes to print a 30-second per-addon rate-limited plain-English chat alert whenever a third-party addon (such as `DecorVendor`) taints Blizzard's `/tm` slash command, naming the offending addon and instructing you to disable it and completely exit and restart the game client (`/reload` alone will not clear Blizzard's raid-marker lockout). Registered `DecorVendor` (`Decor Vendor`) in `DynamicMarker`'s conflict registries (`CONFLICT_ADDONS` and `ADVISORY_CONFLICT_ADDONS`) and added a Midnight Pitch Black advisory banner and Guided Setup check with 1-click `Disable DecorVendor` and persistent `Dismiss` buttons.
* **`[DynamicMark]` Macro Setup Troubleshooting Note:** Updated the `Macro Setup` troubleshooting note beneath the preview box to cover addons hooking chat or slash commands (such as `DecorVendor`) alongside Raid Leader/Assistant requirements and full game-client restart recovery if Blizzard locks out `SetRaidTarget()`.
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.3.1` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.3.0 (16/11/2026)

### Added
* **Runtime `/tm` Taint Listener & `DecorVendor` Compatibility Guard:** Registered `ADDON_ACTION_FORBIDDEN` for `SetRaidTarget()` / `SetRaidTarget` to print a 30-second per-addon rate-limited plain-English chat alert whenever a third-party addon (such as `DecorVendor`) taints Blizzard's `/tm` slash command, clarifying that the third-party addon caused the block rather than `DynamicMarker` and advising disabling it for group content or reloading UI. Added a distinct Midnight Pitch Black advisory banner and Guided Setup check for active `DecorVendor` with one-click `Disable DecorVendor` and persistent `Dismiss` buttons.

### Improved
* **`[DynamicMark]` Macro Template Streamlining & Raid Marker Troubleshooting Note:** Removed the redundant `/stopmacro [@focus,noexists]` line from generated `[DynamicMark]` macros (since `/tm` already gates on `@focus,exists` across all group scopes) and updated the `Macro Setup` troubleshooting note beneath the preview box to cover addons hooking chat or slash commands (such as `DecorVendor`) alongside Raid Leader/Assistant requirements and game-restart recovery for Blizzard's intermittent raid-marker lockout bug.
* **HUD Edit Mode `Apply All` Appearance Action:** Added a compact Dark-Obsidian (`#0B0D12`) / Blaze Orange (`#F97316`) `Apply All` button to Row 3 of `DynamicMarkerEditModeInspector` to copy the active bar's Opacity and Border Style across both Focus Icons and World Flare Bar in one click.
* **3-Way Interactive Obsidian Scrollbars & Popover Auto-Close Polish:** Upgraded all scrollbars across dropdown popovers, settings sub-tabs, and the Changelog viewer to support full 3-way interaction (Mousewheel scrolling, Left-Click & Drag on the scrollbar thumb with off-frame release guards and accent hover highlights, and Left-Click on the scrollbar track to jump to the cursor position), and ensured all dropdowns and HUD selector popovers close automatically when switching tabs, minimising, closing the window, or entering HUD Edit Mode.
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.3.0` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.2.1 (16/11/2026)

### Improved
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.2.1` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.2.0 (15/11/2026)

### Added
* **SharedMedia, AddOn & Blizzard Font Discovery in Theme Studio:** Added runtime scanning for `LibSharedMedia-3.0`, `DBM`, `WeakAuras`, and `ElvUI` fonts alongside Blizzard standard fonts and bundled Expressway fonts inside Theme & Font Studio. Grouped the `Font Family` selector under `Built-in Fonts`, `Blizzard`, and `SharedMedia / AddOns` section headers with scrolling, live search filtering, `pcall`-guarded per-font preview rendering, and safe automatic fallback if an external addon is disabled.

### Improved
* **Unbound-by-Default World Flare Keybinds & Guided Setup Assignment:** Removed hardcoded `F4` and `F5` default World Flare bindings so fresh installs and Resets leave both keys `"Unbound"` (`""`) without overriding existing Blizzard or action bar keybinds (while preserving any already-saved `DynamicMarkerDB` bindings). Added clean single-button `Cycle World Flare Keybind` and `Clear All Flares Keybind` capture controls (`"Unbound (Click to Bind)"` / `"[KEY] (Click Rebind)"`) in both Guided Setup and the World Flare Keys (`/dm flares`) tab, where Left-Click captures, `Escape` cancels without losing your existing binding, and `Right-Click` (or `Backspace`/`Delete` while capturing) clears to `"Unbound"`.
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.2.0` for Retail 12.1.5 (Interface 120105, Midnight Season 2).

---

## DynamicMarker v2.1.2 (15/11/2026)

### Fixed
* **Version & Coexistence Lockstep Parity:** Synchronised standalone DynamicMarker metadata and version-aware coexistence checks to `v2.1.2` for Retail 12.1.5 (Interface 120105).

---

## DynamicMarker v2.1.1 (15/11/2026)

### Added
* **3-Row `560x110` HUD Edit Appearance Bar (Row 3):** Upgraded standalone `DynamicMarkerEditModeInspector` into a compact `560x110` 3-row draggable inspector dock with live Row 3 controls: an `Opacity` slider (`20%-100%`, step `5%`) that previews opacity cleanly while keeping mover overlays sharp via `SetIgnoreParentAlpha(true)`, `Accent` | `Dark` | `None` Border Style pills synchronised 1:1 with Target Icon Bar and World Flare Bar sub-settings, and a `Horiz` | `Vert` Orientation toggle that flips layout direction and re-clamps to screen bounds immediately. Clicking `[Reset]` restores Position, Scale (`100%`), Opacity (`95%`), Border Style (`Accent`), and Orientation (`Horizontal`).

### Fixed
* **First-Click HUD Edit Dropdown & Mover Initialisation:** Closed the HUD selector dropdown cleanly when entering HUD Edit Mode so Row 2 and Row 3 controls are never covered on entry, promoted Target Icon Bar and World Flare Bar mover overlays (`editMover`) to `HIGH` frame strata (`FrameLevel + 50`) with `SetIgnoreParentAlpha(true)`, and ordered `SyncEditBarStates()` after bar refreshes in `SetEditMode` so shown movers appear reliably on the very first open.
* **Unified `14x14` Blaze Orange Resize Grip:** Updated the standalone window bottom-right corner resize handle (`BOTTOMRIGHT -4, 4`) to use the unified `#F97316` Blaze Orange hover highlight.

---

## DynamicMarker v2.1.0 (15/11/2026)

### Fixed
* **World Flare Hardware Keybinds:** Anchored the secure World Flare cycle and clear action buttons on-screen (`1x1`, zero alpha, non-mouse-blocking), removed the `"flare"` button-name override in `SecureHandlerWrapScript` so `"LeftButton"` dispatches `/wm [@cursor]` cleanly across key-down and key-up CVars, and ensured `/cwm all` clears all ground flares reliably in and out of combat.
* **Live Keybind Status Bar & Sub-Tab Label:** Rebinding, Escape/Right-Click clearing, or resetting Cycle/Clear flare keys now immediately updates the button labels, the `World Flare Keys (...)` tab label, and the top telemetry status readout without needing to switch tabs.

### Improved
* **Compact Draggable HUD Edit Dock & Off-Screen Fail-Safe:** Redesigned standalone HUD Edit Mode into a compact `560x74` 2-row draggable inspector with a HUD Selector Dropdown, non-truncated `Hidden` / `Shown` toggles, `Grid`, `Reset`, `Back to Suite`, X/Y steppers, `Center X` / `Center Y`, and a Scale slider (`60%-150%`), preserving at least `60px` on-screen when tucked near screen edges while keeping Target Icon and World Flare bars strictly inside screen edges.
* **Hidden-By-Default HUD Movers & Standardised `[Edit HUD]` Buttons:** Entering HUD Edit Mode (`/dm hud` or standalone sidebar) now hides `Off`/`Hidden` bars by default; selecting a hidden bar in the HUD dropdown or clicking a section's Obsidian/Blaze-Orange `Edit HUD` button temporarily previews that bar with a clear `HIDDEN (Click Shown to Enable)` badge.

---

## DynamicMarker v2.0.9 (15/11/2026)

### Fixed
* **World Flare Hardware Keybinds & Custom Sequence Order:** Fixed Cycle Ground Flare (`F4`) and Clear All Flares (`F5`) hardware keybinds so they fire reliably in and out of combat, walk your saved and enabled World Flare Cycle Sequence in exact custom order via `SecureHandlerWrapScript`, and update the floating World Flare Bar to match your custom sequence order and enabled flares.

---

## DynamicMarker v2.0.8 (15/11/2026)

### Fixed
* **Target Only Focus Macro Clear:** Updated the Target Only `[DynamicMark]` macro template to `/focus [@target,exists,nodead][]` so pressing it with a target sets focus and marks it, while pressing it with no target clears your existing focus target.

---

## DynamicMarker v2.0.7 (15/11/2026)

### Added
* **Inline Manual Macro Editor & Custom Icon Preservation:** In `Manual (Custom)` mode, Sub-Tab 3's `[DynamicMark]` preview becomes a dark-obsidian multi-line EditBox (255-character limit, live character counter, Escape to unfocus) so you can edit `[DynamicMark]` directly inside DynamicMarker and save immediately with `Step 1: Create / Update [DynamicMark]`. Updating an existing `[DynamicMark]` macro now preserves any custom in-game macro icon you assigned.

---

## DynamicMarker v2.0.6 (15/11/2026)

### Improved
* **Smart Sync & Surgical `/tm` Patching for `[DynamicMark]`:** Added 3-way sync handling for `Manual (Custom)` mode -- passive logins and reloads keep custom macros untouched, changing Focus Icon, Group Scope, or Clear Focus Modifier surgically patches only the `/tm` and `/clearfocus` lines (respecting WoW's 255-character macro limit), the Sub-Tab 3 preview displays your live `[DynamicMark]` body, and `Step 1: Create / Update [DynamicMark]` requires a 2-click confirmation before resetting custom lines.

---

## DynamicMarker v2.0.5 (15/11/2026)

### Added
* **Focus Target Mode for `[DynamicMark]`:** Added a **Focus Target Mode** segmented pill control (`Mouseover + Target`, `Target Only`, `Manual (Custom)`) in Sub-Tab 3 so you can restrict `[DynamicMark]` to current target only or preserve custom manual macro edits across logins and reloads.

---

## DynamicMarker v1.9.9 (14/11/2026)

### Fixed
* **Top & Bottom Screen-Edge Bar Drift:** Focus Icons and World Flare bars parked flush against the top edge, bottom edge, or corners now stay in their exact saved positions after reloading the UI at every bar scale (70%, 100%, and 130%).
* **Duplicate HUD Edit Windows:** Standalone DynamicMarker's extra HUD Edit popup no longer appears when DynamicSuite is active, while keeping standalone HUD Edit Mode intact when run solo.
* **Reset Bounds:** Resetting HUD positions (`/dm resethud` or from Options) now resets scale to 100%, restores horizontal layout, and keeps bars cleanly inside your screen bounds.
* **Automatic Standalone Handoff:** Running both DynamicSuite and standalone DynamicMarker together cleanly hands off control on launch to prevent duplicate bars or settings conflicts.

### Improved
* **Reliable Dark-Obsidian Coexistence Reload Prompt:** Replaced Blizzard's default popup with a matching dark-obsidian reload modal whenever DynamicSuite and standalone DynamicMarker were enabled together at launch.
* **Plain-English UI & Reset Prompt Polish:** Rewrote reset confirmation dialogs and tooltips in clear, jargon-free Australian English that fits cleanly without truncation.

---

## DynamicMarker v1.9.8 (14/11/2026)

### Improved
* **Release Channel Packaging:** Streamlined automated CurseForge release packaging for standalone DynamicMarker.

---

## DynamicMarker v1.9.7 (14/11/2026)

### Improved
* **Cross-Link Support Panel:** Updated Support links with direct CurseForge links for both standalone DynamicMarker and the full DynamicSuite bundle.

---

## DynamicMarker v1.9.6 (14/11/2026)

### Improved
* **Standalone Changelog Viewer:** Standalone DynamicMarker's Changelog modal now scrolls through full release notes with colour-coded badges.

---

## DynamicMarker v1.9.5 (14/11/2026)

### Added
* **Standalone Window Controls & Copyable Support Links:** Added Window Opacity (50%-100%), Scale (80%-120%), a Reload UI button, and click-to-copy support links to standalone DynamicMarker.
* **Marker Slash Aliases:** Added `/fm` and `/focusmarker` aliases alongside `/dm`, plus `/dm help` and bar lock toggling via `/dm lock`.

---

## DynamicMarker v1.9.4 (14/11/2026)

### Fixed
* **First-Open Options Launcher:** Opening standalone DynamicMarker from ESC > Options > AddOns now renders the full sidebar, workspace, and theme cleanly on the very first open.

---

## DynamicMarker v1.9.3 (14/11/2026)

### Fixed
* **Guided Setup Modal Layering:** Fixed underlying window controls bleeding through the Guided Setup modal in standalone DynamicMarker.
* **Standalone Theme & Sidebar Parity:** Added all 4 dark surface themes and matching sidebar card spacing.

---

## DynamicMarker v1.9.2 (13/11/2026)

### Added
* **HUD Edit Mode:** Added Target Icon Bar and World Flare Bar Edit Mode movers, magnetic snapping, mousewheel scaling (60%-150%), Shift+Right-Click per-bar reset, and combat/Escape exit protection (`/dm hud`).
* **One-Time FocusMarker Settings Import:** Automatically detects existing FocusMarker settings at launch and imports bar positions, scales, visibility rules, and icon/flare order without altering your original FocusMarker data.
* **Standalone Shell & Options Launcher:** Added ESC > Options > AddOns quick-launch card with Amber/Gold dark-obsidian styling, Guided Setup modal, changelog viewer, and support panel.

---

## DynamicMarker v1.9.0 (12/11/2026)

### Added
* **FocusMarker Snapshot & Re-Import Commands:** Added `/dm import` and `/dm import status` so you can re-import captured FocusMarker settings anytime out of combat, even after FocusMarker is disabled.

---

## DynamicMarker v1.3.0 (11/11/2026)

### Added
* **Modifier-Free `[DynamicMark]` & Multi-Spec `[DynamicKick]`:** 1-click focus and raid marking plus automatic interrupt spell detection for every class and specialisation across all 13 classes.
* **Floating Icon & World Flare Bars:** Interactive Raid Target Icon bar and cursor-placed World Flare bar with customisable order, orientation, and visibility rules.
