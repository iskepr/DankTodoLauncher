#!/bin/sh
# كل تستات البلجن: الڤولت والبار
set -e
cd "$(dirname "$0")/.."
node tests/vault.test.js
node tests/bar.test.js
