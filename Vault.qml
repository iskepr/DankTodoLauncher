import QtQuick
import Quickshell
import Quickshell.Io
import "FolderRouter.js" as Router
import "VaultStore.js" as Store

// طبقة الملفات: القراءة والكتابة بأوامر شل قصيرة، كلها جوّه الڤولت
QtObject {
    id: vault

    property string vaultPath: ""
    property string subfolder: "Tasks"
    property var folders: []

    property var queue: []
    property var job: null
    property string out: ""
    property string err: ""

    function homeRoot() {
        return Quickshell.env("HOME") || "";
    }

    function rootPath() {
        return Store.normalize(Store.expandHome(vaultPath, homeRoot()));
    }

    function pathFor(folder) {
        return Store.filePath(vaultPath, subfolder, folder, homeRoot());
    }

    function canCreatePath(path) {
        return Store.inside(path, rootPath());
    }

    // مجلد الملف جوّه الڤولت؟ ساعتها نعمله لو مش موجود
    function canCreate(folder) {
        return canCreatePath(pathFor(folder));
    }

    // كل عمليات الڤولت (قراءة/كتابة/نقل/أرشفة) بتمنع أي مسار برّه الڤولت
    property var io: Store.io(function (argv, cb) {
        vault.run(argv, cb);
    }, vaultPath, homeRoot())

    function run(argv, cb) {
        queue.push({
            argv: argv,
            cb: cb
        });
        pump();
    }

    // نفس عمليات io، بأسماء مباشرة للنداء من QML
    function readAll(list, cb) {
        io.readAll(list, cb);
    }

    function checkDir(path, cb) {
        io.checkDir(path, cb);
    }

    function check(paths, cb) {
        io.check(paths, cb);
    }

    function write(path, content, mk, cb) {
        io.write(path, content, mk, cb);
    }

    function rename(from, to, cb) {
        io.rename(from, to, cb);
    }

    function retire(path, cb) {
        io.retire(path, cb);
    }

    function pump() {
        if (job || queue.length === 0)
            return;
        job = queue.shift();
        out = "";
        err = "";
        proc.command = job.argv;
        proc.running = true;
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
            var current = vault.job;
            vault.job = null;
            if (current && current.cb)
                current.cb(code, vault.out, vault.err);
            vault.pump();
        }
    }
}
