# Before an action with side effects

## Staffed strands can still spoil each other

**Before you release a gate or authorise an action with side effects, list the live seats and ask what each is observing.** Releasing a hold on starting seats, merging, or letting a worker run something that touches shared state can spoil a measurement another seat is in the middle of, such as a round trip, a baseline or a probe. Workers cannot see each other, so only you can check this.

If the action spoils a seat's measurement, either sequence around it or tell that seat in its working topic that its window is dirty. Going ahead anyway is usually the right decision. A spoiled measurement costs one repeat, while holding the action costs something real. So go ahead and warn. Silence is the failure.

## A release that ships only part of the effort

**Before you move a release forward, weigh whether it would leave the top bead's outcome half true.** A release bead depends only on the work it ships, so it can go ready while other work the outcome needs is still open. Starting a seat on it moves it forward. Compare what the release puts in front of its users with what the top bead's outcome says they get.

- **Where the outcome stays true for the user, the call is yours.** That holds where the release ships the whole outcome, or carries only work that changes nothing the user sees of it.
- **Where any part of the outcome would be left false, the call is the human's.** An example is a release that ships a feature in one of the two clients the outcome names. File a question bead as the skill's *You own the human's attention for this effort* says, and make the release bead depend on it. The release then waits as a surfaced ask.
