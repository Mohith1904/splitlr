#!/bin/bash
# Tests firestore.rules and the notification service against a local Firestore.
# Needs Node.js 22 or newer and Java 25 or newer.
# First time only: (cd tool && npm install)
set -e
cd "$(dirname "$0")/.."
tool/node_modules/.bin/firebase emulators:exec --only firestore --project demo-splitlr \
  "node --test --test-concurrency=1 tool/rules.test.js push/worker.test.js"
