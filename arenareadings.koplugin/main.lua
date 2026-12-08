-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Are.na Readings: an Are.na channel of saved links as an offline reading
-- list. Tools → Are.na Readings opens the list; articles open in KOReader's
-- reader, and highlights and notes made in them go back to Are.na as
-- comments. KOReader creates this plugin for every file manager and reader
-- instance, so what must outlive a book being opened is kept on the class.
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local UIManager = require("ui/uimanager")
local logger = require("logger")
local _ = require("gettext")

local ArenaReadings = WidgetContainer:extend{
    name = "arenareadings",
    is_doc_only = false,
}

function ArenaReadings:onDispatcherRegisterActions()
    require("dispatcher"):registerAction("arenareadings_show", { category="none", event="ShowArenaReadings",
        title=_("Are.na Readings"), general=true })
end

function ArenaReadings:init()
    self:onDispatcherRegisterActions()
    self.ui.menu:registerToMainMenu(self)
    if self.ui and self.ui.document then
        -- Another book was opened from the article: no return to the list.
        ArenaReadings._return_to_list = nil
        ArenaReadings._article_opened = os.time()
    elseif ArenaReadings._return_to_list then
        UIManager:scheduleIn(0.1, function() ArenaReadings.returnToList(40) end)
    end
end

function ArenaReadings:onShowArenaReadings()
    require("arena_readings/page").show()
    return true
end

-- Highlights and notes made in a reading go to the queue, and are sent a
-- few seconds later if the device is already online.
function ArenaReadings:captureNotes()
    if not (self.ui and self.ui.document) then return end
    local ok, Sync = pcall(require, "arena_readings/sync")
    if not ok then return end
    local captured, changed = pcall(Sync.capture, self.ui)
    if not captured then logger.warn("arenareadings: could not save a highlight for Are.na", changed); return end
    if not changed then return end
    if ArenaReadings._push then UIManager:unschedule(ArenaReadings._push) end
    ArenaReadings._push = function()
        ArenaReadings._push = nil
        pcall(Sync.pushInBackground, function(result)
            if type(result) == "table" and (result.sent or 0) > 0 then
                UIManager:show(require("ui/widget/notification"):new{
                    text=result.sent == 1 and _("Sent to Are.na") or _("Notes sent to Are.na") })
            end
        end)
    end
    UIManager:scheduleIn(4, ArenaReadings._push)
end

function ArenaReadings:onAnnotationsModified()
    -- After KOReader's own handlers have updated the annotation.
    UIManager:nextTick(function() self:captureNotes() end)
end

function ArenaReadings:onCloseDocument()
    local file = self.ui and self.ui.document and self.ui.document.file
    local ok, id = pcall(function() return require("arena_readings/readings").isArticle(file) end)
    if not (ok and id) then return end
    self:captureNotes()
    -- Closing a reading returns to the list.
    ArenaReadings._return_to_list = os.time()
    -- How far it has been read, for its row in the list.
    pcall(function()
        local Readings = require("arena_readings/readings")
        local controller = self.ui.rolling or self.ui.paging
        local percent = controller and controller:getLastPercent() or 0
        local summary = self.ui.doc_settings and self.ui.doc_settings:readSetting("summary")
        local complete = type(summary) == "table" and summary.status == "complete"
        local changes = { opened=true, percent=math.max(0, math.min(1, percent)) }
        -- An article of a page or two is "at the end" the moment it opens:
        -- a glance at it is not reading it.
        local ok_pages, pages = pcall(function() return self.ui.document:getPageCount() end)
        local glance = ok_pages and (pages or 0) <= 2 and os.time() - (ArenaReadings._article_opened or 0) < 20
        if complete or (percent >= 0.97 and not glance) then changes.finished = true end
        Readings.update(id, changes)
    end)
end

-- After a reading closes, KOReader shows its file browser (or whatever
-- start screen is set); put the list back on top once that is up.
function ArenaReadings.returnToList(tries)
    local since = ArenaReadings._return_to_list
    if not since or os.time() - since > 20 or tries <= 0 then ArenaReadings._return_to_list = nil; return end
    local RUI = package.loaded["apps/reader/readerui"]
    local FM = package.loaded["apps/filemanager/filemanager"]
    if FM and FM.instance and not (RUI and RUI.instance) then
        ArenaReadings._return_to_list = nil
        -- A moment later, so a start screen shown by another plugin is
        -- already up and the list lands on top of it.
        UIManager:scheduleIn(0.5, function()
            if not (RUI and RUI.instance) then pcall(function() require("arena_readings/page").show() end) end
        end)
        return
    end
    UIManager:scheduleIn(0.2, function() ArenaReadings.returnToList(tries - 1) end)
end

function ArenaReadings:addToMainMenu(menu_items)
    menu_items.arenareadings = {
        text = _("Are.na Readings"),
        sorting_hint = "tools",
        sub_item_table = {
            {
                text = _("Open the reading list"),
                callback = function() require("arena_readings/page").show() end,
            },
            {
                text = _("Settings"),
                sub_item_table_func = function() return require("arena_readings/menu").items(self) end,
            },
        },
    }
end

return ArenaReadings
