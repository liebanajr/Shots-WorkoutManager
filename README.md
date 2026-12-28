# ShotsWorkoutManager

The 2020 library behind ArrowSense and the first Shots: starts an archery workout on the watch,
reads device motion and hands it over as rows.

**The new Shots app does not use this library.** Its detector and recorder are in
`shots/Packages/ShotsMotion`. This one is kept so that ArrowSense can still be built.

## Changed in December 2026 (not committed, not compiled)

`ShotsMotionManager.swift`:

- **Wrist and crown.** The old code multiplied x and y of acceleration, rotation rate and
  gravity by −1 whenever the crown setting and the wrist setting disagreed. That is right for
  a watch turned round on the left wrist and wrong for a right wrist, which is a mirror image:
  vectors flip one axis, rotation rate flips the other two. Each of the four mountings now has
  its own signs. The multiplier also no longer carries over from one session to the next.
- **Time.** Rows carry the sensor's timestamp (`CMDeviceMotion.timestamp`, counted from the
  first sample), not "row number × 1/30 s". The watch delivers about 33 samples a second when
  asked for 30.

The reasoning and the evidence are in `shots-ml/docs/coordinate-frames.md`.

This change could not be compiled here: ArrowSense, the only project that builds this
library, does not build at the moment (see its README). Review the diff before committing.
