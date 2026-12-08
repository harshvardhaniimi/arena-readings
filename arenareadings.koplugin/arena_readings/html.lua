-- SPDX-License-Identifier: AGPL-3.0-or-later
-- Dates, keys and the HTML of a saved article: page text is reduced to a
-- small set of plain tags and wrapped as a file KOReader opens like a book.
local M = {}
local function text(v)
    if type(v) == "string" then return v end
    if type(v) ~= "table" then return "" end
    if type(v[1]) == "table" then return text(v[1]) end
    local parts = {}
    for _, part in ipairs(v) do
        if type(part) == "string" then parts[#parts+1] = part end
    end
    return table.concat(parts)
end

local function list(v)
    if type(v) ~= "table" then return {} end
    if v[1] == nil or type(v[1]) ~= "table" then return { v } end
    return v
end

-- Cap text without splitting a UTF-8 character.
local function cut(s, limit)
    if #s <= limit then return s end
    return (s:sub(1, limit):gsub("[\192-\255][\128-\191]*$", ""))
end

local function oneLine(s, limit)
    s = text(s):gsub("<[^>]*>", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local shortened = cut(s, limit or 300)
    return shortened ~= s and shortened .. "…" or s
end

local MONTHS = { jan=1, feb=2, mar=3, apr=4, may=5, jun=6, jul=7, aug=8, sep=9, oct=10, nov=11, dec=12 }
local MONTH_NAMES = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

-- Seconds since 1970 for a UTC date, without the C library's time zone.
local function utc(y, m, d, hh, mm, ss)
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if not (y and m and d) or m < 1 or m > 12 or d < 1 or d > 31 or y < 1970 or y > 9999 then return nil end
    if m <= 2 then y, m = y - 1, m + 12 end
    local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
        + math.floor((153 * (m - 3) + 2) / 5) + d - 719469
    return days * 86400 + (tonumber(hh) or 0) * 3600 + (tonumber(mm) or 0) * 60 + (tonumber(ss) or 0)
end

-- "Mon, 07 Dec 2026 18:36:06 GMT" (RSS) or "2026-12-07T18:36:06Z" (Atom).
-- The zone is ignored: dates only order the list and show a day.
function M.parseDate(v)
    local s = text(v):sub(1, 64)
    local d, mon, y, hh, mm, ss = s:match("(%d%d?)%s+(%a%a%a)%a*%s+(%d%d%d%d)%s+(%d%d?):(%d%d):?(%d*)")
    if d then return utc(y, MONTHS[mon:lower()], d, hh, mm, ss) end
    y, mon, d, hh, mm, ss = s:match("^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)[Tt ](%d%d):(%d%d):?(%d*)")
    if y then return utc(y, mon, d, hh, mm, ss) end
    y, mon, d = s:match("^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)")
    if y then return utc(y, mon, d) end
    d, mon, y = s:match("(%d%d?)%s+(%a%a%a)%a*%s+(%d%d%d%d)")
    if d then return utc(y, MONTHS[mon:lower()], d) end
end

-- "7 Dec 2026" for a time from parseDate.
function M.day(t)
    if not t then return nil end
    local days = math.floor(t / 86400) + 719468
    local era = math.floor(days / 146097)
    local doe = days - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    local y = yoe + era * 400 + (m <= 2 and 1 or 0)
    return d .. " " .. MONTH_NAMES[m] .. " " .. y
end

-- A short, stable file name for an article, from its id or address.
function M.key(id)
    local bit = require("bit")
    local a, b = 5381, 52711
    for i = 1, #id do
        local c = id:byte(i)
        a = bit.bxor(bit.tobit(a * 33), c)
        b = bit.tobit(bit.bxor(b, c) * 16777619)
    end
    return bit.tohex(a) .. bit.tohex(b)
end

local KEPT = {}
for name in ("p br hr h1 h2 h3 h4 h5 h6 ul ol li blockquote pre code em i b strong u s sub sup a table thead tbody tfoot "
        .. "tr td th caption div span figure figcaption dl dt dd small cite q del ins mark abbr"):gmatch("%a%w*") do
    KEPT[name] = true
end
-- Elements dropped together with everything inside them.
local DROPPED = {}
for name in ("script style iframe object svg video audio form noscript head template math select textarea button "
        .. "canvas applet frameset"):gmatch("%a+") do
    DROPPED[name] = true
end

-- The article body for KOReader's renderer: text, links and structure only.
-- One pass over the tags: a tag on the list above is written again without
-- its attributes (a link keeps an http or https address), every other tag is
-- left out, and scripts, styles, frames and forms go with their contents.
-- No images (the Kobo is offline when the article is read, and nothing is
-- fetched while reading). Anything left unclosed drops the rest of the text,
-- so hostile markup can neither slip through nor slow the pass down.
function M.cleanHtml(html)
    html = tostring(html or ""):gsub("%z", "")
    local low = html:lower()
    local out, n, pos, len = {}, 0, 1, #html
    while pos <= len do
        local lt = low:find("<", pos, true)
        if not lt then
            n = n + 1; out[n] = html:sub(pos)
            break
        end
        if lt > pos then n = n + 1; out[n] = html:sub(pos, lt - 1) end
        if low:sub(lt, lt + 3) == "<!--" then
            local stop = low:find("-->", lt + 4, true)
            if not stop then break end
            pos = stop + 3
        else
            local gt = low:find(">", lt + 1, true)
            if not gt then break end
            local closing, name = low:match("^<(/?)(%a%w*)", lt)
            if not name then
                local c = low:sub(lt + 1, lt + 1)
                if c == "!" or c == "?" or c == "/" then
                    pos = gt + 1
                else
                    -- A "<" that is text, not a tag.
                    n = n + 1; out[n] = "&lt;"
                    pos = lt + 1
                end
            elseif DROPPED[name] and closing == "" then
                local stop = low:find("</" .. name, gt + 1, true)
                local last = stop and low:find(">", stop, true)
                if not last then break end
                pos = last + 1
            else
                if KEPT[name] then
                    n = n + 1
                    if closing == "/" then
                        out[n] = (name == "br" or name == "hr") and "" or ("</" .. name .. ">")
                    elseif name == "br" or name == "hr" then
                        out[n] = "<" .. name .. "/>"
                    elseif name == "a" then
                        local raw = html:sub(lt, gt)
                        local href = raw:match('[Hh][Rr][Ee][Ff]%s*=%s*"([^"]*)"') or raw:match("[Hh][Rr][Ee][Ff]%s*=%s*'([^']*)'")
                            or raw:match("[Hh][Rr][Ee][Ff]%s*=%s*([^%s>\"']+)")
                        if href and href:match("^[Hh][Tt][Tt][Pp][Ss]?://[^%s%c]+$") then
                            out[n] = '<a href="' .. href:gsub('"', "&quot;"):gsub("<", "&lt;"):gsub(">", "&gt;") .. '">'
                        else
                            out[n] = "<a>"
                        end
                    else
                        out[n] = "<" .. name .. ">"
                    end
                end
                pos = gt + 1
            end
        end
    end
    return table.concat(out)
end

local function escape(s)
    return (tostring(s or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

-- The whole article file: title, a line saying who wrote it, where and when,
-- the article's address, then the cleaned body.
function M.articleHtml(article, feed_name)
    local body = M.cleanHtml(article.html)
    if not body:find("<%a") then
        -- Plain text: keep its paragraphs.
        body = "<p>" .. escape(body):gsub("\r", ""):gsub("\n%s*\n", "</p><p>"):gsub("\n", "<br/>") .. "</p>"
    end
    local by = {}
    if article.author and article.author ~= "" then by[#by+1] = escape(article.author) end
    if feed_name and feed_name ~= "" then by[#by+1] = escape(feed_name) end
    if article.date then by[#by+1] = M.day(article.date) end
    local parts = {
        '<?xml version="1.0" encoding="UTF-8"?>\n<html><head><meta charset="utf-8"/><title>',
        escape(article.title), "</title></head><body>\n<h1>", escape(article.title), "</h1>\n",
    }
    if #by > 0 then parts[#parts+1] = "<p><i>" .. table.concat(by, " · ") .. "</i></p>\n" end
    if article.url then
        parts[#parts+1] = '<p><small><a href="' .. escape(article.url) .. '">' .. escape(article.url) .. "</a></small></p>\n"
    end
    parts[#parts+1] = "<hr/>\n" .. body .. "\n</body></html>\n"
    return table.concat(parts)
end


return M
