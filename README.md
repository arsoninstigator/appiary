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

early. the schema and validator are done and tested; the generator is the
active work. this is a long build, and the design doc says so rather than
promising a date.
