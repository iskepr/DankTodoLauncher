import QtQuick
import Quickshell
import Quickshell.Io
import "FolderRouter.js" as Router
import "VaultStore.js" as Store

// طبقة الملفات: قراءة وكتابة مسارات الڤولت بأوامر شل قصيرة
QtObject {
    id: vault

    property string vaultPath: ""
    property string subfolder: "Tasks"
    property var folders: []

    property var queue: []
    property var job: null
    property string out: ""
    property string err: ""

    function home(path) {
        var h = Quickshell.env("HOME") || ""
        return String(path === undefined || path === null ? "" : path).replace(/^~\//, h + "/")
    }

    function pathFor(folder) {
        return home(Store.filePath(vaultPath, subfolder, folder))
    }

    // مجلد الملف جوّه الڤولت؟ ساعتها نعمله لو مش موجود
    function canCreate(folder) {
        return Store.inside(Store.filePath(vaultPath, subfolder, folder), vaultPath)
    }

    function run(argv, cb) {
        queue.push({
            argv: argv,
            cb: cb
        })
        pump()
    }

    function pump() {
        if (job || queue.length === 0)
            return
        job = queue.shift()
        out = ""
        err = ""
        proc.command = job.argv
        proc.running = true
    }

    property Process proc: Process {
        id: proc
        stdout: StdioCollector {
            waitForEnd: false
            onStreamFinished: vault.out = text
        }
        stderr: StdioCollector {
            waitForEnd: false
            onStreamFinished: vault.err = text
        }
        onExited: function (code) {
            var current = vault.job
            vault.job = null
            if (current && current.cb)
                current.cb(code, vault.out, vault.err)
            vault.pump()
        }
    }

    // list = [{ id, path }]
    function readAll(list, cb) {
        if (!list || list.length === 0) {
            cb({})
            return
        }
        var argv = ["sh", "-c", Store.READ_SCRIPT, "sh"]
        for (var i = 0; i < list.length; i++)
            argv.push(list[i].path)
        run(argv, function (code, output) {
            cb(Store.parseRecords(output))
        })
    }

    // مسار الڤولت لازم يكون مجلد موجود وقابل للكتابة
    function checkDir(path, cb) {
        run(["sh", "-c", Store.DIR_SCRIPT, "sh", home(path)], function (code) {
            cb(code)
        })
    }

    function check(paths, cb) {
        if (!paths || paths.length === 0) {
            cb({})
            return
        }
        var argv = ["sh", "-c", Store.CHECK_SCRIPT, "sh"]
        for (var i = 0; i < paths.length; i++)
            argv.push(paths[i])
        run(argv, function (code, output) {
            cb(Store.parseCheck(output))
        })
    }

    function write(path, content, mk, cb) {
        run(["sh", "-c", Store.WRITE_SCRIPT, "sh", path, Store.base64(content), mk ? "1" : "0"], cb)
    }
}
