# Premium rubric: 20 items, 0 or 1 each, no half marks

Scored on both surfaces (phone APK at 360dp and 411dp, browser at 1440x900 and 1280x800).
Every item is checked by measurement or by frames, never by opinion. An item that cannot be
shown passing is scored 0.

## A. Touch and feedback (phone)
1. Every tappable row or button changes visibly on press (ripple, fill, or scale) within one frame of touch-down. Check: frame captured with the finger still down shows a state change.
2. Tap targets are at least 44dp in both dimensions. Check: measured rects in the widget tree, not eyeballed.
3. The tab pill travels between tabs as one layer, 200-240 ms, ease-out quad, no crossfade, and never shows two selected tabs. Check: frame sequence from the tap, plus the reference recording's measured values.
4. Selection haptics fire on tab and chip change, and nowhere on scroll. Check: harness log of HapticFeedback calls.

## B. Layout and numbers
5. No layout shift when data arrives: the skeleton and the loaded content occupy the same height. Check: frame before and after load, compared pixel band by band.
6. Money figures use tabular figures and right-align in lists, so digits line up column to column. Check: two rows with different digit counts, measured x positions of the last glyph.
7. Nothing wraps, clips or overflows at 360, 411, 1.15x and 1.2x text scale. Check: frames at each combination.
8. Images keep their aspect ratio and never load at full resolution into a small card. Check: decoded image dimensions in the harness against the drawn box.

## C. States
9. Every list has a real empty state: a sentence that says what to do next, not just "No data". Check: frames with an empty store.
10. Every list has a loading state that looks like the list, not a spinner in the middle of nothing. Check: throttled-network frames.
11. Every failed request has a recoverable state with a retry that works. Check: forced failure, then retry, then data.
12. A slow connection changes nothing about the layout, only the content. Check: 3G-throttled capture at 1s, 3s and 8s.

## D. Motion and feel
13. No animation runs on a rebuild; motion only follows a user action. Check: rebuild the tree with no input and assert zero frames scheduled beyond the current one.
14. Motion durations sit in the 100-300 ms band and use a decelerating curve. Check: measured durations from frame captures.
15. Scrolling never shows a frame over 16 ms on the target device class. Check: frame timings from the profile build.

## E. Browser specifics
16. Keyboard: every control is reachable by Tab in a sensible order, and focus is visible on all of them. Check: tab-through capture with the focus ring visible on each stop.
17. Hover and active states exist for every clickable element at desktop width. Check: frames with the pointer over each control.
18. No horizontal scrollbar at 1280 and 1440, and the content column keeps a readable measure. Check: measured document scroll width against the viewport.

## F. Consistency across surfaces
19. The same word means the same thing on both surfaces: order statuses, money format, empty-state phrasing, and button labels match between the app and the browser. Check: a side-by-side list of strings, one column per surface.
20. The tap test stays at zero dropped taps on every build: bell rows, a read row, the action card, repeated taps, and the first tap right after a panel opens. Check: the harness count, printed per run.

## Scoring
Score = number of items at 1. Report the score per surface, the evidence for each item, and the score history across iterations. Fix the lowest items first. No item moves to 1 without the check in its row having been run and shown.
