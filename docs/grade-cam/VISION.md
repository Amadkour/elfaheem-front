# Grade Cam: on-device vision front end

Pure Dart (`package:image` only for decoding), in `lib/features/exams/grade_cam/vision/`. It finds the printed cover
in a photo, cuts one upright grey crop per handwritten cell, and decides from preview frames when to capture.

| File | What it gives |
| --- | --- |
| `gray_image.dart` | `GrayImage` (width, height, bytes; from `package:image`, a camera Y plane or BGRA), `GcHomography` |
| `cover_template.dart` | `GcCoverTemplate` (the cover in the table's frame), `GcCellKey` (`q1`…`q10`, `written`, `coursework`, `practical`, `totalTable`, `totalBox`, `seat`: the keys of `GcCell.key`) |
| `cover_register.dart` | `gcRegister(image)` → `GcRegistration?`; `gcLocate(image)` → registration or `no_table` / `partial` / `too_small` / `too_skewed` |
| `cell_crops.dart` | `gcCropCells(photo, reg)` → `Map<GcCellKey, GcCrop>` (image + its quad in the photo) |
| `capture_gate.dart` | `gcSteadiness`, `gcSharpness`, `gcGlare`, `gcCoverPresent`, `gcInkFingerprint`, and the state machine `GcCaptureGate` |

## How the cover is found

1. Shrink to about 800 px (whole factor, block average).
2. Mark the pixels darker than their neighbourhood (`pixel < 0.87 × local mean − 3`): shadows change nothing.
3. Label the connected dark shapes on runs. The table is one shape crossed by about 16 horizontal lines.
4. Fit its four sides on the shape's outline by RANSAC (ink leaving the table and rotated corners are outliers).
5. Check and refine against the template: each of the 16 row lines and 4 column lines is searched for beside its
   expected place (8 points a row line, 15 a column line), the homography is refitted on the points found, three
   rounds. A cover is accepted with ≥ 13 row lines, ≥ 3 column lines, RMS ≤ 1.25 px, and no extra line in the
   middle of the rows. This is what rejects another page.
6. Two covers in the frame: the larger one nearer the middle wins.
7. The seat rule is searched for around its expected place (the flap is folded by hand); of the two parallel rules
   the lower one is taken.

The template frame is the table itself (border centre lines = unit square), so the big total box and the seat rule
are reached by extrapolation. Re-measure after a reprint: `dart run tool/grade_cam_measure.dart <blank.jpg>`.

## Measured (2026-12-13)

Dataset: `_gradecam_data/heldout` (synthetic photographed covers, 1600–3000 px long, rotation ±8°, perspective,
shadow, glare, blur, a neighbouring page on half of them), truth = the homography of the truth cell quads.
`dart run tool/grade_cam_eval.dart <dataset>/heldout 100`:

| | first 100 | all 300 |
| --- | --- | --- |
| Registered | 100 % | 100 % |
| Corner error, % of table width (mean / p95 / max) | 0.31 / 0.37 / 0.45 | 0.31 / 0.37 / 0.49 |
| Written numbers inside their own crop | 1071 / 1071 | 3306 / 3306 |
| Seat rule within 2 % of table width of the truth | 94 % | 95 % |
| Register, ms a photo (mean / p95) | 46 / 69 | 40 / 68 |
| Crops, ms a photo (mean / p95) | 7.7 / 11 | 6.7 / 12 |

The Python reader on the same split: 83 % registered, 11 s a cover.

Times are the Dart VM on the development PC while other jobs used every core, so they are upper bounds; the photos
are larger than a phone capture needs. A 1240 × 1600 photo alone: register 22 ms + crops 5 ms = about 27 ms
(shrink 4, dark mask 8, shapes and outline 3, template fit and seat rule 7). Not measured on a phone yet.

The constant 0.3 % corner error is the blank fixture itself (a photograph, not flat to a third of a percent).
The seat-rule outliers are a dataset artefact: its flap polygon cuts the first third of the rule, so the rule is
broken in two there.

Preview frames (the same photos shrunk): registration works on 60 / 60 at 640 px and at 480 px, about two thirds at 320 px
(`too_small`). The same cover seen twice gives a fingerprint distance of 0.003–0.039, two different covers
0.037–0.144; the gate's threshold is 0.035, and every one of the three frames before a capture must pass it.

## Known limits

- Rotation beyond about ±20° and a table under about 100 px tall in the working image are refused
  (`too_skewed`, `too_small`), not guessed. A phone held sideways (90°) is not handled.
- The table must be one connected shape: a light patch or a fold that erases a whole border breaks it (`no_table`).
  None of the 300 heldout photos did.
- Strong motion blur along one axis fades the lines across it; handled down to about 7 grey levels of contrast.
- The seat band follows the rule, not the paper's curve, and its ends come from the table (a shifted flap moves the
  band along the rule by the same shift). When the flap is folded away, `seatRuleFound` is false and the crop is a guess.
- The big total box is reached by extrapolation from the table (0.5–1.2 table widths away): on a strongly curled
  page it can be off by more than the cells are. Its crop has a wider inset for that.
- `gcCoverPresent` is only a cheap hint (a ruled notebook page passes it); the gate uses the real registration.
- Gate thresholds (sharpness 40, fingerprint 0.035, motion 2.6) were set on synthetic frames: tune on a real phone
  preview, they are all in `GcGateConfig`.
