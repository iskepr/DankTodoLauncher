#!/usr/bin/env node
// اختبارات على ڤولت حقيقي: بنشغّل نفس سكربتات الشل اللي البلجن بيستخدمها
// التشغيل: node tests/vault.test.js
'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');
const vm = require('vm');
const { spawnSync } = require('child_process');

const Store = {};
vm.createContext(Store);
vm.runInContext(
    fs.readFileSync(path.join(__dirname, '..', 'VaultStore.js'), 'utf8').replace(/^\.pragma library\s*/, ''),
    Store
);

// ---------- مساعدات ----------

let passed = 0;
const failures = [];

// كل الڤولتات المؤقتة جوّه مجلد واحد، وبيتشال في الآخر
const SANDBOX = fs.mkdtempSync(path.join(os.tmpdir(), 'dtl-vault-'));
let roots = [];

function tmpRoot() {
    const dir = fs.mkdtempSync(path.join(SANDBOX, 'case-'));
    roots.push(dir);
    return dir;
}

// بنرجّع الصلاحيات عشان المسح يعدّي، وبعدها بنشيل الشجرة
function removeTree(dir) {
    try {
        fs.chmodSync(dir, 0o755);
        for (const name of fs.readdirSync(dir)) {
            const item = path.join(dir, name);
            try {
                if (fs.lstatSync(item).isDirectory())
                    removeTree(item);
                else
                    fs.chmodSync(item, 0o644);
            } catch (error) {}
        }
    } catch (error) {}
    try {
        fs.rmSync(dir, { recursive: true, force: true });
    } catch (error) {}
}

function cleanRoots() {
    for (const dir of roots)
        removeTree(dir);
    roots = [];
}

process.on('exit', function () {
    cleanRoots();
    removeTree(SANDBOX);
});

function check(name, fn) {
    roots = [];
    try {
        fn();
        passed++;
        process.stdout.write('ok   ' + name + '\n');
    } catch (error) {
        failures.push({ name: name, error: error });
        process.stdout.write('FAIL ' + name + '\n     ' + error.message + '\n');
    } finally {
        cleanRoots();
    }
}

function eq(actual, expected, label) {
    const a = JSON.stringify(actual);
    const b = JSON.stringify(expected);
    if (a !== b)
        throw new Error((label || 'value') + ': expected ' + b + ', got ' + a);
}

function ok(condition, label) {
    if (!condition)
        throw new Error(label || 'expected true');
}


function write(file, text) {
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, text, 'utf8');
}

function read(file) {
    return fs.readFileSync(file, 'utf8');
}

function exists(file) {
    return fs.existsSync(file);
}

// نفس الواجهة اللي Vault.qml بيقدمها لـVaultStore (بس التنفيذ هنا بـchild_process)
function makeIo(vaultRoot, home) {
    function run(argv, cb) {
        const result = spawnSync(argv[0], argv.slice(1), { encoding: 'utf8' });
        cb(result.status, result.stdout, result.stderr);
    }
    return Store.io(run, vaultRoot, home || '/home/u');
}

function readSync(io, file) {
    let out = null;
    io.readAll([{ id: 'x', path: file }], function (map) {
        out = map ? map[file] : null;
    });
    return out;
}

function writeSync(io, file, content, mk) {
    let code = null;
    io.write(file, content, mk, function (c) { code = c; });
    return code;
}

function checkDir(dir) {
    return spawnSync('sh', ['-c', Store.DIR_SCRIPT, 'sh', dir], { encoding: 'utf8' }).status;
}

// ---------- المسارات ----------

check('filePath: المسار الافتراضي = مجلد المهام + اسم الفولدر', function () {
    eq(Store.filePath('/v', 'Tasks', { name: 'حضور' }, '/home/u'), '/v/Tasks/حضور.md');
    eq(Store.filePath('/v/', '', { name: 'عام' }, '/home/u'), '/v/عام.md');
});

check('filePath: ~ بتتوسّع قبل المقارنة', function () {
    eq(Store.filePath('~/V', 'Tasks', { name: 'حضور' }, '/home/u'), '/home/u/V/Tasks/حضور.md');
    eq(Store.filePath('/v', 'Tasks', { name: 'x', path: '~/V/a.md' }, '/home/u'), '/home/u/V/a.md');
});

check('inside: مسار فيه .. مرفوض (path traversal)', function () {
    eq(Store.inside('/v/Tasks/a.md', '/v'), true);
    eq(Store.inside('/v/../etc/a.md', '/v'), false);
    eq(Store.inside('/v/Tasks/../../etc/a.md', '/v'), false);
    eq(Store.inside('/v2/a.md', '/v'), false);
    eq(Store.inside('/v', '/v'), true);
});

check('filePath + inside: مسار فولدر نسبي فيه .. بيطلع برّه الڤولت', function () {
    const vault = '/home/u/V';
    const file = Store.filePath(vault, 'Tasks', { name: 'x', path: '../../evil.md' }, '/home/u');
    eq(file, '/home/evil.md');
    eq(Store.inside(file, vault), false);
});

check('inside: مسار ~/ جوّه الڤولت بيتقبل بعد التوسيع', function () {
    const vault = Store.normalize('/home/u/V');
    const file = Store.filePath('~/V', 'Tasks', { name: 'حضور' }, '/home/u');
    eq(Store.inside(file, vault), true);
});

check('sanitize: اسم فيه / أو : مبيبقاش مسار', function () {
    eq(Store.filePath('/v', 'Tasks', { name: '../a/b:c' }, '/h'), '/v/Tasks/..abc.md');
    eq(Store.inside(Store.filePath('/v', 'Tasks', { name: '../a/b:c' }, '/h'), '/v'), true);
});

// ---------- الصيغة ----------

check('parse: التاريخ بيتشال من المكتملة بس', function () {
    const text = '- [x] مذاكرة ✅ 2025-12-18\n- [ ] راجع ✅ 2025-01-01\n';
    const tasks = Store.parse(text, 'f1');
    eq(tasks.length, 2);
    eq(tasks[0].text, 'مذاكرة');
    eq(tasks[0].completionDate, '2025-12-18');
    eq(tasks[1].text, 'راجع ✅ 2025-01-01');
    eq(tasks[1].completionDate, null);
});

check('parse: المؤشرات المختلفة - * + [X]', function () {
    const tasks = Store.parse('* [X] a\n+ [ ] b\n- [x] c\n', 'f');
    eq(tasks.map(function (t) { return t.text + (t.done ? '1' : '0'); }), ['a1', 'b0', 'c1']);
});

check('mergeText: مهمتين بنفس النص بتفضل مهمتين', function () {
    const merged = Store.mergeText('- [ ] شراء حاجة\n', [
        { text: 'شراء حاجة', done: false },
        { text: 'شراء حاجة', done: false }
    ]);
    eq(Store.parse(merged, '').length, 2);
    eq(Store.missingTexts(merged, [
        { text: 'شراء حاجة', done: false },
        { text: 'شراء حاجة', done: false }
    ]), []);
});

check('missingTexts: بتقول الناقص لما التكرار أقل', function () {
    eq(Store.missingTexts('- [ ] أ\n', [{ text: 'أ', done: false }, { text: 'أ', done: false }]), ['أ']);
});

// ---------- الكتابة على ڤولت حقيقي ----------

check('write: أول كتابة بتعمل الملف، وتاني كتابة بتعمل .bak', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'حضور.md');
    fs.mkdirSync(path.join(root, 'Tasks'));

    eq(writeSync(io, file, Store.appendTask('', 'مراجعة محاضرة', false), true), 0);
    eq(read(file), '- [ ] مراجعة محاضرة\n');
    eq(exists(file + '.bak'), false);

    const next = Store.appendTask(read(file), 'تسليم الواجب', false);
    eq(writeSync(io, file, next, true), 0);
    eq(read(file), '- [ ] مراجعة محاضرة\n- [ ] تسليم الواجب\n');
    eq(read(file + '.bak'), '- [ ] مراجعة محاضرة\n');
    eq(exists(file + '.tmp'), false);
});

check('write: مفيش كتابة على ملف مش موجود لو المجلد مش مسموح', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'nope', 'x.md');
    ok(writeSync(io, file, '- [ ] a\n', false) !== 0, 'المفروض يرفض');
    eq(exists(path.join(root, 'nope')), false);
});

check('write: مسار برّه الڤولت بيترفض (path traversal)', function () {
    const root = tmpRoot();
    const vault = path.join(root, 'vault');
    fs.mkdirSync(vault);
    const io = makeIo(vault, root);
    const outside = path.join(root, 'outside.md');
    write(outside, '- [ ] مهمة موجودة\n');

    const file = Store.filePath(vault, 'Tasks', { name: 'x', path: '../outside.md' }, root);
    eq(file, outside);
    eq(io.blocked(file), true, 'المسار برّه الڤولت');
    ok(writeSync(io, file, '- [ ] جديدة\n', false) !== 0, 'المفروض يرفض');
    eq(read(outside), '- [ ] مهمة موجودة\n');
    // ونفس المسار لما يتحسب على الڤولت، القراءة برضه مرفوضة
    const rec = readSync(io, file);
    eq(rec.status, 'unreadable');
});

check('write: ملف مش قابل للكتابة بيرجع خطأ وبيسيب الملف زي ما هو', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'عام.md');
    write(file, '- [ ] قديمة\n');
    fs.chmodSync(file, 0o444);

    ok(writeSync(io, file, '- [ ] جديدة\n', false) !== 0, 'المفروض يفشل');
    eq(read(file), '- [ ] قديمة\n');
    fs.chmodSync(file, 0o644);
});

check('read: ملف مش مقروء = unreadable، والكتابة مقفولة (writeGate)', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'حضور.md');
    write(file, '- [ ] مهام موجودة\n');
    fs.chmodSync(file, 0o000);

    const rec = readSync(io, file);
    eq(rec.status, 'unreadable');
    eq(Store.writeGate({ ready: true, errors: { f1: 'x' }, contents: {} }, 'f1'), 'unreadable');
    eq(Store.writeGate({ ready: false, errors: {}, contents: { f1: '' } }, 'f1'), 'notReady');
    eq(Store.writeGate({ ready: true, errors: {}, contents: {} }, 'f1'), 'notLoaded');
    eq(Store.writeGate({ ready: true, errors: {}, contents: { f1: '' } }, 'f1'), '');

    // حتى لو حاولنا نكتب، السكربت نفسه بيرفض
    ok(writeSync(io, file, '- [ ] جديدة\n', false) !== 0, 'المفروض يفشل');
    eq(fs.statSync(file).size > 0, true);
    fs.chmodSync(file, 0o644);
    eq(read(file), '- [ ] مهام موجودة\n');
});

check('read: مجلد بنفس اسم الملف مبيتحسبش ملف مقروء', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'حضور.md');
    fs.mkdirSync(file, { recursive: true });
    eq(readSync(io, file).status, 'unreadable');
});

check('read: ملف مش موجود = missing مع نص فاضي', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const rec = readSync(io, path.join(root, 'Tasks', 'جديد.md'));
    eq(rec.status, 'missing');
    eq(rec.text, '');
});

check('checkDir: مجلد مش موجود = 3، ومجلد من غير صلاحية دخول = 4', function () {
    const root = tmpRoot();
    eq(checkDir(path.join(root, 'nope')), 3);
    const locked = path.join(root, 'locked');
    fs.mkdirSync(locked);
    fs.chmodSync(locked, 0o600);
    eq(checkDir(locked), 4);
    fs.chmodSync(locked, 0o755);
    eq(checkDir(root), 0);
});

// ---------- الاستيراد ----------

check('importTasks: نجاح بيضيف المهام وبيحافظ على الموجود', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const attendance = path.join(root, 'Tasks', 'حضور.md');
    const general = path.join(root, 'Tasks', 'عام.md');
    write(attendance, '# حضور\n\n- [ ] موجودة\n');
    write(general, '- [ ] شراء حاجة\n');

    let result = null;
    Store.importTasks(io, [
        { path: attendance, tasks: [{ text: 'موجودة', done: false }, { text: 'جديدة', done: false }] },
        { path: general, tasks: [{ text: 'شراء حاجة', done: false }, { text: 'شراء حاجة', done: false }] }
    ], function (res) { result = res; });

    eq(result.ok, true, 'الاستيراد');
    eq(result.count, 4);
    eq(Store.parse(read(attendance), '').map(function (t) { return t.text; }), ['موجودة', 'جديدة']);
    eq(Store.parse(read(general), '').length, 2);
});

check('importTasks: كتابة بتفشل في النص = مفيش نجاح ومفيش مسح للقديم', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const okFile = path.join(root, 'Tasks', 'حضور.md');
    const lockedDir = path.join(root, 'Locked');
    const lockedFile = path.join(lockedDir, 'عام.md');
    write(okFile, '- [ ] موجودة\n');
    write(lockedFile, '- [ ] قديمة\n');
    fs.chmodSync(lockedDir, 0o555);

    let result = null;
    Store.importTasks(io, [
        { path: okFile, tasks: [{ text: 'جديدة', done: false }] },
        { path: lockedFile, tasks: [{ text: 'مهمة قديمة', done: false }] }
    ], function (res) { result = res; });

    eq(result.ok, false, 'الاستيراد لازم يفشل');
    eq(result.error, 'write');
    // الملف اللي اتكتب فيه: التغيير حصل، بس المهام القديمة لسه في التخزين المحلي
    eq(read(lockedFile), '- [ ] قديمة\n');
    fs.chmodSync(lockedDir, 0o755);
});

check('importTasks: ملف مش مقروء بيمنع الاستيراد كله', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'حضور.md');
    write(file, '- [ ] موجودة\n');
    fs.chmodSync(file, 0o000);

    let result = null;
    Store.importTasks(io, [{ path: file, tasks: [{ text: 'جديدة', done: false }] }], function (res) { result = res; });
    eq(result.ok, false);
    eq(result.error, 'unreadable');
    fs.chmodSync(file, 0o644);
    eq(read(file), '- [ ] موجودة\n');
});

check('importTasks: فولدرين بنفس المسار بيتمرجوا مع بعض', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'عام.md');
    write(file, '');

    let result = null;
    Store.importTasks(io, [
        { path: file, tasks: [{ text: 'أ', done: false }] },
        { path: file, tasks: [{ text: 'ب', done: false }] }
    ], function (res) { result = res; });

    eq(result.ok, true);
    eq(Store.parse(read(file), '').map(function (t) { return t.text; }), ['أ', 'ب']);
});

// ---------- إعادة التسمية ----------

check('rename: نقل ملف الفولدر للاسم الجديد', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const from = path.join(root, 'Tasks', 'حضور.md');
    const to = path.join(root, 'Tasks', 'مذاكرة.md');
    write(from, '- [ ] مراجعة\n');

    let code = null;
    io.rename(from, to, function (c) { code = c; });
    eq(code, 0);
    eq(exists(from), false);
    eq(read(to), '- [ ] مراجعة\n');
});

check('rename: مفيش كتابة فوق ملف موجود', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const from = path.join(root, 'Tasks', 'حضور.md');
    const to = path.join(root, 'Tasks', 'مذاكرة.md');
    write(from, '- [ ] مراجعة\n');
    write(to, '- [ ] مذاكرة\n');

    let code = null;
    io.rename(from, to, function (c) { code = c; });
    eq(code, 6);
    eq(read(from), '- [ ] مراجعة\n');
    eq(read(to), '- [ ] مذاكرة\n');
});

check('rename: مجلد مكان الملف مبيتنقلش ومبيتلمسش', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const from = path.join(root, 'Tasks', 'حضور.md');
    const to = path.join(root, 'Tasks', 'مذاكرة.md');
    write(path.join(from, 'inner.md'), '- [ ] جوه المجلد\n');

    let code = null;
    io.rename(from, to, function (c) { code = c; });
    eq(code, 4, 'المصدر مش ملف عادي');
    eq(fs.statSync(from).isDirectory(), true, 'المجلد زي ما هو');
    eq(exists(to), false, 'مفيش حاجة اتنقلت');
    eq(read(path.join(from, 'inner.md')), '- [ ] جوه المجلد\n');
});

check('retire: مجلد مكان الملف مبيتأرشفش', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const file = path.join(root, 'Tasks', 'حضور.md');
    write(path.join(file, 'inner.md'), '- [ ] جوه المجلد\n');

    let code = null;
    io.retire(file, function (c) { code = c; });
    eq(code, 4, 'المصدر مش ملف عادي');
    eq(fs.statSync(file).isDirectory(), true, 'المجلد زي ما هو');
    eq(exists(file + '.removed'), false);
});

check('rename: ملف مش موجود = مفيش خطأ', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    let code = null;
    io.rename(path.join(root, 'Tasks', 'مش موجود.md'), path.join(root, 'Tasks', 'جديد.md'), function (c) { code = c; });
    eq(code, 0);
});

// ---------- شيل الفولدر ----------

check('mergeFolder: المهام بتتنقل لملف عام والملف القديم بيتأرشف', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const from = path.join(root, 'Tasks', 'حضور.md');
    const to = path.join(root, 'Tasks', 'عام.md');
    write(from, '- [ ] محاضرة\n- [x] واجب ✅ 2025-12-18\n');
    write(to, '- [ ] شراء حاجة\n');

    let result = null;
    Store.mergeFolder(io, from, to, function (res) { result = res; });
    eq(result.ok, true);
    eq(result.count, 2);
    eq(Store.parse(read(to), '').length, 3);
    eq(exists(from), false);
    eq(read(from + '.removed'), '- [ ] محاضرة\n- [x] واجب ✅ 2025-12-18\n');
});

check('mergeFolder: ملف مش مقروء = مفيش شيل ومفيش تغيير', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const from = path.join(root, 'Tasks', 'حضور.md');
    const to = path.join(root, 'Tasks', 'عام.md');
    write(from, '- [ ] محاضرة\n');
    write(to, '- [ ] شراء حاجة\n');
    fs.chmodSync(to, 0o000);

    let result = null;
    Store.mergeFolder(io, from, to, function (res) { result = res; });
    eq(result.ok, false);
    eq(result.error, 'unreadable');
    eq(read(from), '- [ ] محاضرة\n');
    fs.chmodSync(to, 0o644);
});

check('mergeFolder: فولدر فاضي بيتشال من غير ما يلمس ملف عام', function () {
    const root = tmpRoot();
    const io = makeIo(root);
    const from = path.join(root, 'Tasks', 'حضور.md');
    const to = path.join(root, 'Tasks', 'عام.md');
    write(from, '# حضور\n');
    write(to, '- [ ] شراء حاجة\n');

    let result = null;
    Store.mergeFolder(io, from, to, function (res) { result = res; });
    eq(result.ok, true);
    eq(result.empty, true);
    eq(read(to), '- [ ] شراء حاجة\n');
});

// ---------- toggle / remove ----------

check('toggleAt: بيعلم السطر الصح وبيرجع التاريخ', function () {
    const text = '- [ ] أ\n- [ ] ب\n';
    eq(Store.toggleAt(text, 1, 'ب', '2026-12-25'), '- [ ] أ\n- [x] ب ✅ 2026-12-25\n');
    eq(Store.toggleAt(text, 0, 'مش موجود'), null);
});

check('removeAt: بيمسح السطر الصح', function () {
    const text = '- [ ] أ\n- [ ] ب\n- [ ] ج\n';
    eq(Store.removeAt(text, 1, 'ب'), '- [ ] أ\n- [ ] ج\n');
});

check('removeIndexes: مسح أكتر من سطر', function () {
    eq(Store.removeIndexes('- [ ] أ\n- [ ] ب\n- [ ] ج\n', [0, 2]), '- [ ] ب\n');
});

// ---------- المهمة اللي بتتحسب ----------

check('isPending: المفتوحة اللي عندها نص بس', function () {
    ok(Store.isPending({ text: 'أ', done: false }), 'المفتوحة مهمة');
    ok(!Store.isPending({ text: 'أ', done: true }), 'المكتملة مش في القايمة');
    ok(!Store.isPending({ text: '', done: false }), 'الفاضية مش مهمة');
    ok(!Store.isPending({ text: '   ', done: false }), 'المسافات مش مهمة');
    ok(!Store.isPending({ done: false }), 'من غير نص');
    ok(!Store.isPending(null), 'null');
});

// ---------- النضافة ----------

check('sandbox: كل تست بينضف مجلده المؤقت', function () {
    eq(fs.readdirSync(SANDBOX).length, 0, 'مفيش مجلدات فاضلة من التستات اللي فاتت');
    const dir = tmpRoot();
    write(path.join(dir, 'Tasks', 'x.md'), '- [ ] a\n');
    ok(fs.existsSync(dir), 'المجلد المؤقت اتعمل');
});

// ---------- النتيجة ----------

process.stdout.write('\n' + passed + ' passed, ' + failures.length + ' failed\n');
if (failures.length > 0)
    process.exit(1);
