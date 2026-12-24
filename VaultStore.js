.pragma library

// مسارات ملفات المهام وصيغة أوبسيديان

var READ_SCRIPT = 'for f in "$@"; do if [ -r "$f" ]; then printf "\\0360\\037%s\\037" "$f"; cat -- "$f"; elif [ -e "$f" ]; then printf "\\0361\\037%s\\037" "$f"; else printf "\\0362\\037%s\\037" "$f"; fi; done'

var CHECK_SCRIPT = 'for p in "$@"; do if [ -e "$p" ]; then if [ -r "$p" ] && [ -w "$p" ]; then printf "%s\\tok\\n" "$p"; else printf "%s\\tro\\n" "$p"; fi; else d=$(dirname -- "$p"); if [ ! -d "$d" ]; then printf "%s\\tnodir\\n" "$p"; elif [ -w "$d" ]; then printf "%s\\tnew\\n" "$p"; else printf "%s\\tdirro\\n" "$p"; fi; fi; done'

var DIR_SCRIPT = '[ -d "$1" ] || exit 3; [ -w "$1" ] || exit 4; exit 0'

var WRITE_SCRIPT = 'p=$1; b64=$2; mk=$3; d=$(dirname -- "$p"); if [ ! -d "$d" ]; then [ "$mk" = "1" ] || { echo "المجلد مش موجود: $d" >&2; exit 3; }; mkdir -p -- "$d" 2>&1 || { echo "مقدرتش أعمل المجلد: $d" >&2; exit 3; }; fi; [ -w "$d" ] || { echo "المجلد مش قابل للكتابة: $d" >&2; exit 3; }; if [ -e "$p" ]; then [ -w "$p" ] || { echo "الملف مش قابل للكتابة: $p" >&2; exit 4; }; [ -e "$p.bak" ] || cp -- "$p" "$p.bak" 2>&1 || { echo "النسخة الاحتياطية فشلت: $p.bak" >&2; exit 5; }; fi; printf "%s" "$b64" | base64 -d > "$p.tmp" 2>&1 || { echo "الكتابة فشلت: $p" >&2; exit 4; }; mv -f -- "$p.tmp" "$p" 2>&1 || { echo "النقل فشل: $p" >&2; exit 4; }'

var TASK = /^\s*[-*+]\s+\[([ xX])\]\s+(.*)$/
var DONE_DATE = /(?:\s*✅\s*(\d{4}-\d{2}-\d{2}))\s*$/

function sanitize(name) {
    return String(name === undefined || name === null ? "" : name).replace(/[\/\\:*?"<>|]/g, "").trim()
}

function isAbsolute(path) {
    return /^(\/|~\/)/.test(String(path || "").trim())
}

// مسار الملف: مسار الفولدر لو مكتوب، وإلا مجلد المهام + اسم الفولدر
function filePath(vaultPath, subfolder, folder) {
    var base = String(vaultPath || "").trim().replace(/\/+$/, "")
    var custom = String((folder && folder.path) || "").trim()
    if (custom !== "")
        return isAbsolute(custom) ? custom : base + "/" + custom.replace(/^\/+/, "")
    var sub = String(subfolder === undefined || subfolder === null ? "" : subfolder).trim().replace(/^\/+|\/+$/g, "")
    return base + (sub === "" ? "" : "/" + sub) + "/" + sanitize(folder ? folder.name : "") + ".md"
}

// الملف جوّه الڤولت؟ بنعمل مجلده لو مش موجود، وغير كده لأ
function inside(path, vaultPath) {
    var base = String(vaultPath || "").trim().replace(/\/+$/, "")
    if (base === "")
        return false
    var p = String(path || "")
    if (p.indexOf("~/") === 0)
        return false
    return p === base || p.indexOf(base + "/") === 0
}

function parse(text, folderId) {
    var lines = String(text === undefined || text === null ? "" : text).split("\n")
    var out = []
    for (var i = 0; i < lines.length; i++) {
        var m = TASK.exec(lines[i])
        if (!m)
            continue
        var body = m[2]
        var date = null
        var d = DONE_DATE.exec(body)
        if (d) {
            date = d[1]
            body = body.replace(DONE_DATE, "")
        }
        out.push({
            id: String(folderId) + ":" + i,
            index: i,
            text: body.trim(),
            done: m[1].toLowerCase() === "x",
            completionDate: date,
            folder: String(folderId)
        })
    }
    return out
}

function taskLine(text, done, date) {
    var body = String(text === undefined || text === null ? "" : text).trim()
    return "- [" + (done ? "x" : " ") + "] " + body + (done && date ? " ✅ " + date : "")
}

function appendTask(text, taskText, done, date) {
    var body = String(text === undefined || text === null ? "" : text)
    if (body !== "" && body.charAt(body.length - 1) !== "\n")
        body += "\n"
    return body + taskLine(taskText, done, date) + "\n"
}

function setLine(text, index, line) {
    var lines = String(text === undefined || text === null ? "" : text).split("\n")
    if (index < 0 || index >= lines.length)
        return null
    lines[index] = line
    return lines.join("\n")
}

function removeIndexes(text, indexes) {
    var lines = String(text === undefined || text === null ? "" : text).split("\n")
    var drop = {}
    for (var i = 0; i < indexes.length; i++)
        drop[indexes[i]] = true
    var out = []
    for (var j = 0; j < lines.length; j++) {
        if (!drop[j])
            out.push(lines[j])
    }
    return out.join("\n")
}

// بنلاقي السطر بالنص لو رقم السطر اتغيّر من تعديل برّه
function locate(tasks, index, expected) {
    var hit = null
    for (var i = 0; i < tasks.length; i++) {
        if (tasks[i].index === index) {
            hit = tasks[i]
            break
        }
    }
    if (hit && (expected === undefined || expected === null || hit.text === expected))
        return hit
    for (var j = 0; j < tasks.length; j++) {
        if (tasks[j].text === expected)
            return tasks[j]
    }
    return null
}

function toggleAt(text, index, expected, today) {
    var hit = locate(parse(text, ""), index, expected)
    if (!hit)
        return null
    var done = !hit.done
    return setLine(text, hit.index, taskLine(hit.text, done, done ? today : null))
}

function removeAt(text, index, expected) {
    var hit = locate(parse(text, ""), index, expected)
    if (!hit)
        return null
    return removeIndexes(text, [hit.index])
}

function today() {
    var d = new Date()
    var mm = ("0" + (d.getMonth() + 1)).slice(-2)
    var dd = ("0" + d.getDate()).slice(-2)
    return d.getFullYear() + "-" + mm + "-" + dd
}

// قراءة رد سكربت القراءة: سجل لكل ملف
function parseRecords(out) {
    var parts = String(out === undefined || out === null ? "" : out).split("\u001e")
    var map = {}
    for (var i = 1; i < parts.length; i++) {
        var chunk = parts[i]
        var first = chunk.indexOf("\u001f")
        if (first < 0)
            continue
        var code = chunk.substring(0, first)
        var rest = chunk.substring(first + 1)
        var second = rest.indexOf("\u001f")
        if (second < 0)
            continue
        var path = rest.substring(0, second)
        map[path] = {
            status: code === "0" ? "ok" : (code === "1" ? "unreadable" : "missing"),
            text: rest.substring(second + 1)
        }
    }
    return map
}

function parseCheck(out) {
    var lines = String(out === undefined || out === null ? "" : out).split("\n")
    var map = {}
    for (var i = 0; i < lines.length; i++) {
        var at = lines[i].lastIndexOf("\t")
        if (at < 1)
            continue
        map[lines[i].substring(0, at)] = lines[i].substring(at + 1).trim()
    }
    return map
}

function utf8(text) {
    var s = String(text === undefined || text === null ? "" : text)
    var out = ""
    for (var i = 0; i < s.length; i++) {
        var c = s.charCodeAt(i)
        if (c < 0x80) {
            out += String.fromCharCode(c)
        } else if (c < 0x800) {
            out += String.fromCharCode(0xc0 | (c >> 6), 0x80 | (c & 63))
        } else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
            var cp = 0x10000 + ((c - 0xd800) << 10) + (s.charCodeAt(++i) - 0xdc00)
            out += String.fromCharCode(0xf0 | (cp >> 18), 0x80 | ((cp >> 12) & 63), 0x80 | ((cp >> 6) & 63), 0x80 | (cp & 63))
        } else {
            out += String.fromCharCode(0xe0 | (c >> 12), 0x80 | ((c >> 6) & 63), 0x80 | (c & 63))
        }
    }
    return out
}

var B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function base64(text) {
    var s = utf8(text)
    var out = ""
    for (var i = 0; i < s.length; i += 3) {
        var a = s.charCodeAt(i)
        var b = i + 1 < s.length ? s.charCodeAt(i + 1) : NaN
        var c = i + 2 < s.length ? s.charCodeAt(i + 2) : NaN
        out += B64.charAt(a >> 2)
        out += B64.charAt(((a & 3) << 4) | (isNaN(b) ? 0 : b >> 4))
        out += isNaN(b) ? "=" : B64.charAt(((b & 15) << 2) | (isNaN(c) ? 0 : c >> 6))
        out += isNaN(c) ? "=" : B64.charAt(c & 63)
    }
    return out
}

// دمج مهام التخزين القديم: بنضيف اللي مش موجود بس
function mergeText(text, oldTasks) {
    var have = parse(text, "")
    var body = String(text === undefined || text === null ? "" : text)
    for (var i = 0; i < oldTasks.length; i++) {
        var task = oldTasks[i] || {}
        var taskText = String(task.text === undefined || task.text === null ? "" : task.text).trim()
        if (taskText === "")
            continue
        var done = !!task.done
        var found = false
        for (var j = 0; j < have.length; j++) {
            if (have[j].text === taskText && have[j].done === done) {
                found = true
                break
            }
        }
        if (found)
            continue
        body = appendTask(body, taskText, done, done ? (task.completionDate || today()) : null)
        have = parse(body, "")
    }
    return body
}

function missingTexts(text, oldTasks) {
    var have = parse(text, "")
    var out = []
    var seen = {}
    for (var i = 0; i < oldTasks.length; i++) {
        var task = oldTasks[i] || {}
        var taskText = String(task.text === undefined || task.text === null ? "" : task.text).trim()
        if (taskText === "")
            continue
        var done = !!task.done
        var found = false
        for (var j = 0; j < have.length; j++) {
            if (have[j].text === taskText && have[j].done === done) {
                found = true
                break
            }
        }
        if (found || seen[taskText + "|" + done])
            continue
        seen[taskText + "|" + done] = true
        out.push(taskText)
    }
    return out
}
