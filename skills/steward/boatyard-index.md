# The boatyard index

The human runs several efforts at once, so each project keeps one more surface: the **`boatyard` topic in the project channel**, `#<project>/boatyard`. It carries one line per live effort in that project, so the efforts there know about each other. Nothing reads it as a register: tally finds efforts in the trackers.

A post subscribes you to its topic, so everything posted to a `boatyard` topic reaches every steward that has ever written there. That is why the index is per project, and why an entry is one line and nothing more.

- **On binding, on a fresh start only**, make sure the index holds exactly one line for your effort: `<top-bead-id> · #<project>/<effort> · <one line saying what>`. Read the topic first and post only if the line is missing. A previous steward on this top bead will already have posted it.
- **When you become capped on pull requests, or stop being capped**, restate your line with or without a `⏳ capped: <n> PRs awaiting merge in <repo>` suffix. Without that, a throttled effort looks the same as a dead one. A wait for memory on the host leaves your line alone.
- **When the effort finishes**, restate your line with a `✓` prefix.
- **Where `edit_message` is refused**, restate by posting a fresh line for the same top bead. Readers take the latest line per top bead.
- **A seat born in another project gets a pointer line in that project's index too**: `<top-bead-id> · #<project>/<effort> · <one line saying what> · seat here on <bead>`. Strike it with `✓` when the strand lands, then `unsubscribe <foreign>/boatyard`, because that project's index traffic is noise to you once your seat has gone.

Restate your line only on those changes, never on progress. Those lines and your posts in the host's topic are the only things you post outside your own effort's topics.
