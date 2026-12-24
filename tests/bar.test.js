#!/usr/bin/env node
// اختبارات منطق زرار البار: اختيار المهمة القادمة وقص النص
// التشغيل: node tests/bar.test.js
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const Bar = {};
vm.createContext(Bar);
vm.runInContext(
    fs.readFileSync(path.join(__dirname, '..', 'BarStore.js'), 'utf8').replace(/^\.pragma library\s*/, ''),
    Bar
);

let passed = 0;
const failures = [];

function check(name, fn) {
    try {
        fn();
        passed++;
    } catch (error) {
        failures.push(name + ': ' + error.message);
    }
}

function eq(actual, expected, note) {
    const a = JSON.stringify(actual);
    const b = JSON.stringify(expected);
    if (a !== b)
        throw new Error((note ? note + ' — ' : '') + 'expected ' + b + ', got ' + a);
}

function ok(value, note) {
    if (!value)
        throw new Error(note || 'expected truthy');
}

// ---------- اختيار المهمة ----------

const general = {
    id: 'general',
    name: 'عام',
    tasks: [
        { text: 'أول مهمة', done: false },
        { text: 'تانية', done: true }
    ]
};

const study = {
    id: 'study',
    name: 'مذاكرة',
    tasks: [
        { text: 'خلصت', done: true },
        { text: 'مهمة مذاكرة', done: false }
    ]
};

check('pick: أول مهمة غير مكتملة بترتيب الفولدرات', function () {
    const got = Bar.pick([general, study], '');
    eq(got.text, 'أول مهمة');
    eq(got.folderId, 'general');
    eq(got.count, 2);
});

check('pick: الفولدر الأول فاضي من المهام فيروح للتاني', function () {
    const got = Bar.pick([{ id: 'general', name: 'عام', tasks: [] }, study], '');
    eq(got.text, 'مهمة مذاكرة');
    eq(got.folderId, 'study');
    eq(got.count, 1);
});

check('pick: فلتر فولدر معيّن بيتجاهل غيره', function () {
    const got = Bar.pick([general, study], 'study');
    eq(got.text, 'مهمة مذاكرة');
    eq(got.count, 1);
});

check('pick: فلتر مش معروف (كل الفولدرات) بيرجع للكل', function () {
    const got = Bar.pick([general, study], '__all__');
    eq(got.text, 'أول مهمة');
    eq(got.count, 2);
});

check('pick: مفيش مهام خالص', function () {
    const got = Bar.pick([{ id: 'general', name: 'عام', tasks: [{ text: 'x', done: true }] }], '');
    eq(got.text, '');
    eq(got.count, 0);
});

check('pick: مدخلات بايظة متكسرش', function () {
    eq(Bar.pick(null, '').text, '');
    eq(Bar.pick([null, { id: 'general', name: 'عام' }], '').text, '');
});

// ---------- القص ----------

check('shorten: نص قصير زي ما هو', function () {
    eq(Bar.shorten('مهمة', 24), 'مهمة');
});

check('shorten: نص طويل بيتقص وبياخد …', function () {
    const got = Bar.shorten('مهمة طويلة جدا محتاجة قص', 10);
    eq(got.length, 10);
    ok(got.endsWith('…'), 'لازم ينتهي بـ…');
});

check('shorten: مسافات في الآخر بتتشال قبل النقط', function () {
    eq(Bar.shorten('abc        defgh', 5), 'abc…');
});

check('shorten: الإيموجي مش بيتقطع نصين', function () {
    const got = Bar.shorten('😀😀😀😀😀', 3);
    eq(got, '😀😀…');
});

check('shorten: قيمة مش رقم أو صفر بترجع النص كامل', function () {
    eq(Bar.shorten('نص', 0), 'نص');
    eq(Bar.shorten('نص', 'x'), 'نص');
});

check('shorten: فاضي أو null', function () {
    eq(Bar.shorten('', 10), '');
    eq(Bar.shorten(null, 10), '');
});

// ---------- النتيجة ----------

process.stdout.write('\n' + passed + ' passed, ' + failures.length + ' failed\n');
if (failures.length > 0) {
    for (const failure of failures)
        process.stdout.write('FAIL ' + failure + '\n');
    process.exit(1);
}
