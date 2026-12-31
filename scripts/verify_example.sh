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
