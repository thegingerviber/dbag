local ADDON, ns = ...
if ns.off then return end -- dCore is too old: see Init.lua
local L = ns.L

----------------------------------------------------------------------
-- What's New: dBag's update notes, and the welcome a brand-new install gets.
-- They're shown in dCore's What's New window, the same one for all of Dave's
-- addons, once after each update. Nothing is fetched online: the notes ship
-- with the addon, and dBag remembers the last version each account has seen
-- (dbagDB.seenVersion).
----------------------------------------------------------------------

-- Newest first. Keep each version to a handful of short lines.
ns.CHANGELOG = {
    {
        version = "1.10.0", date = "January 2027",
        notes = {
            "Gold between alts: Ask an alt for gold, or send them some, with the new purse button.",
            "Ask for an item: Click anything in an alt's bags or bank to ask for it.",
            "Same alt again: Alt+right-click sends to the alt you last picked. Hold Shift as well to choose another.",
            "Auto-repair: Repairs your gear at vendors. Turn it on in Settings > Vendors.",
            "New name: \"Who's got it?\" is now \"Request from alts\".",
            "Fix. Soulbound items no longer go in Mail to Alt.",
        },
    },
    {
        version = "1.9.0", date = "January 2027",
        notes = {
            "Settings: Clearer pages, most with a Reset this page button.",
            "Open your bags at: Separate ticks for vendors, the Auction House, mailboxes and the bank.",
            "Coin on junk: A gold coin marks what Auto-sell will sell next.",
        },
    },
    {
        version = "1.8.0", date = "December 2026",
        notes = {
            "Update dCore as well, then restart WoW fully.",
            "What's New is now one window for all the addons that use dCore, with a section for each.",
            "Found a bug or got an idea? Settings > General > Troubleshooting report opens the new Feedback page, with a report to copy.",
            "Fix. The close button is back on Blizzard's theme, at the end of the button row.",
        },
    },
    {
        version = "1.7.0", date = "December 2026",
        notes = {
            "dBag now needs dCore, a free addon with its themes and fonts. Installing by hand? Keep both up to date. Restart WoW fully after updating.",
            "Lock items: Ctrl+right-click an item and dBag won't sell or mail it. The full list is in Settings > Selling.",
            "Search is now a button on your bags. It also finds things in your bank and on your other characters.",
            "Post to me: click the envelope next to something an alt has, choose how many, and it's ready to send when you log on to them.",
            "Your bags are now as wide as your biggest bag. Too big? Lower the scale in Settings > Window.",
            "Settings have a new window, and the tabs and character picker match your painted theme. Your theme, frame design and font carry over.",
        },
    },
    {
        version = "1.6.1", date = "December 2026",
        notes = {
            "Fixed: ammo restock only buys arrows or bullets your class, level and weapon can use.",
            "Fixed: selling rules leave mining picks, skinning knives and blacksmith hammers alone.",
            "Fixed: upgrade arrows compare ranged, one-hand and off-hand items with the right slot.",
            "Fixed: librams, idols and totems show in Equipment.",
            "Fixed: all your items show after a /reload during a fight.",
        },
    },
    {
        version = "1.6.0", date = "December 2026",
        notes = {
            "Send to alts: revamped with new artwork and one-click posting. Look for the envelope button on your bags.",
            "Quick send: Alt+right-click an item to pick an alt, or drag it onto their name.",
            "New look: painted backgrounds, buttons and scroll bars for every painted theme.",
            "Surnames: alts now show their full name. Log in on each one once to add it.",
            "Selling: clears your whole Vendor section in one go, junk first and gear last.",
            "Settings: tidier pages, a preview of what gear will sell, and fonts shown in their own style.",
        },
    },
    {
        version = "1.5.3", date = "December 2026",
        notes = {
            "New minimalist design for every painted theme: a slim border with your crest and title in a header strip. Prefer the big frames? They're still the default. Switch in Settings > Theme > Frame design.",
            "Pick your font! There are five new ones plus the game's own. Find them in Settings > Theme > Font.",
            "Settings and What's New now match your theme, and the scroll bar no longer sits over the edge.",
        },
    },
    {
        version = "1.3.0", date = "December 2026",
        notes = {
            "The artwork has been remade, two new styles under Factions. New characters will start with their class as the default theme. This can be changed in the settings. Fixed: themes not saving when you change characters",
            "Customise your categories in settings: hide the ones you don't want, rename them, change their colours and drag them into whatever order suits you.",
            "All new item quality setting to manage what goes straight to Vendor",
            "Automatic ammo restock: dBag tops up your arrows or bullets at any vendor that sells them. Switch it on in Settings > Ammo.",
            "/dbag now opens settings (/dbag bags opens your bags)",
            "The new Auto-size button in Settings > Window fits the window to your screen, but you still have control",
        },
    },
    {
        version = "1.2.0", date = "December 2026",
        notes = {
            "Customise your categories in settings: hide the ones you don't want, rename them, change their colours and drag them into whatever order suits you.",
            "Hidden a category? Anything that would go there lands in Miscellaneous instead.",
            "Old gear can now go straight to Vendor, based on its quality or item level.",
        },
    },
    {
        version = "1.1.0", date = "December 2026",
        notes = {
            "Hello! dBag now tells you what's new after each update. Untick the box below to turn it off.",
            "Settings have a fresh look, with pages down the left.",
            "Mail to Alt: click your alt's name at a mailbox, or pick one alt to always send to. New shortcut: Alt+right-click.",
            "Auction House, Vendor and Mail to Alt now move one stack, not every stack.",
            "One Bag only shows empty slots that can take loot. Quiver and reagent bag space is in the footer.",
            "Fixed: splitting stacks, the bank jumping around, and the backpack button not opening your bags.",
        },
    },
    {
        version = "1.0.0", date = "December 2026",
        notes = {
            "dBag is live! One tidy bag window with colour-coded categories.",
            "Your bank and alts' bags, viewable from anywhere.",
            "20 painted themes, one for every class and race.",
        },
    },
}

local WELCOME = {
    "Open your bags with your usual bag key. Type /dbag for settings.",
    "Drag an item onto a category on the left to move it there.",
    "Themes and everything else live behind the cog, top right.",
}

----------------------------------------------------------------------
-- An older dCore has no window for them: say in chat, once for each update,
-- that there's something to see. Players who turned notes off hear nothing.
----------------------------------------------------------------------
local function Tell()
    local seen = dbagDB.seenVersion
    dbagDB.seenVersion = ns.VERSION
    if ns.firstRun or not seen or dbagDB.showNotes == false then return end
    if ns.Logic.VersionLess(seen, ns.VERSION) then
        print(L["dBag %s is installed. Update dCore to see what's new."]:format(ns.VERSION))
    end
end

if dCore.AddNews then
    dCore.AddNews({
        name = "dBag", version = ns.VERSION, notes = ns.CHANGELOG,
        seen = function() return dbagDB.seenVersion end,
        saw = function(version) dbagDB.seenVersion = version end,
        fresh = function() return ns.firstRun end,
        welcome = WELCOME,
        wanted = function() return dbagDB.showNotes ~= false end, -- the tick from before dCore had one
    })
else
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("PLAYER_LOGIN")
    watcher:SetScript("OnEvent", function()
        C_Timer.After(4, function() ns.SafeCall("what's new", Tell) end) -- clear of other addons' start-up messages
    end)
end

----------------------------------------------------------------------
-- "Show what's new after updates" is one setting with a tick in two windows:
-- Settings > General and What's New itself. Both can be open, so whichever is
-- clicked, the other is read again.
----------------------------------------------------------------------
ns.HasNews = dCore.AddNews ~= nil
local followed
-- Runs fn whenever the tick in the What's New window is clicked. That window
-- isn't made until it's first opened, so this can be called again.
function ns.FollowNews(fn)
    local w = ns.HasNews and dCore.NewsWindow()
    if not w or followed == w or not w.keep then return end
    followed = w
    w.keep:HookScript("OnClick", fn)
end
function ns.WantsNews()
    if ns.HasNews then return dCore.WantsNews() end
    return dbagDB.showNotes ~= false
end
function ns.WantNews(on)
    if not ns.HasNews then dbagDB.showNotes = on; return end
    dCore.WantNews(on)
    local w = dCore.NewsWindow()
    if w and w:IsShown() and w.Draw then w.Draw() end
end

-- From /dbag changes or the settings button: the last few releases, dBag's first
function ns.ShowWhatsNew()
    if not ns.HasNews then return print(ns.TAG .. L["update dCore to see what's new."]) end
    dCore.ShowNews("dBag")
    if ns.NewsOpened then ns.NewsOpened() end -- Settings.lua
end
