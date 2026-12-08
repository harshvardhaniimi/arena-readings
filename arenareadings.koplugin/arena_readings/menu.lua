-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Tools → Are.na Readings → Settings: the channel, the access token and what
-- is waiting. The token is kept in a file of its own on this device and is
-- never shown again once saved.
local UIManager = require("ui/uimanager")
local InfoMessage = require("ui/widget/infomessage")
local _ = require("gettext")
local M = {}

function M.items(plugin)
    local Arena = require("arena_readings/arena")
    local InputDialog = require("ui/widget/inputdialog")
    local function ask(title, description, input, parse, save, touchmenu, hidden)
        local dialog
        dialog = InputDialog:new{
            title=title, description=description, input=input or "", text_type=hidden and "password" or nil,
            buttons={{
                { text=_("Cancel"), id="close", callback=function() UIManager:close(dialog) end },
                { text=_("Save"), is_enter_default=true, callback=function()
                    local text = dialog:getInputText()
                    local value = parse(text)
                    if text:match("%S") and not value then
                        UIManager:show(InfoMessage:new{ text=_("That does not look right; nothing was changed.") })
                        return
                    end
                    UIManager:close(dialog)
                    if not save(value) then UIManager:show(InfoMessage:new{ text=_("It could not be saved.") }) end
                    if touchmenu then touchmenu:updateItems() end
                end },
            }},
        }
        UIManager:show(dialog)
        dialog:onShowKeyboard()
    end
    return {
        {
            text_func=function()
                return _("Readings channel") .. ": " .. (Arena.settings().readings or _("not set"))
            end,
            keep_menu_open=true,
            callback=function(touchmenu)
                local s = Arena.settings()
                ask(_("Are.na readings channel"),
                    _("The channel you save articles to: its address (https://www.are.na/your-name/channel-name) or the last part of it. Its links become the reading list, and your highlights are added to them as comments. Leave empty to turn it off."),
                    s.readings, Arena.parseChannel,
                    function(value) return Arena.saveSettings{ token=s.token, readings=value } end, touchmenu)
            end,
        },
        {
            text_func=function()
                return _("Access token") .. ": " .. (Arena.settings().token and _("set") or _("not set"))
            end,
            keep_menu_open=true,
            callback=function(touchmenu)
                local s = Arena.settings()
                ask(_("Are.na access token"),
                    _("A personal access token from are.na/settings (Personal access tokens), with write access. It is kept on this device and sent only to api.are.na. Leave empty to remove it."),
                    "", Arena.parseToken,
                    function(value) return Arena.saveSettings{ token=value, readings=s.readings } end, touchmenu, true)
            end,
        },
        {
            text_func=function()
                local waiting = #Arena.waiting()
                return waiting == 0 and _("Nothing is waiting to be sent")
                    or string.format(_("Send waiting notes now (%d)"), waiting)
            end,
            enabled_func=function() return #Arena.waiting() > 0 and Arena.config() ~= nil end,
            keep_menu_open=true,
            callback=function(touchmenu)
                local Sync = require("arena_readings/sync")
                require("ui/network/manager"):runWhenOnline(function()
                    local started = Sync.pushInBackground(function(result, left)
                        UIManager:show(InfoMessage:new{ timeout=6, text=string.format(_("%d sent to Are.na, %d still waiting."),
                            type(result) == "table" and result.sent or 0, left or 0)
                            .. (type(result) == "table" and result.error and ("\n" .. result.error) or "") })
                        if touchmenu then touchmenu:updateItems() end
                    end)
                    if not started then
                        UIManager:show(InfoMessage:new{ timeout=4, text=_("Nothing was sent: the device is offline, or a send is already running.") })
                    end
                end)
            end,
        },
        {
            text=_("How it works"),
            keep_menu_open=true,
            callback=function()
                UIManager:show(InfoMessage:new{ text=_("Links you save to your readings channel appear in the reading list; Refresh fetches their text. A page that cannot be fetched is asked for from the Wayback Machine and archive.ph, which then learn its address.\n\nHighlights and notes you make in a reading are saved on this device straight away and added to that article in Are.na as comments when the device is online. Anyone who can see the article on Are.na can see its comments: keep the channel private if your notes are.") })
            end,
        },
        {
            text=_("About"),
            keep_menu_open=true,
            callback=function()
                local meta = dofile(plugin.path .. "/_meta.lua")
                UIManager:show(InfoMessage:new{ text="Are.na Readings " .. tostring(meta.version) .. "\n\n"
                    .. _("Tested by its author on one Kobo Libra Colour only. Expect rough edges on other devices.") })
            end,
        },
    }
end

return M
