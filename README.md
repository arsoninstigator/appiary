# loom

a foss, schema-driven visual builder for flutter. drag and drop a screen,
get plain dart you own.

- the project is a checked json schema ([design](docs/design.md))
- the schema compiles to idiomatic dart: one `StatefulWidget` per screen,
  `setState` for state, real `PageRouteBuilder` transitions for flows
- the backend is [serverpod](https://serverpod.dev): dart endpoints, yaml
  models, a generated typed client
- nothing is hosted, nothing is exported behind a paywall, and there is no
  private dialect: generated code reads like code a person wrote

## packages

- `packages/loom_schema`: the model, parser and validator. pure dart, no
  flutter dependency. reports every problem with its exact json path.
- `packages/loom_codegen`: schema to dart. the editor is a later phase.

## status

early. the schema, the validator and the generator are done and tested, and
the [backend lane](docs/backend.md) generates serverpod models, endpoints
and client repos that pass a real `serverpod generate` run, and the motion
layer compiles entrance timelines and screen transitions to flutter's own
animation system, proven by a widget test:
the counter example generates end to end and passes `flutter analyze` with
zero issues, which is the bar - generated code has to lint like handwritten
code. next is the serverpod backend lane, then motion, then the editor
itself. this is a long build, and the design doc says so rather than
promising a date.

run `scripts/verify_example.sh` to check everything (needs dart + flutter).
