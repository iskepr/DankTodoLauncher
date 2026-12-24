.pragma library

// مسارات ملفات المهام وصيغة أوبسيديان

// سجل لكل ملف: 0 مقروء، 1 موجود ومش مقروء (أو مش ملف عادي)، 2 مش موجود
var READ_SCRIPT = 'for f in "$@"; do if [ -f "$f" ] && [ -r "$f" ]; then printf "\\0360\\037%s\\037" "$f"; cat -- "$f"; elif [ -e "$f" ]; then printf "\\0361\\037%s\\037" "$f"; else printf "\\0362\\037%s\\037" "$f"; fi; done'

var CHECK_SCRIPT = 'for p in "$@"; do if [ -e "$p" ]; then if [ -f "$p" ] && [ -r "$p" ] && [ -w "$p" ]; then printf "%s\\tok\\n" "$p"; else printf "%s\\tro\\n" "$p"; fi; else d=$(dirname -- "$p"); if [ ! -d "$d" ]; then printf "%s\\tnodir\\n" "$p"; elif [ -w "$d" ] && [ -x "$d" ]; then printf "%s\\tnew\\n" "$p"; else printf "%s\\tdirro\\n" "$p"; fi; fi; done'

// مجلد الڤولت لازم يتقرا ويتكتب ويتدخل جواه
var DIR_SCRIPT = '[ -d "$1" ] || exit 3; [ -w "$1" ] || exit 4; [ -x "$1" ] || exit 4; exit 0'

// كتابة ذرية: نسخة احتياطية أول مرة، وبعدين tmp + rename
var WRITE_SCRIPT = 'p=$1; b64=$2; mk=$3; d=$(dirname -- "$p"); if [ ! -d "$d" ]; then [ "$mk" = "1" ] || { echo "المجلد مش موجود: $d" >&2; exit 3; }; mkdir -p -- "$d" 2>&1 || { echo "مقدرتش أعمل المجلد: $d" >&2; exit 3; }; fi; [ -w "$d" ] || { echo "المجلد مش قابل للكتابة: $d" >&2; exit 3; }; if [ -e "$p" ]; then [ -f "$p" ] || { echo "مش ملف عادي: $p" >&2; exit 4; }; [ -w "$p" ] || { echo "الملف مش قابل للكتابة: $p" >&2; exit 4; }; [ -e "$p.bak" ] || cp -- "$p" "$p.bak" 2>&1 || { echo "النسخة الاحتياطية فشلت: $p.bak" >&2; exit 5; }; fi; printf "%s" "$b64" | base64 -d > "$p.tmp" 2>&1 || { rm -f -- "$p.tmp"; echo "الكتابة فشلت: $p" >&2; exit 4; }; mv -f -- "$p.tmp" "$p" 2>&1 || { rm -f -- "$p.tmp"; echo "النقل فشل: $p" >&2; exit 4; }'

// نقل ملف (تغيير اسم الفولدر): المصدر ملف عادي بس، وممنوع نكتب فوق ملف موجود
var RENAME_SCRIPT = 's=$1; d=$2; [ -e "$s" ] || exit 0; [ -f "$s" ] || exit 4; [ -e "$d" ] && exit 6; mv -f -- "$s" "$d" 2>&1 || exit 5; [ -e "$d" ] || exit 7; exit 0'

// أرشفة ملف فولدر اتشال بعد ما مهامه اتنقلت: المصدر ملف عادي بس
var RETIRE_SCRIPT = 'p=$1; t=$p.removed; [ -e "$p" ] || exit 0; [ -f "$p" ] || exit 4; [ -e "$t" ] && exit 8; mv -f -- "$p" "$t" 2>&1 || exit 5; [ -e "$t" ] || exit 7; exit 0'

var TASK = /^\s*[-*+]\s+\[([ xX])\]\s+(.*)$/
var DONE_DATE = /(?:\s*✅\s*(\d{4}-\d{2}-\d{2}))\s*$/

function str(value) {
    return String(value === undefined || value === null ? "" : value)
}

function sanitize(name) {
    return str(name).replace(/[\/\\:*?"<>|]/g, "").trim()
}

function isAbsolute(path) {
    return /^(\/|~\/)/.test(str(path).trim())
}

function expandHome(path, home) {
    var p = str(path).trim()
    var h = str(home).replace(/\/+$/, "")
    if (p === "~")
        return h
    if (p.indexOf("~/") === 0)
        return h + p.substring(1)
    return p
}

// بنلغي . و.. قبل أي مقارنة، عشان مسار فيه .. ميتحسبش جوّه الڤولت
function normalize(path) {
    var p = str(path).trim()
    var abs = p.charAt(0) === "/"
    var parts = p.split("/")
    var out = []
    for (var i = 0; i < parts.length; i++) {
        var seg = parts[i]
        if (seg === "" || seg === ".")
            continue
        if (seg === "..") {
            if (out.length > 0 && out[out.length - 1] !== "..")
                out.pop()
            else if (!abs)
                out.push("..")
            continue
        }
        out.push(seg)
    }
    return (abs ? "/" : "") + out.join("/")
}

// مسار الملف: مسار الفولدر لو مكتوب، وإلا مجلد المهام + اسم الفولدر
function filePath(vaultPath, subfolder, folder, home) {
    var base = normalize(expandHome(vaultPath, home)).replace(/\/+$/, "")
    var custom = str(folder && folder.path).trim()
    if (custom !== "")
        return isAbsolute(custom) ? normalize(expandHome(custom, home)) : normalize(base + "/" + custom)
    var sub = str(subfolder).trim().replace(/^\/+|\/+$/g, "")
    var name = sanitize(folder ? folder.name : "")
    if (name === "")
        name = "tasks"
    return normalize(base + (sub === "" ? "" : "/" + sub) + "/" + name + ".md")
}

// الملف جوّه الڤولت؟ المسارين لازم يكونوا متطبعين ومتوسّعين
function inside(path, vaultPath) {
    var base = normalize(vaultPath)
    if (base === "")
        return false
    var p = normalize(path)
    if (base === "/")
        return p.charAt(0) === "/"
    return p === base || p.indexOf(base + "/") === 0
}

function parse(text, folderId) {
    var lines = str(text).split("\n")
    var out = []
    for (var i = 0; i < lines.length; i++) {
        var m = TASK.exec(lines[i])
        if (!m)
            continue
        var body = m[2]
        var done = m[1].toLowerCase() === "x"
        var date = null
        // التاريخ جزء من المهمة المكتملة بس، مهمة لسه مفتوحة بتفضل بنصها
        if (done) {
            var d = DONE_DATE.exec(body)
            if (d) {
                date = d[1]
                body = body.replace(DONE_DATE, "")
            }
        }
        out.push({
            id: String(folderId) + ":" + i,
            index: i,
            text: body.trim(),
            done: done,
            completionDate: date,
            folder: String(folderId)
        })
    }
    return out
}

// المهمة اللي بتتحسب في القايمة: مش مكتملة وعندها نص
function isPending(task) {
    return !!task && !task.done && str(task.text).trim() !== ""
}

function taskLine(text, done, date) {
    var body = str(text).trim()
    return "- [" + (done ? "x" : " ") + "] " + body + (done && date ? " ✅ " + date : "")
}

function appendTask(text, taskText, done, date) {
    var body = str(text)
    if (body !== "" && body.charAt(body.length - 1) !== "\n")
        body += "\n"
    return body + taskLine(taskText, done, date) + "\n"
}

function setLine(text, index, line) {
    var lines = str(text).split("\n")
    if (index < 0 || index >= lines.length)
        return null
    lines[index] = line
    return lines.join("\n")
}

function removeIndexes(text, indexes) {
    var lines = str(text).split("\n")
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
    var parts = str(out).split("\u001e")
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
    var lines = str(out).split("\n")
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
    var s = str(text)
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

function keyOf(text, done) {
    return str(text).trim() + "\u0000" + (done ? "1" : "0")
}

function tally(tasks) {
    var map = {}
    for (var i = 0; i < tasks.length; i++) {
        var key = keyOf(tasks[i].text, tasks[i].done)
        map[key] = (map[key] || 0) + 1
    }
    return map
}

// دمج مهام التخزين القديم: بنضيف الناقص، وبنحافظ على التكرار (مهمتين بنفس النص = سطرين)
function mergeText(text, oldTasks) {
    var body = str(text)
    var need = {}
    for (var i = 0; i < oldTasks.length; i++) {
        var task = oldTasks[i] || {}
        var taskText = str(task.text).trim()
        if (taskText === "")
            continue
        var done = !!task.done
        var key = keyOf(taskText, done)
        need[key] = (need[key] || 0) + 1
        var have = tally(parse(body, ""))
        if ((have[key] || 0) >= need[key])
            continue
        body = appendTask(body, taskText, done, done ? (task.completionDate || today()) : null)
    }
    return body
}

function missingTexts(text, oldTasks) {
    var have = tally(parse(text, ""))
    var need = {}
    var out = []
    for (var i = 0; i < oldTasks.length; i++) {
        var task = oldTasks[i] || {}
        var taskText = str(task.text).trim()
        if (taskText === "")
            continue
        var done = !!task.done
        var key = keyOf(taskText, done)
        need[key] = (need[key] || 0) + 1
        if ((have[key] || 0) >= need[key])
            continue
        out.push(taskText)
    }
    return out
}

// ---------- تنفيذ الأوامر ----------

// run(argv, cb(code, out, err))، وكل العمليات بتمنع أي مسار برّه الڤولت
function io(run, vaultPath, home) {
    var root = normalize(expandHome(vaultPath, home))

    function blocked(path) {
        return !inside(path, root)
    }

    function shell(script, args, cb) {
        run(["sh", "-c", script, "sh"].concat(args), cb)
    }

    function merge(map, records) {
        for (var key in map)
            records[key] = map[key]
        return records
    }

    return {
        root: root,
        blocked: blocked,
        canCreate: function (path) {
            return !blocked(path)
        },
        pathFor: function (subfolder, folder) {
            return filePath(vaultPath, subfolder, folder, home)
        },
        // مسار الڤولت لازم يكون مجلد موجود وقابل للكتابة والدخول
        checkDir: function (path, cb) {
            var dir = expandHome(path, home)
            if (!inside(dir, root)) {
                cb(3)
                return
            }
            shell(DIR_SCRIPT, [dir], function (code) {
                cb(code)
            })
        },
        check: function (paths, cb) {
            var argv = []
            var map = {}
            for (var i = 0; i < paths.length; i++) {
                if (blocked(paths[i]))
                    map[paths[i]] = "outside"
                else
                    argv.push(paths[i])
            }
            if (argv.length === 0) {
                cb(map)
                return
            }
            shell(CHECK_SCRIPT, argv, function (code, out) {
                cb(merge(map, parseCheck(out)))
            })
        },
        // map[path] = { status: ok | unreadable | missing }، وبرّه الڤولت = unreadable
        readAll: function (list, cb) {
            if (!list || list.length === 0) {
                cb({}, 0)
                return
            }
            var argv = []
            var map = {}
            for (var i = 0; i < list.length; i++) {
                if (blocked(list[i].path))
                    map[list[i].path] = {
                        status: "unreadable",
                        text: ""
                    }
                else
                    argv.push(list[i].path)
            }
            if (argv.length === 0) {
                cb(map, 0)
                return
            }
            shell(READ_SCRIPT, argv, function (code, out) {
                if (code !== 0) {
                    cb(null, code)
                    return
                }
                cb(merge(map, parseRecords(out)), 0)
            })
        },
        write: function (path, content, mk, cb) {
            if (blocked(path)) {
                cb(3, "", "المسار برّه الڤولت")
                return
            }
            shell(WRITE_SCRIPT, [path, base64(content), mk ? "1" : "0"], cb)
        },
        rename: function (from, to, cb) {
            if (blocked(from) || blocked(to)) {
                cb(3, "", "المسار برّه الڤولت")
                return
            }
            shell(RENAME_SCRIPT, [from, to], cb)
        },
        retire: function (path, cb) {
            if (blocked(path)) {
                cb(3, "", "المسار برّه الڤولت")
                return
            }
            shell(RETIRE_SCRIPT, [path], cb)
        }
    }
}

// ---------- قرار الكتابة ----------

// ممنوع نكتب قبل قراءة ناجحة للملف نفسه
function writeGate(state, folderId) {
    var s = state || {}
    if (!s.ready)
        return "notReady"
    if (s.errors && s.errors[folderId])
        return "unreadable"
    if (!s.contents || s.contents[folderId] === undefined)
        return "notLoaded"
    return ""
}

// ---------- عمليات على الڤولت (io = Vault.qml.io) ----------

function groupByPath(entries) {
    var groups = {}
    var order = []
    for (var i = 0; i < entries.length; i++) {
        var entry = entries[i] || {}
        var path = str(entry.path)
        if (path === "")
            continue
        if (groups[path] === undefined) {
            groups[path] = []
            order.push(path)
        }
        groups[path] = groups[path].concat(entry.tasks || [])
    }
    return {
        order: order,
        groups: groups
    }
}

// استيراد: قراءة، دمج، كتابة واحدة واحدة، تحقق، وبعد كده بس بيقول نجح
function importTasks(io, entries, done) {
    var grouped = groupByPath(entries)
    if (grouped.order.length === 0) {
        done({
            ok: true,
            count: 0
        })
        return
    }
    var list = []
    var total = 0
    for (var i = 0; i < grouped.order.length; i++) {
        list.push({
            id: String(i),
            path: grouped.order[i]
        })
        total += grouped.groups[grouped.order[i]].length
    }

    function verify() {
        io.readAll(list, function (after, code) {
            if (code !== 0 || !after) {
                done({
                    ok: false,
                    error: "verify"
                })
                return
            }
            var missing = []
            for (var i = 0; i < grouped.order.length; i++) {
                var path = grouped.order[i]
                var rec = after[path]
                missing = missing.concat(missingTexts(rec && rec.status === "ok" ? rec.text : "", grouped.groups[path]))
            }
            if (missing.length > 0) {
                done({
                    ok: false,
                    error: "verify",
                    missing: missing
                })
                return
            }
            done({
                ok: true,
                count: total
            })
        })
    }

    io.readAll(list, function (map, code) {
        if (code !== 0 || !map) {
            done({
                ok: false,
                error: "read"
            })
            return
        }
        var writes = []
        for (var i = 0; i < grouped.order.length; i++) {
            var path = grouped.order[i]
            var rec = map[path]
            if (rec && rec.status === "unreadable") {
                done({
                    ok: false,
                    error: "unreadable",
                    path: path
                })
                return
            }
            var text = rec && rec.status === "ok" ? rec.text : ""
            var merged = mergeText(text, grouped.groups[path])
            if (merged !== text)
                writes.push({
                    path: path,
                    content: merged
                })
        }

        function step(at) {
            if (at >= writes.length) {
                verify()
                return
            }
            var write = writes[at]
            io.write(write.path, write.content, io.canCreate(write.path), function (wcode) {
                if (wcode !== 0) {
                    done({
                        ok: false,
                        error: "write",
                        path: write.path
                    })
                    return
                }
                step(at + 1)
            })
        }

        step(0)
    })
}

// شيل فولدر: مهامه بتنتقل لملف عام، والملف القديم بيتأرشف، وبعد التحقق بس
function mergeFolder(io, fromPath, toPath, done) {
    if (fromPath === toPath) {
        done({
            ok: true,
            empty: true
        })
        return
    }
    io.readAll([{
        id: "from",
        path: fromPath
    }, {
        id: "to",
        path: toPath
    }], function (map, code) {
        if (code !== 0 || !map) {
            done({
                ok: false,
                error: "read"
            })
            return
        }
        var from = map[fromPath]
        var to = map[toPath]
        if (!from || from.status === "unreadable") {
            done({
                ok: false,
                error: "unreadable",
                path: fromPath
            })
            return
        }
        if (!to || to.status === "unreadable") {
            done({
                ok: false,
                error: "unreadable",
                path: toPath
            })
            return
        }
        var tasks = parse(from.text || "", "")
        if (tasks.length === 0) {
            done({
                ok: true,
                empty: true
            })
            return
        }
        var merged = mergeText(to.text || "", tasks)
        io.write(toPath, merged, io.canCreate(toPath), function (wcode) {
            if (wcode !== 0) {
                done({
                    ok: false,
                    error: "write",
                    path: toPath
                })
                return
            }
            io.readAll([{
                id: "to",
                path: toPath
            }], function (after, acode) {
                var rec = after ? after[toPath] : null
                var missing = missingTexts(acode === 0 && rec && rec.status === "ok" ? rec.text : "", tasks)
                if (missing.length > 0) {
                    done({
                        ok: false,
                        error: "verify",
                        missing: missing
                    })
                    return
                }
                io.retire(fromPath, function (rcode) {
                    done({
                        ok: true,
                        count: tasks.length,
                        retired: rcode === 0
                    })
                })
            })
        })
    })
}
