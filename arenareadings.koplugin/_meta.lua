local _ = require("gettext")
return {
    name = "arenareadings",
    fullname = _("Are.na Readings"),
    description = _([[Reads an Are.na channel of saved links as an offline reading list. Refresh fetches each article's text; highlights and notes made while reading are added to the article in Are.na as comments.]]),
    version = "0.1.0",
}
