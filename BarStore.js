.pragma library

// اختيار المهمة القادمة للبار بنفس ترتيب اللانشر، وقص النص

function pendingOf(list) {
    var out = []
    for (var i = 0; i < list.length; i++) {
        if (!list[i] || list[i].done)
            continue
        out.push(list[i])
    }
    return out
}

// lists: [{ id, name, tasks }] بترتيب الفولدرات في الإعدادات
// folderId فاضي أو مش معروف = كل الفولدرات
function pick(lists, folderId) {
    var result = { text: "", folderName: "", folderId: "", count: 0 }
    if (!lists || typeof lists.length !== "number")
        return result
    var filter = String(folderId === undefined || folderId === null ? "" : folderId)
    var known = false
    for (var k = 0; k < lists.length; k++) {
        if (lists[k] && String(lists[k].id) === filter)
            known = true
    }
    if (!known)
        filter = ""
    for (var i = 0; i < lists.length; i++) {
        var list = lists[i]
        if (!list)
            continue
        if (filter !== "" && String(list.id) !== filter)
            continue
        var pending = pendingOf(list.tasks || [])
        result.count += pending.length
        if (result.text === "" && pending.length > 0) {
            result.text = String(pending[0].text === undefined || pending[0].text === null ? "" : pending[0].text)
            result.folderName = String(list.name === undefined || list.name === null ? "" : list.name)
            result.folderId = String(list.id)
        }
    }
    return result
}

// قص آمن للـemoji: بنعد الحروف الكاملة مش خلايا UTF-16
function units(value) {
    var count = 0
    var i = 0
    while (i < value.length) {
        var code = value.charCodeAt(i)
        i += (code >= 0xD800 && code <= 0xDBFF) ? 2 : 1
        count++
    }
    return count
}

function shorten(text, max) {
    var value = String(text === undefined || text === null ? "" : text).trim()
    var limit = parseInt(max, 10)
    if (!(limit > 0) || units(value) <= limit)
        return value
    if (limit <= 1)
        return "…"
    var out = ""
    var count = 0
    var i = 0
    while (i < value.length && count < limit - 1) {
        var code = value.charCodeAt(i)
        var step = (code >= 0xD800 && code <= 0xDBFF) ? 2 : 1
        out += value.substr(i, step)
        i += step
        count++
    }
    return out.replace(/\s+$/, "") + "…"
}
