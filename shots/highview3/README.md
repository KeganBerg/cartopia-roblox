# Raceway on phone detail, re-check (2026-12-20)

Tested commit: c19614d1709b55c6ca6e492cc81c35c756cae1f0 (origin/main, contains PR 698's `FAR_PIECE`).

**Result: the whole track is visible on phone detail.** The far tier has 118 parts (it was 9).

Local Studio server + Player1, built from that commit with Rojo. In the test copy only: data stores and
messaging were in-memory, HTTP was off, and a small script set workspace `DetailTest`. Client code unchanged.
Eye (-7467, 460, -7620), looking at (-7142, 250, -6435), FOV 70, clock frozen at phase 0 (noon). UI hidden.

| Shot | DetailTest | FPS (5 s) | Client BaseParts | Raceway parts by tier |
|---|---|---|---|---|
| A-raceway-roof-noon-phone | "phone" before the player joined | 60.2 | 28478 | far 118, base 1794, mid 60, near 120, Crowd 1294, Floor 37 |
| A-raceway-roof-noon-high | switched to "high" while running | not measured | not measured | far 2, base 2693, mid 448 (+237 needing models), near 3792 (+180), Crowd 2580, Floor 37 |
| A-raceway-roof-noon-high-to-phone | switched back to "phone" while running | 60.2 | 29733 | far 118, base 2034, mid 60 (+3), near 120, Crowd 1872, Floor 37 |
| A-raceway-whole-track-phone | "phone" (same eye, turned to the track, FOV 105) | not measured | not measured | not counted again |

After the switch back to phone, asphalt was looked for at 871 points round the centreline (about every 4 studs):
870 have it, 139 of them only from the far tier. The other one is the black and white start line.

Limits:
- Studio caps the client at 60 fps on this PC, so the FPS says nothing about a real phone.
- The total part count and the city and hills differ from shots/highview2, which used the live place; this is a
  local build. Only the Raceway should be compared.
- Kerbs and gravel are not part of the far tier, so the far bends are plain asphalt with white edges.
