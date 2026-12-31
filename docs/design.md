# design

working name: **loom**. a foss visual builder for flutter. you drag and drop
a screen, and what comes out is plain dart that you own. not a webview, not a
canvas screenshot, not a private dialect.

researched 2026-11-09 against: nordcraft's open packages (apache-2.0),
serverpod 4.1 docs, flutterflow's own issue tracker and community threads,
and flutter's animation docs. claims below are tagged **[sourced]** when they
came from those pages and **[design]** when they are our decisions.

## the problem

- flutterflow is closed. the editor is not open source. **[sourced]**
- code export sits behind a paid plan, and has broken against a new flutter
  release before (their own issue tracker, "export code, local run & cli
  broken since flutter 3.38.5"). **[sourced]**
- its custom code must obey a private dialect: valid dart is not always valid
  flutterflow (generic types, naming conventions, dependency rules). the
  editor rejects code a normal ide would accept. **[sourced]**
- developer reports call the output hard to maintain. **[sourced, anecdotal]**
- dreamflow (google's ai-native editor) is still beta and generates whole apps
  opaquely. **[sourced]** that leaves the open-schema, readable-output lane
  unclaimed. **[design inference, not a market study]**

## the idea

the **project is a schema**, as in nordcraft: components, pages, workflows and
actions, validated, with formulas in one shared core. **[sourced]** nordcraft
then has a runtime that interprets it for the web. we change the target:

- schema -> **dart source**, per screen, one file per screen
- bindings and actions become real dart, not data a runtime reads at launch
- no appiary/loom runtime dependency in the generated app, so you can delete
  the tool and keep the code. this is the anti-lock-in property. **[design]**

"adapts static drag and drop into code" means exactly this: the canvas is a
view of the schema, and the schema compiles to a widget tree.

## layers

1. **schema** (`packages/schema`): the source of truth. screens, a widget
   tree per screen, state, bindings, actions, a flow graph between screens,
   and animation timelines. validated before anything runs.
2. **compiler** (`packages/compiler`): schema -> dart. pure dart, no flutter
   dependency, so it is unit-testable and the generated output can be run
   through `dart analyze` / `flutter analyze` in ci.
3. **flows and motion**: a figma-like prototype graph between two screens,
   with a transition per edge. compiles to flutter's own animation system
   (implicit animations, `AnimationController`, page route transitions,
   `Hero`). we do not bundle a third-party animation runtime. **[design]**

   shipped: screen transitions (fade / slide up / slide left with curves and
   durations on the edge) and per-node entrance timelines (`motion` on a
   screen: property, startMs, durationMs, curve). a timeline becomes one
   `AnimationController` with `Interval` curves per item, so sequences and
   staggers are just start offsets. verified by a widget test that pumps the
   generated counter and watches opacity go from < 1 to 1.
4. **backend**: a serverpod project generated from the same schema's data
   models. serverpod models are yaml and it generates a typed dart client, so
   the schema's data section maps onto that directly. **[sourced + design]**
5. **editor** (`apps/editor`): the drag and drop canvas. itself a flutter app,
   which means it can render the real widgets it is editing. built last.

## why compile to flutter animation instead of embedding motion/framer

framer motion and motion.dev are javascript libraries; they cannot run in a
non-webview flutter app. what transfers is the *model* (declarative keyframes,
springs, staggers, a timeline per element), not the library. so the schema has
a motion model and the compiler lowers it to flutter primitives:

- single-property tweens -> implicit animations (`AnimatedContainer`,
  `AnimatedOpacity`, `TweenAnimationBuilder`)
- sequences and staggers -> an `AnimationController` with `Interval` curves
- screen-to-screen -> `PageRouteBuilder` transitions, `Hero` for shared
  elements
- springs -> `SpringSimulation`

## honest scope

this is a very large build. a credible v0 is:

- schema + validator
- compiler for a small widget set (column, row, stack, text, image, button,
  container, list) and local state
- flow graph with push/pop and fade/slide transitions
- generated output that passes `dart analyze` and runs

explicitly **not** in v0: the visual editor, serverpod codegen, auth, a
plugin ecosystem, a design-token system, figma import. each is a real project.
the editor in particular is months of work and is deliberately last, because
the schema and compiler are what make it correct.

## what we will verify, and what we cannot

- compiler output is checked by running the dart analyzer on it. real.
- a generated app is built with `flutter build` where the toolchain allows.
  real if the sdk is present in the sandbox.
- visual fidelity on a real device is not something this environment can
  show. we will say so rather than imply it.
