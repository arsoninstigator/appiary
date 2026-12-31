# the backend lane

a loom project can carry `models`. each model becomes three things, and all
three are plain files you can read before generating anything:

- `server/lib/src/models/<name>.spy.yaml` - a serverpod yaml model. the
  `.spy.yaml` extension is required by serverpod 4.2+; plain `.yaml` is
  silently ignored there.
- `server/lib/src/endpoints/<name>_endpoint.dart` - a crud endpoint
  (list, get, create, update, delete) using serverpod's `db` api.
- `lib/loom/data/<name>_repo.dart` - a typed client repository that calls
  the generated serverpod client (`client.<model>.list()` and so on).

## field types

| loom | serverpod | note |
| --- | --- | --- |
| string | String | |
| integer | int | |
| number | double | |
| boolean | bool | |
| dateTime | DateTime | |
| json | String | serverpod has no generic json column; stored as text |

`id` is managed by serverpod and cannot be declared.

## verified against the real toolchain

the todo example's generated server files were dropped into a real serverpod
4.2.0 project and `serverpod generate` ran clean: it produced the protocol,
the table classes and a client exposing exactly the five endpoint methods.
`dart analyze` on the generated endpoint passes with no issues.

notes from that run:

- serverpod generate needs flutter on PATH even for a dart-only server
  (it generates a flutter client).
- pin `serverpod` and `serverpod_client` to an exact version matching the
  cli; `^4.2.0` triggers a version-mismatch warning.
- the client package path is configured in `config/generator.yaml`.
