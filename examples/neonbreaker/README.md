# Neon Breaker (example game)

A complete, self-contained LÖVE game (brick breaker with neon styling), kept
here as a "what a finished game looks like" reference. It **does not** use the
`rg` SDK — it manages its own canvas, input and sound — so it also works as a
plain LÖVE project.

Build it with the same tooling:

```bash
tools/build.sh examples/neonbreaker dist/neonbreaker.love
tools/deploy.sh dist/neonbreaker.love
```

Controls: D-pad/stick to move the paddle, A to launch, START to pause.
