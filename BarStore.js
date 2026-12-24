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
    var result = { text: "", folderName: "", folderId: "", count: 0, picked: false }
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
        if (!result.picked && pending.length > 0) {
            result.picked = true
            result.text = String(pending[0].text === undefined || pending[0].text === null ? "" : pending[0].text)
            result.folderName = String(list.name === undefined || list.name === null ? "" : list.name)
            result.folderId = String(list.id)
        }
    }
    return result
}

// قص آمن: بنعد الحروف الكاملة (grapheme) مش خلايا UTF-16
function isMark(code) {
    return (code >= 0x0300 && code <= 0x036F) || (code >= 0x0483 && code <= 0x0489) ||
        (code >= 0x0591 && code <= 0x05C7) || (code >= 0x0610 && code <= 0x061A) ||
        (code >= 0x064B && code <= 0x065F) || (code >= 0x0670 && code <= 0x0670) ||
        (code >= 0x06D6 && code <= 0x06DC) || (code >= 0x0900 && code <= 0x0903) ||
        (code >= 0x093A && code <= 0x094F) || (code >= 0x1AB0 && code <= 0x1AFF) ||
        (code >= 0x1DC0 && code <= 0x1DFF) || (code >= 0x20D0 && code <= 0x20F0) ||
        (code >= 0xFE00 && code <= 0xFE0F) || (code >= 0xFE20 && code <= 0xFE2F) ||
        (code >= 0x1F3FB && code <= 0x1F3FF) || (code >= 0xE0020 && code <= 0xE007F) ||
        code === 0x20E3
}

function isWide(code) {
    return code >= 0xD800 && code <= 0xDBFF
}

// عدد خلايا UTF-16 لحرف كامل واحد من الموضع i
function clusterAt(value, i) {
    var code = value.charCodeAt(i)
    var j = i + (isWide(code) ? 2 : 1)
    var point = isWide(code) ? 0x10000 + ((code - 0xD800) << 10) + (value.charCodeAt(i + 1) - 0xDC00) : code
    // علم = إيموجيين إقليميين ورا بعض
    if (point >= 0x1F1E6 && point <= 0x1F1FF && j + 1 < value.length) {
        var next = value.charCodeAt(j)
        var nextPoint = isWide(next) ? 0x10000 + ((next - 0xD800) << 10) + (value.charCodeAt(j + 1) - 0xDC00) : 0
        if (nextPoint >= 0x1F1E6 && nextPoint <= 0x1F1FF)
            j += 2
    }
    while (j < value.length) {
        var c = value.charCodeAt(j)
        if (c === 0x200D) {
            // ZWJ: بنشيله هو واللي بعده، فالإيموجي المركّب يفضل حرف واحد
            j += 1
            if (j < value.length)
                j += isWide(value.charCodeAt(j)) ? 2 : 1
            continue
        }
        var cp = isWide(c) && j + 1 < value.length ? 0x10000 + ((c - 0xD800) << 10) + (value.charCodeAt(j + 1) - 0xDC00) : c
        if (isMark(cp)) {
            j += isWide(c) ? 2 : 1
            continue
        }
        break
    }
    return j - i
}

function units(value) {
    var text = String(value === undefined || value === null ? "" : value)
    var count = 0
    var i = 0
    while (i < text.length) {
        i += clusterAt(text, i)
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
        var step = clusterAt(value, i)
        out += value.substr(i, step)
        i += step
        count++
    }
    return out.replace(/\s+$/, "") + "…"
}
