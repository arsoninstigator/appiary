#!/usr/bin/env bash
# regenerate the counter example and check it like handwritten code.
# needs dart + flutter on PATH.
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== schema tests"
(cd packages/loom_schema && dart test)

echo "== codegen tests"
(cd packages/loom_codegen && dart test)

echo "== regenerate the example"
(cd packages/loom_codegen && dart run bin/generate.dart ../../examples/counter/project.json ../../examples/counter)

echo "== flutter analyze the generated app"
(cd examples/counter && flutter pub get > /dev/null && flutter analyze)

echo "== widget tests: motion timeline + state under it"
# --concurrency=1: the test shell segfaults at higher concurrency in
# constrained containers (seen in the sandbox), not a code problem.
(cd examples/counter && flutter test --concurrency=1)
