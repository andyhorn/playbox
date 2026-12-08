# 02 — Instrument Sample Sourcing, Licensing & Import Tool

Status: needs-triage
Blocked by: Phase 3 merged. Source research and the license review (the first two scope items) may start early.

## Goal
Find warm, real recorded notes for the xylophone (C4–C5), piano (C4–C5, including the 5 black keys, so ticket 05 can decide to show them without another sourcing round) and drums (3–4 drums and a cymbal) that are free to bundle. Make the import repeatable.

## Scope
- Research CC0 and public-domain sample sources, for example Freesound CC0 and university instrument sample sets. List each candidate with its license text, URL, and a one-line sound note.
- **Pause for the user to approve sources and licenses** before downloading or bundling anything.
- Add `tool/import_instrument_samples.sh` (or a `.py`), which:
  - trims silence;
  - normalizes loudness across notes;
  - applies short fades;
  - converts to the chosen format: 16-bit PCM mono, 22050 Hz or 44.1 kHz (decide by comparing on the iPad);
  - writes files using a naming convention this ticket owns: `assets/audio/instruments/<instrument>/<note>.wav`, where `<note>` is the scientific pitch name (`c4`, `cs4`) for the xylophone and piano, and the part name (`kick`, `tom_low`, `tom_high`, `snare`, `cymbal`) for the drums. Ticket 01 loads files by that convention.
- Add `assets/audio/instruments/CREDITS.md` with each file's source and license.

## Acceptance
- Every bundled note has a recorded source and license that the user approved.
- An asset test checks that every expected note file exists and is valid RIFF/WAVE in the chosen format.
- Re-running the import tool on the same inputs gives identical outputs.
