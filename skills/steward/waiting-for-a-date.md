# Waiting for a date

Read this when a strand cannot start before a known date, as push-gate state 7 says, and at each wake while its timer gate is open.

Use a gate rather than `bd defer`, because a watch on the bead reports a gate closing and not a date passing. Run `date` first, because the duration runs from now, such as `14h30m`:

```bash
bd gate create --type=timer --blocks <bead> --timeout=<duration> \
  --title "<what the bead waits for, and when>"
```

A gate sweep closes the gate at its deadline where your host runs one. Otherwise run `bd gate check --type=timer` at a wake.

**You may also schedule a wake for the date.** If your session has gone by then, the bead goes ready once its gate closes, and the effort waits for a steward as `parking.md` says.
