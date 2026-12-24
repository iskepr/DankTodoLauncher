.pragma library

var GENERAL_ID = "general"
var GENERAL_NAME = "عام"
var DASHES = ["-", "\u2013", "\u2014", "\u2212"]

// توحيد العربي: تشكيل، همزات، تاء مربوطة، مسافات
function normalize(text) {
    if (text === undefined || text === null)
        return ""
    var s = String(text)
    s = s.replace(/[\u064B-\u0652\u0670\u0640\u200B-\u200F\uFEFF]/g, "")
    s = s.replace(/[\u0623\u0625\u0622\u0671]/g, "\u0627")
    s = s.replace(/\u0629/g, "\u0647")
    s = s.replace(/\u0649/g, "\u064A")
    s = s.replace(/\u0624/g, "\u0648")
    s = s.replace(/\u0626/g, "\u064A")
    s = s.replace(/[\s\u00A0]+/g, " ")
    return s.trim().toLowerCase()
}

function asList(value) {
    if (typeof value === "string")
        return value.split(",")
    if (!value || typeof value !== "object" || typeof value.length !== "number")
        return []
    return value
}

function aliasList(value) {
    var out = []
    value = asList(value)
    for (var i = 0; i < value.length; i++) {
        var alias = String(value[i] === undefined || value[i] === null ? "" : value[i]).trim()
        if (alias !== "")
            out.push(alias)
    }
    return out
}

function foldersFrom(value) {
    var raw = value
    if (typeof raw === "string") {
        try {
            raw = JSON.parse(raw)
        } catch (e) {
            raw = []
        }
    }
    if (!raw || typeof raw !== "object" || typeof raw.length !== "number")
        raw = []
    var out = []
    for (var i = 0; i < raw.length; i++) {
        var item = raw[i] || {}
        var name = String(item.name === undefined || item.name === null ? "" : item.name).trim()
        if (name === "")
            continue
        out.push({
            id: String(item.id || "f" + i),
            name: name,
            aliases: aliasList(item.aliases),
            path: String(item.path === undefined || item.path === null ? "" : item.path).trim()
        })
    }
    for (var j = 0; j < out.length; j++) {
        if (out[j].id === GENERAL_ID)
            return out
    }
    out.unshift({ id: GENERAL_ID, name: GENERAL_NAME, aliases: [], path: "" })
    return out
}

// فولدر المهمة: فولدرها لو لسه موجود، وإلا العام (فولدر اتشال)
function folderIdOf(folderId, folders) {
    var id = folderId === undefined || folderId === null || folderId === "" ? GENERAL_ID : String(folderId)
    var list = folders && typeof folders.length === "number" ? folders : []
    for (var i = 0; i < list.length; i++) {
        if (list[i] && String(list[i].id) === id)
            return id
    }
    return GENERAL_ID
}

function isDash(char) {
    return DASHES.indexOf(char) !== -1
}

// آخر شرطة بمسافة حواليها هي الفاصل، فالشرطة اللي جوّه الاسم بتفضل في الاسم
function splitSuffix(text) {
    var raw = String(text === undefined || text === null ? "" : text)
    var cut = -1
    for (var i = raw.length - 1; i > 0; i--) {
        if (!isDash(raw.charAt(i)))
            continue
        if (!/\s/.test(raw.charAt(i - 1)) && !/\s/.test(raw.charAt(i + 1)))
            continue
        cut = i
        break
    }
    if (cut === -1)
        return { text: raw.trim(), suffix: "" }
    var head = raw.substring(0, cut).trim()
    var tail = raw.substring(cut + 1).trim()
    if (head === "" || tail === "")
        return { text: raw.trim(), suffix: "" }
    return { text: head, suffix: tail }
}

function namesOf(list) {
    var out = []
    for (var i = 0; i < list.length; i++)
        out.push(list[i].name)
    return out
}

function startsWith(folder, char) {
    if (normalize(folder.name).indexOf(char) === 0)
        return true
    for (var i = 0; i < folder.aliases.length; i++) {
        if (normalize(folder.aliases[i]).indexOf(char) === 0)
            return true
    }
    return false
}

function resolve(suffix, folders) {
    var wanted = normalize(suffix)
    var list = foldersFrom(folders)
    if (wanted === "")
        return { status: "none", folderId: null, candidates: [] }

    var exact = []
    for (var i = 0; i < list.length; i++) {
        if (normalize(list[i].name) === wanted)
            exact.push(list[i])
    }
    if (exact.length === 0) {
        for (var j = 0; j < list.length; j++) {
            for (var k = 0; k < list[j].aliases.length; k++) {
                if (normalize(list[j].aliases[k]) === wanted) {
                    exact.push(list[j])
                    break
                }
            }
        }
    }
    if (exact.length === 1)
        return { status: "match", folderId: exact[0].id, candidates: namesOf(exact) }
    if (exact.length > 1)
        return { status: "ambiguous", folderId: null, candidates: namesOf(exact) }

    if (wanted.length === 1) {
        var starts = []
        for (var m = 0; m < list.length; m++) {
            if (startsWith(list[m], wanted))
                starts.push(list[m])
        }
        if (starts.length === 1)
            return { status: "match", folderId: starts[0].id, candidates: namesOf(starts) }
        if (starts.length > 1)
            return { status: "ambiguous", folderId: null, candidates: namesOf(starts) }
    }

    return { status: "unknown", folderId: null, candidates: [] }
}

function route(text, folders) {
    var parts = splitSuffix(text)
    var found = resolve(parts.suffix, folders)
    var matched = found.status === "match"
    return {
        text: matched ? parts.text : String(text === undefined || text === null ? "" : text).trim(),
        suffix: parts.suffix,
        status: found.status,
        folderId: matched ? found.folderId : GENERAL_ID,
        candidates: found.candidates
    }
}
