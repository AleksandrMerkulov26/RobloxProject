# 05 — Client, UI, UX & Platform Support Audit

Inspected `NightRaid/src/client/init.client.luau` (1,972 lines) and `NightRaid/src/shared/Locale.luau`.

---

## 1. Confirmed Client & UI Defects

### UI-01 (P0): Server Notification Messages (`InventoryUpdated` 2nd Argument) Are Completely Discarded
- **Location:** `NightRaid/src/client/init.client.luau:1758-1769`
- **What is wrong:** `inventoryUpdatedEvent.OnClientEvent:Connect(function(invData, message)` plays `PlayLocalSFX("Pickup")` when `message` is non-nil, and **never displays `message` anywhere in the UI**.
- **Why it matters:** Players receive **zero visual feedback** for:
  - Map announcement (`MapAnnounce`)
  - Vault unlocked / alarm triggered (`VaultUnlockedWithKeycard`, `AlarmSafe`, `AlarmLaser`)
  - Taser stun success (`TaserStunSuccess`)
  - Being downed / revived (`DownedNotice`, `RevivedNotice`, `RevivedTeammateNotice`)
  - Backpack full / out of smoke charges / fragile item broken (`BackpackFull`, `ItemBrokenFall`)
  - Contract completion, streak bonus, team bonus, trophy unlock, and purchase rollback notices.
- **Recommended correction:** Add a toast/notification feed banner in `ExtractionHUD` and render every `message` with appropriate color/duration.

### UI-02 (P1): Missing Downed State HUD, Health Bar, and Bleedout Countdown
- **Location:** `NightRaid/src/client/init.client.luau:628-636`
- **What is wrong:** `playerDownedStateEvent.OnClientEvent` only plays `Alarm` or `Pickup` SFX. There is no health bar on the HUD, no "YOU ARE DOWNED — WAIT FOR REVIVE (30s)" overlay or bleedout timer, and no indicator on downed teammates.

### UI-03 (P1): Hardcoded Russian Strings & Untranslated Cosmetics/Prompts
- **Location:**
  - `NightRaid/src/client/init.client.luau:472` (`"📍 [%s]: ОПАСНОСТЬ!"`), `1236` (`"🎭 ГАРДЕРОБ И МАГАЗИН МАСОК"`), `1289`, `1324`, `1331`, `1338`
  - `NightRaid/src/shared/CosmeticsConfig.luau:16-69` (all names/descriptions Russian-only)
  - `NightRaid/src/server/HideoutBuilder.luau:156, 187-190, 225` (Russian wardrobe & trophy names)
  - `NightRaid/src/server/init.server.luau:476, 639`, `LootService.luau:91`, `RoundController.luau:122, 413, 464`, `UpgradeService.luau:46`, `CosmeticsService.luau:81`
- **What is wrong:** `Locale.luau` auto-detects English vs Russian, yet ~30% of user-facing strings bypass `Locale` and display Russian text to English players.

### UI-04 (P1): Keybind Conflict (`C` for Crouch vs `"Contracts [C]"`) & Missing `HideoutDecos` UI
- **Location:** `NightRaid/src/client/init.client.luau:57-58, 563`, `NightRaid/src/shared/Locale.luau:104`
- **What is wrong:** `CrouchAction` is bound to `Enum.KeyCode.C` (`init.client.luau:563`), while `Locale.luau:104` advertises `"Contracts [C]"` (and there is no `C` keybind to open Contracts). Also `_hideoutDecoUpdatedEvent` and `_buyHideoutDecoEvent` are unused.

### UI-05 (P1): Missing Onboarding, Tutorial, Settings Menu, and Audio Volume Controls
- **Location:** `NightRaid/src/client/init.client.luau`
- **What is wrong:** No tutorial/onboarding modal explaining the core loop (hideout -> start raid -> loot/keycard/vault -> extraction), no Settings UI (language toggle, audio volume, sensitivity/FOV), and no Main Menu.

### UI-06 (P2): Replay Minimap Hardcodes `160x160` Bounds
- **Location:** `NightRaid/src/client/init.client.luau:829-836`
- **What is wrong:** `ReplayModal` maps `(-80..+80) / 160`, which is exact for `Warehouse` (`160x160`), but inaccurate for `Archive` (`150x150`) and `Docks` (`170x170`).

### UI-07 (P2): Client State Desync & Memory Leak on `otherPlayerGrapples`
- **Location:** `NightRaid/src/client/init.client.luau:353-405, 428-437`
- **What is wrong:**
  1. `otherPlayerGrapples` never cleans up if a grappling player disconnects (`Players.PlayerRemoving` is not connected on client), leaking `NetworkRopePart` in `workspace`.
  2. `ToggleCrouch()` toggles `isCrouched` locally even in `LobbyPhase` or when `Downed` (where the server ignores `ToggleCrouch`), desyncing `CameraOffset` and `isCrouched` from server state.
  3. `FireGrapple()` works in `LobbyPhase` and while `Downed` on the client.

---

## 2. Platform Compatibility Assessment (Static Analysis Only)

*Note: None of these platforms have been runtime-tested in Roblox Client/Emulator.*

| Platform | Current Support | Confirmed Gaps |
|---|---|---|
| **PC** | Good baseline (`Q`, `F`, `G`, `C`/`Ctrl`, `V`/`MMB`, `B`, `L`, `LMB`, `E`). | Keybind conflict (`C`), no toast notifications, no settings/tutorial. |
| **Mobile** | Partial (`ContextActionService` touch buttons for Grapple, Flashlight, Smoke, Crouch, Inventory). | **Taser has NO touch button** (`InputBegan` checks `MouseButton1` / `ButtonR2` only, line 574); fixed-pixel modals (`540x360`, `520x390`, `440x380`) will overflow small phone screens; touch button offsets (`1, -85, 1, -165`) risk overlapping Roblox's default Jump button; `ScreenGui.IgnoreGuiInset` / safe-area not configured. |
| **Gamepad** | Partial (`ButtonL1`, `DPadUp`, `DPadDown`, `ButtonB`, `ButtonR3`, `ButtonR2`, `DPadLeft`). | **No UI navigation / `GuiService.SelectedObject` focus management** when opening modals (`LoadoutModal`, `MarketModal`, `WardrobeModal`, `CommandRoomModal`, `Backpack`, `SummaryModal`); no `StartRaid` gamepad shortcut; control hints only show keyboard keys (`[E]`, `[Q]`, `[F]`, `[G]`, `[B]`). |
