# DynamicSuite -- CurseForge Storefront Copy

> **Target Game Version:** World of Warcraft Retail Midnight 12.1.5 / 12.1.7 (Interface 120105, 120107)  
> **CurseForge Project ID:** 1804382  
> **Author:** Dentee-Frostmourne  
> **CurseForge Project Page:** https://www.curseforge.com/wow/addons/dynamicsuite

---

## CurseForge Project Description (Copy & Paste Markdown)

```markdown
# DynamicSuite -- 13-Module QoL, Utility & Performance Hub

**Target Client:** World of Warcraft Retail Midnight 12.1.5 / 12.1.7 (Interface 120105, 120107) | **Author:** Dentee-Frostmourne

**DynamicSuite** (`/ds`, `/dynamicsuite`) is a lightweight all-in-one Quality-of-Life, Mythic+, Raid, talent loadouts, cursor overlays, inventory, mailbox, Great Vault, quest dialogue, chat, and performance hub for **World of Warcraft Retail Midnight 12.1.5 / 12.1.7**. It brings **13 integrated modules** together inside one clean dark-obsidian control panel (`/ds`) with shared themes, a unified Alert Toast system, plain-English Smart Search, a unified HUD Edit Mode, a **3-Step Quick Start**, and a built-in **`?` Quick Guide** on every module.

Only want target marking, world flares, and smart interrupt macros? Check out standalone **[DynamicMarker on CurseForge](https://www.curseforge.com/wow/addons/dynamicmarker)**.

---

## Core Suite Features

* **Unified Control Panel (`/ds`):** Resizable dark-obsidian window with an always-on 4/3/3/3 collapsible category sidebar (**Combat & Raid**, **Social & Group**, **Character & Loot**, **System & View**), compact single-line module rows, collapsible slim icon rail (`<<` / `>>`), individual On/Off switches, standardised 3-stat Obsidian header telemetry, Game Menu shortcuts, and bottom-right Window Opacity (50%-100%), smooth Window Scale (80%-120%), and Reload UI controls.
* **Global Smart Search (`/ds search <query>`):** Search any setting in plain English (like "auto repair", "flare", "mail", "quest", or "whisper") from the top inline search bar (`<Module> Only` or `Entire Suite`) and jump straight to the exact option with a visual highlight.
* **Shared Alert Toast HUD & Unified Sound Library:** Manage Toast Scale (60%-150%), Opacity (20%-100%), Border Style, two-tier Auto-Fade Durations (Actionable `5s`-`20s`/Stay and Info & Mention `3s`-`12s`/Stay), per-module alert toggles, and a shared searchable Sound Picker (10 built-in chimes + 7 Blizzard sounds + LibSharedMedia-3.0 / DBM / BigWigs / WeakAuras / ElvUI / EXBOSS sounds with instant `>` preview) in one place inside Suite Studio, DynamicLoad, and HUD Edit Mode. Zone Alerts, Prep Reminders (`DynamicPrep`), Talent Loadout Reminders (`DynamicTalent`), Group Teleport Alerts (`DynamicGroup`), and Chat Mention Alerts (`DynamicChat`) all share the same look, obey your Suite Accent, pause smoothly on hover, dismiss on Right-Click, and stack neatly without overlapping.
* **Unified HUD Edit Mode, Direct 6-HUD Magnetic Shift-Drag & 2-Way `Back to Suite` (`/ds hud`, `/ds resethud`):** Drag, scale (60%-150%), and align all 6 movable suite HUDs (Alert Toast, Prep Bar, Raid Buffs, Focus Icons, World Flares, and Chat Frame) inside HUD Edit Mode -- with exact `Edit HUD` pre-selection from every module and a 2-way `Back to Suite` jump that returns straight to that HUD's settings card with a Live Suite Accent highlight pulse -- or **Shift + Left-Drag** any HUD directly in the world out of combat with scale-aware magnetic snapping, live alignment guides, `Alt` fine-tuning, strict `0 px` screen clamping, and **Right-Click** / **Shift + Right-Click** quick-jump into `/ds hud`. All 5 non-chat HUDs also auto-hide cleanly during Pet Battles (while keeping **DynamicChat** visible for guild and whisper chat) and restore their exact visibility afterward.
* **3-Step Quick Start, Conflict Scanner, Suite Tour & `?` Quick Guides (`/ds setup`, `/ds conflicts`):** Set up your Surface Theme, Accent Colour, and Font in Step 1 (`1. Style`), scan and resolve overlapping addons in Step 2 (`2. Conflicts` -- covering ElvUI, EllesmereUI, EnhanceQoL, Leatrix Plus, BetterBags, Baganator, Postal, Prat-3.0, ErrorFilter, ErrorMonster, DialogueUI, FocusMarker, TalentLoadoutManager, and DecorVendor), and pick a starter preset (`Full Suite (All 13)`, `Mythic+ & Raid Focus`, or `Lightweight QoL`) or toggle individual modules in Step 3 (`3. Modules`). Every module header and companion window also includes a compact **`?` Quick Guide** button alongside a 5-step **Suite Tour**.
* **Suite Studio -- Theme, Safe Resets, Desktop Windows & Rolling 5-Slot Profile Backups (`/ds studio`, `/ds theme`, `/ds windows`, `/ds export`, `/ds import`):** Customise your UI in Tab 1 (`Theme & Typography`) with 17 accent colours (including all 13 WoW Class Colours and a custom picker), 5 dark surface themes (including **Pitch OLED**), **Comfortable Readability (+1pt)**, **Slider World-Peek**, 21+ built-in fonts with automatic external font discovery, Shared Alert Toast controls, and guarded **Safe Resets & Uninstall Cleanup** (`Reset Individual Module`, `Reset Entire Suite` with automatic pre-reset backup, and `Restore Blizzard Defaults`). In Tab 2 (`Desktop Windows & Menus`, `/ds windows`), keep Blizzard UI panels (including Character, Talents & Spells, Delve Companion, Professions, Collections, and windowed Quest Log) open side-by-side, drag any Blizzard window from its title bar or empty space, click to raise, scale panels with `Ctrl+Scroll` / `Ctrl+Shift+Scroll`, and access quick Game Menu shortcuts. In Tab 3 (`Import & Export`, `/ds export` / `/ds import` / `/ds profiles`), share or back up Theme Studio and all 13 modules as compact `!DS1!` strings with live module-picker preview, `Replace Selected` vs `Merge` modes, rolling **5-slot Automatic Profile Backups** with manual `Save Backup Now` and safe `Pre-Restore` undo across `/reload`, strict local-cache hygiene, and full two-way compatibility with standalone DynamicMarker.
* **Automatic Standalone Coexistence:** If standalone DynamicMarker is also installed, DynamicSuite disables the standalone copy automatically and prompts a clean UI reload so you never get duplicate bars or conflicting HUD Edit windows.

---

## All 13 Integrated Modules

### 1. DynamicLoad (`/dl`) -- Zone Addon Profile Manager
* **5 Zone Profiles:** Automatically prepares tailored addon sets for Outdoor, Delves, Dungeons, Raid, and PvP, with a clean reload prompt after loading screens (never mid-fight).
* **Load Lock Rules:** Pin any addon to By Zone, Always, or Never so zone switches never turn off essentials or re-enable addons you froze.

### 2. DynamicPrep (`/dprep`, `/dp`) -- Telemetry Bar, Raid Buffs & QoL
* **Top Info Bar, 1:1 Live Previews & Midnight Omni Folio:** Customisable bar showing Primary Stat, Secondary Stats, Spec & Loot Spec, Great Vault & M+ Keystone status, Midnight Omni Folio target tracking, Durability, FPS/Ping, plus Ready Check and Pull Countdown buttons for leaders (and clean capsules for `DynamicTalent` and `DynamicVault` when enabled), backed by true 1:1 top-anchored Live Previews for both the Top Info Bar and Raid Buffs Bar.
* **Clickable Raid Buffs & World/Survival QoL:** One-click reminders for missing class raid buffs, single-target partner buffs, and consumables with Fleeting-first highest-rank sorting and colour-coded food stat benefits on the Raid Buffs HUD, paperdoll missing-enchant and empty-socket highlights, smart `[DynamicHeal]` and Role-Smart `[DynamicDrink]` recovery macros, Healer Mage Food Follower Dungeon restock & group table toasts, a Low Durability alert toast with 1-click Repair Mount summoning outdoors, an opt-in Red Error Text & Sound Filter, quest/gossip & One-Click Catalyst automation, **Seen-Only** first-time cutscene protection (never skipping unseen story cutscenes), Auto-Accept Summon, and Hold CTRL to Release Spirit protection.

### 3. DynamicTalent (`/dt`, `/dynamictalent`) -- Talent Loadouts, Binds & Swap Alerts
* **Unified `Loadouts | Edit & Binds` Dock & Headless Build Capture:** Store unlimited per-spec builds with Hero Talent acronym badges, import strings from Warcraft Logs, Northern Sky, or Blizzard, attach a single-side `Loadouts | Edit & Binds` (`220px <-> 352px`) dock cleanly to the left of Blizzard's Talents & Spellbook window (or float it out of combat with headless active-build capture and a compact `?` Quick Guide button), and quick-switch builds from `DynamicPrep`'s Top Info Bar capsule.
* **Multi-Select Talent Binds (Raid, M+, PvP & Zone Defaults) & Custom Group Order:** Use searchable Obsidian Build and multi-select Target checkbox dropdowns to bind loadouts across `Raid Bosses` (`LFR / Normal`, `Heroic`, and `Mythic`), multi-select or `All M+` dungeon rules, `PvP` (`All PvP`, `Arena`, `Battlegrounds`, and `War Mode`), and `Zone Defaults` with 1-click Shared Alert Toast swap reminders, `Prioritise Current Zone First` sorting, and customisable ordering across all 5 loadout groups (`Raid`, `M+`, `Delves`, `PvP`, `Custom`).
* **Right-Click Hero Swap, Talent Tree Backdrop & Delve-Aware Reminders:** Right-click Blizzard's Hero Talent medallion (out of combat) to flip to your other Hero tree, pick a Blizzard Spec Art or Solid Obsidian talent background with an adjustable Background Dimmer, layer optional Hero-Synced or Class Glow ambient mist with its own Mist Intensity slider, and get swap reminders that correctly tell Delves, Mythic+ dungeons, Raids, PvP, and open world apart.

### 4. DynamicMarker (`/dm`, `/fm`) -- Target Marking, World Flares & Macros
* **Smart Macros:** One-click `[DynamicMark]` focus/raid marker macro and `[DynamicKick]` interrupt macro that automatically updates your interrupt spell when you swap specs across all 13 classes.
* **World Flares, Per-Zone Focus Icons & 1:1 Live Previews:** Optionally bind keys (Unbound by default; click to bind, Right-click to unbind in `/dm flares`) to cycle ground flares at your cursor and clear all flares, configure **Show Focus Icons by Zone** (`Open World`, `Dungeons`, `Raids`, `PvP`, `Delves`), test layouts with true 1:1 top-anchored Live Previews, move horizontal or vertical Focus Icon and World Flare bars via direct Shift + Left-Drag with magnetic snapping, enjoy automatic Pet Battle auto-hiding, and import legacy FocusMarker settings (`/dm migrate` or `/dm import focusmarker`).

### 5. DynamicBags (`/dbag`, `/dbags`) -- Category Bags & Bank Viewer
* **Fast Category Bags, Upgrade Track Badges & Housing Decor:** Sorts your items into clean categories (Keystones, Consumables with Fleeting-first rank sorting, Gear Sets, BoE/WuE, Reagents, optional **Housing Decor** sub-group, Junk) with fixed-corner Upgrade Track badges (`M6/6`, `H4/6`, `V2/6`), context-aware Equipment Set corner pips, live search (including `myth`, `hero`, `champ`, `vet`, `adv`, `exp`, `midnight`, `decor`), and zero server-sort lag.
* **Unified Bank, Deposit Warbound & Alt Vault:** View your Personal, Reagent, Warband (with real custom Bank tab names and one-click **Deposit Warbound**), and Guild Bank (with accurate withdraw and repair allowance display) in one window, scale Bags and Unified Bank smoothly (70%-140%) with header `Ctrl+Scroll`, track items and currencies across all your alts, split/merge stacks (`/dbag merge`), and automate repairs, grey junk selling, fast looting, and opt-in wrapped item unwrapping.

### 6. DynamicChat (`/dchat`, `/dc`, `/dynamicchat`) -- Whispers, Chat Skin & History
* **Quick Chat Shortcuts:** Type `/ww` to whisper your friendly target (even in combat), `/rl` to reload your UI, and `/lg` to leave your party or raid quickly.
* **Clean Smoked-Glass Chat, Typography & Alert Sounds:** Borderless chat frame with an embedded EditBox dock, customisable chat font family/size/outline/line-spacing, compact channel tags, clickable URLs (`/dc copy`), 10 built-in DynamicSuite chimes + 7 Blizzard alert sounds, custom `.ogg`/`.mp3` sound registration, character name & keyword Mention Alert Toasts, external sound pack support, `/dc mute`, and chat history saved across UI reloads.

### 7. DynamicFPS (`/dfps`) -- Zone Graphics & Responsiveness
* **Zero-Reload Zone Graphics & 1-Click Apply to All:** Automatically adjusts view distance, shadows, clutter, and spell density between Cities, Outdoor, Delves, Dungeons, Raid, and PvP while keeping boss floor mechanics clearly visible, with 1-click `Apply <Zone> to All` plus inline Undo and 6-zone summary hover tooltips.
* **Combat FPS Guard, Spell Queue & Graphics Flicker Check:** Protects your frame rate during heavy combat, tunes SpellQueueWindow automatically from your live ping and haste, and includes a plain-English **Flicker & Graphics Check** card to detect MSAA or DirectX 11 and switch Anti-Aliasing safely out of combat.

### 8. DynamicGroup (`/dgroup`, `/dg`) -- Premade Groups, Portal Deck & Roster Audit
* **Upgraded Premade Group Finder & Multi-Toggle Filters:** Shows Datacentre Region tags (OCE, US-W, US-C, US-E, LATAM, BR), Leader M+ Score, Bloodlust/Combat-Res badges, and 5-slot class/role dots, plus Tank/Healer/DPS, No Duplicate Class, Has Tank, Has Healer, Bloodlust, and Battle Rez filter toggles synced with Blizzard's native filter.
* **Midnight Season 2 Portal Deck & Teleport Toasts:** Docked portal bar above Premade Groups with your Owned Keystone pill (Season Best telemetry + out-of-combat Right-Click teleport) and all 8 Midnight Season 2 dungeon tiles for 1-click filtering and Right-Click teleporting, plus a shared-style Dungeon Joined & Group Full Teleport Toast (`/dg testtoast`).
* **Zero-Taint Quick Sign-Up (Cursor Snap) & Party Tools:** Pre-fills your active role and note and snaps Blizzard's Sign Up button right under your cursor for clean hardware-click applications (hold Shift or Alt to keep the box centred), inspect party gear/enchants/consumables at a glance, auto-invite friends/guildies by whisper keyword, optionally auto-accept Role Checks out of combat (hold Shift to skip; never auto-accepts queue pops), and auto-insert Mythic+ keystones.

### 9. DynamicZoom (`/dz`) -- 39-Yard Camera & Smooth Zoom
* **Max Camera Distance:** Unlocks full 39-yard camera zoom (`/dz max`) with smooth scroll-wheel acceleration.
* **Smart Occlusion & Auto-Zoom:** Fades blocking trees and dungeon pillars instead of snapping your camera forward, with optional zoom presets for combat, mounting, and indoors.

### 10. DynamicMail (`/dmail`, `/dynamicmail`) -- Smart Inbox, Alt Picker & Express Attach
* **1-Click Inbox Collection, Event-Driven Clear Empty & Safety:** Docks a Suite Obsidian action bar cleanly above Blizzard's Mailbox header (cleanly hiding Blizzard's duplicate Open All button while active) with **Open All**, **AH Gold**, **Items**, and a single-click, event-driven **Clear Empty** queue (live progress + click-to-cancel), **Clear Empty Blizzard Recovery Notices** (clearing empty Lost Currency and Postmaster notices while strictly protecting unread player letters, COD, gold, items, pending AH invoices, and GM mail), `Shift+Click` quick-loot, Expiring (`<3d`) mail alerts, configurable free bag-slot reserves (`0-8`), Auction House gold collection when bags are full, and Coin batch summaries.
* **Alt Vault Picker, Smart Bulk-Attach & Quick Gold:** Docks a 4-tab recipient panel (`Alts`, `Recent`, `Guild`, `Friends`) beside Send Mail syncing class-coloured alts, gold balances, and pending sent-mail badges straight from `DynamicBags` Alt Vault, plus 1-click `+ Mats` / `+ BoE` / `+ Warband` / `+ Same` bulk-attach presets, `+1k` / `+10k` / `+100k` Quick Gold pills, and `Alt + Left-Click` bag attaching.

### 11. DynamicVault (`/dv`, `/dynamicvault`) -- Account Great Vault, Raid Lockouts & Bountiful Delves
* **Flush Great Vault Top Dock & Account Matrix:** Docks an Account Vault bar cleanly above Blizzard's Great Vault window in your Suite Obsidian theme (including Pitch OLED and a `?` Quick Guide button) showing your Weekly Reset timer, alt switcher chips, Raid / Mythic+ / Delves 3-slot progress with Next-Slot calculator and target iLvls, unclaimed `REWARD READY` alerts, Midnight level 90 default alt filter, per-character Raid Boss Lockouts (`LFR`/`N`/`H`/`M`), owned Mythic+ Keystones, Restored Coffer Keys, Catalyst charges, Midnight seasonal Crests with earned caps, and Account Gold totals including Warband Bank gold synced with `DynamicBags` Alt Vault, plus 1-click **Open Great Vault** anywhere (`/dv open`).
* **Live Bountiful Delves Scanner & Auto-Resetting Weekly Checklists:** Automatically detects today's active Bountiful Delves across Midnight zones alongside live auto-checked weekly milestones and custom Character or Account-wide tasks that reset automatically every weekly maintenance.

### 12. DynamicDialogue (`/dd`, `/ddlg`, `/dynamicdialogue`) -- Obsidian Quest & Gossip Reader
* **Clean Obsidian Quest & Gossip Reader:** Replaces cluttered NPC gossip and quest turn-in windows with a readable Obsidian frame (`/dd preview`) that works smoothly in and out of combat, with `1-9` number hotkeys for instant gossip and option choices, Spacebar quest accept/complete, rich item, currency, and Warband Reputation reward choice cards, and hold-`Shift` bypass whenever you want Blizzard's default frame.
* **Customisable Typography & Coexistence:** Tune Reader Scale, Backdrop Opacity, body text size, and completion chime via the shared searchable Sound Picker, with smart automatic yielding to external quest dialogue addons such as DialogueUI, Immersion, Storyline, Narcissus, or EllesmereUI Blizzard Skins+.

### 13. DynamicCursor (`/dcur`, `/dynamiccursor`) -- Cursor Ring, Crosshair & Trail
* **Exact-Centred Cursor Ring, Inner GCD Ring & Outer Cast Arc:** Scale- and ultrawide-accurate click-through Cursor Ring (Solid Ring, Soft Glow, and High-Contrast Dual across 5 thickness levels, Extra Ring Contrast dark outline, Centre Dot, Ground-Target AoE Highlight & +20% Size Boost, Mouse-Look ghost opacity, and Click-Pulse ripple) paired with concentric Inner GCD Ring and Outer Cast / Channel / Empower Arc (with Interrupt Flash Colour, Mini Spell Icon, and Instant-Cast Flash), 4 one-click presets (`Clean Raid`, `High-Visibility`, `Minimalist`, `Full Telemetry`), and smart EllesmereUI Cursor Circle coexistence.
* **Character Crosshair, Find My Cursor & Trail:** Modular screen-centre Character Crosshair (with Slider World-Peek, mix-and-match Crosshair, Brackets, Circle, and Centre Dot with High-Contrast Outline, X/Y offset, and combat/instance visibility), Find My Cursor (Shake-to-Find with 3 sensitivity levels, Ping After Mouse-Look, and `Shift`/`Ctrl`/`Alt` Modifier Key Locator), lightweight Pooled Cursor Trail, built-in pointer size control, and opt-in Smart Cursor Tooltips.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/ds` or `/dynamicsuite` | Open or close the DynamicSuite window |
| `/ds hud`, `/ds edit`, `/ds move` | Toggle HUD Edit Mode across all movable suite bars |
| `/ds resethud` | Reset all suite HUD bars to safe screen-clamped default positions |
| `/ds search <query>` | Open Global Smart Search with your query pre-filled |
| `/ds setup` or `/ds guided` | Open the 3-Step Quick Start (`1. Style`, `2. Conflicts`, `3. Modules`) |
| `/ds conflicts` | Open the Conflict Scanner directly at Step 2 and print a summary in chat |
| `/ds spotlight` | Preview the latest Feature Spotlight modal (`/ds spotlight reset` clears seen flags) |
| `/ds studio` or `/ds theme` | Open Suite Studio (`Theme & Typography`, `Desktop Windows & Menus`, and `Import & Export`) |
| `/ds windows` or `/ds win` | Open Suite Studio directly to the Blizzard Desktop Window Manager |
| `/ds export`, `/ds import`, `/ds profiles` | Open Suite Studio Tab 3 to export, preview, import, or undo `!DS1!` profile strings |
| `/ds changelog` | View the DynamicSuite release notes |
| `/ds reset` | Reset the DynamicSuite window size and position |
| `/ds reload` | Reload your user interface |
| `/dl` or `/dynamicload` | Open DynamicLoad (supports auto, status, lock, unlock, freeze, profile, toast) |
| `/dprep` or `/dp` | Open DynamicPrep (supports edit, buffs, qol, testaudit, reset) |
| `/dt` or `/dynamictalent` | Open DynamicTalent (supports binds, edit, hud, reset) |
| `/dm`, `/dynamicmarker`, `/fm`, `/focusmarker` | Open DynamicMarker (supports hud, resethud, lock, unlock, flares, macros, mute, show, hide, export, import, profiles, migrate, reset) |
| `/dcur` or `/dynamiccursor` | Open DynamicCursor (supports raid, highvis, minimal, full, reset) |
| `/dbag` or `/dbags` | Open DynamicBags (supports bag, bank, warband, guild, merge, clear, vault clear, reset) |
| `/dmail` or `/dynamicmail` | Open DynamicMail (supports all, gold, items, mats, boe, warband, same, stop, reset) |
| `/dv` or `/dynamicvault` | Open DynamicVault (supports open, scan, reset) |
| `/dd`, `/ddlg`, or `/dynamicdialogue` | Open DynamicDialogue Obsidian Quest & Gossip Reader (supports preview, status, reset) |
| `/dchat`, `/dc`, or `/dynamicchat` | Open DynamicChat (supports history, copy, mute, reset; plus `/ww` target whisper, `/rl` reload UI, and `/lg` leave group) |
| `/dfps` or `/dynamicfps` | Open DynamicFPS (supports status, apply, restore, reset) |
| `/dgroup` or `/dg` | Open DynamicGroup (supports rc, pull, testtoast, testapply, reset) |
| `/dz` or `/dynamiczoom` | Open DynamicZoom (supports max, 39, reset) |

---

## Support & Contact

* **Full Suite CurseForge (DynamicSuite):** https://www.curseforge.com/wow/addons/dynamicsuite
* **Standalone CurseForge (DynamicMarker):** https://www.curseforge.com/wow/addons/dynamicmarker
* **Direct Contact & Feedback (Email):** denteedev@gmail.com
* **Optional Tip Jar (Ko-fi -- all features are 100% free):** https://ko-fi.com/dentee

[![Support Me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/dentee)
```
