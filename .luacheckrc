-- luacheck settings for dbag. Run `luacheck .` in the addon folder.
-- Flags misspelt or accidental globals, unused variables, and code that
-- uses a name before it exists (the kind of slip that stops an addon loading).

std = "lua51"
max_line_length = false        -- long tooltip and help strings are fine
-- .lua and .luarocks hold the test tools on GitHub, not dbag code
exclude_files = { "tests/fixtures/**", ".lua/**", ".luarocks/**", ".install/**", "tests/dCore.lua", "tests/dCoreSettings.lua", "tests/dCoreWhatsNew.lua", "tests/dCoreFeedback.lua" }

ignore = {
    "212/self",                -- unused `self` in widget scripts
    "211/ADDON",               -- every file receives the addon name, not all use it
    "432/self",                -- nested widget scripts reuse `self`
}

-- Globals dbag creates: its saved settings, the slash command and the
-- addon-compartment function named in dbag.toc
globals = {
    "dbagDB", "dbagInventory", "SLASH_DBAG1", "SlashCmdList", "dbag_OnCompartmentClick",
    "StaticPopupDialogs", "UISpecialFrames",
}

-- The parts of the WoW API dbag uses
read_globals = {
    "dCore", -- the shared look, its own addon
    "CLOSE", "UnitFactionGroup", "SendMailNameEditBox", "HasSendMailItem", "SendMailSubjectEditBox", "MenuUtil", "GameFontHighlight", "GameFontNormal", "GameFontHighlightSmall", "GameFontDisableSmall",
    -- frames, widgets and templates
    "CreateFrame", "UIParent", "GameTooltip", "GameTooltip_Hide", "ItemRefTooltip", "Minimap",
    "BankFrame", "MerchantFrame", "MailFrameTab2", "ContainerFrameCombinedBags", "SettingsPanel",
    "RaidWarningFrame", "ChatFontNormal", "CreateColor", "PixelUtil", "Settings",
    "CooldownFrame_Set", "SetItemButtonDesaturated", "SetItemButtonCount", "SetItemButtonQuality",
    "SetItemButtonTexture", "HideUIPanel", "StaticPopup_Show", "ToggleBag", "RaidNotice_AddMessage",
    "hooksecurefunc", "TooltipDataProcessor", "ItemLocation",
    -- C_ namespaces and enums
    "C_AddOns", "C_UI", "CreateFont", "ReloadUI", "C_Bank", "C_Container", "C_Item", "C_NewItems", "C_PlayerInteractionManager", "C_Timer", "Enum",
    -- game state
    "GetMoney", "GetMoneyString", "GetRepairAllCost", "RepairAllItems", "BreakUpLargeNumbers", "GetCursorInfo", "GetCursorPosition", "IsMouseButtonDown", "CursorHasItem", "MainMenuBarBackpackButton", "UnitGUID", "C_MerchantFrame", "wipe", "GetMerchantNumItems", "GetMerchantItemID", "GetMerchantItemLink", "GetMerchantItemInfo", "GetMerchantItemMaxStack", "BuyMerchantItem", "MerchantFrame", "GetInventoryItemID", "BreakUpLargeNumbers", "NUM_BAG_SLOTS", "bit", "ColorPickerFrame", "ShowUIPanel", "ITEM_QUALITY_COLORS",
    "ClearCursor", "InCombatLockdown", "GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemTexture", "C_EquipmentSet", "SAVE", "CANCEL",
    "GetKeyRingSize", "GetRealmName", "GetTime", "GetBuildInfo", "GetLocale", "UnitClass", "UnitLevel", "UnitName",
    "IsAltKeyDown", "IsControlKeyDown", "IsShiftKeyDown", "PlaySound", "GetAddOnMemoryUsage",
    "UpdateAddOnMemoryUsage", "debugprofilestop", "SpellIsTargeting", "HandleModifiedItemClick", "DressUpFrame", "IsModifierKeyDown", "geterrorhandler", "CloseBankFrame",
    "ClearSendMail", "ClickSendMailItemButton", "SendMail", "GetSendMailPrice", "SetSendMailMoney", "MoneyInputFrame_SetCopper", "SendMailMoney", "SendMailSendMoneyButton", "SetSendMailCOD", "MailFrame", "CLASS_ICON_TCOORDS", "time", "date", "wipe",
    -- constants and tables
    "SOUNDKIT", "NUM_BAG_SLOTS", "NUM_CONTAINER_FRAMES", "ATTACHMENTS_MAX_SEND", "BACKPACK_TOOLTIP", "KEYRING",
    "STANDARD_TEXT_FONT", "NEW_ITEM_ATLAS_BY_QUALITY", "RAID_CLASS_COLORS", "ChatTypeInfo", "YES", "NO",
}

-- The tests run outside the game, with busted
files["tests/**"] = { std = "+busted" }
