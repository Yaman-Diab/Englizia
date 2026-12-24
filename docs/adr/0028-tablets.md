# 28. Tablets: a column in the middle, text of the widest phone, always upright

Status: Accepted · Date: 2026-12-24

## Context
The designs draw phones only (360 and 375 wide). On a tablet two things went wrong at once:
- `ScreenUtilInit` took the text's size from the window's width with no end to it, so on an iPad (820) every text role was 2.19 times the design's while buttons, chips, badges and fields kept their size. Text was cut in them, and «آخر دخول لك» lay over «المتابعة باستخدام Google».
- Every screen filled the width: answers, fields and buttons 770 wide with a word in them.

The app must also stay upright on every device (owner, 2026-12-24). The code asked for it, but an app that targets Android 16 (API 36) has its `screenOrientation` and `setPreferredOrientations` ignored on a screen of 600dp and more. And the lesson's full screen turned the phone, which iOS can't do while `Info.plist` allows portrait alone (read from Apple's rules, not seen on a device).

## Decision
- **Text follows a phone's width between 320 and 430, and no further** (`AppTheme.fontSize`): a tablet has the widest phone's text, 1.15 of the design's.
- **A screen is a column in the middle**, at most `AppSizes.contentMaxWidth` (600, Material's compact width) for a question, a form, a text to read and a sheet, and `AppSizes.overviewMaxWidth` (720) for screens of cards: the tabs, a unit, a lesson's reader, the kids' screens. Up to 600 a window is a phone's and nothing changes. Backgrounds, bars' lines, the sea, the verdict's sheet and the video still reach the edges.
- **One place makes the column**: `ContentWidth` around what sits in a bar, `context.contentPadding(…)` for a scroll view (its margins scroll too), `ContentAppBar` for a page's bar, `bottomSheetTheme` for the sheets. No screen has a tablet copy, and no size is multiplied.
- **What there is room for**: a question stands in the middle of a tablet's height (`QuestionScroll`), and the kids' grids take another column.
- **Upright everywhere.** Android 16's opt-out (`PROPERTY_COMPAT_ALLOW_RESTRICTED_RESIZABILITY`) is in the manifest. The app never asks for a sideways screen: the lesson's full screen lays the video sideways in the upright window (`SidewaysView`), with its panel and its sheets, on Android and iOS alike.

## Consequences
- The full screen no longer follows the phone's sensor: it has one way round, the phone turned to the left.
- On an Android tablet held sideways the system turns the screen, and the app stands upright in the middle of it with bars at its sides, as Android does for any upright app there. Without the opt-out it opens as wide as the screen (both seen on an Android 17 emulator, 820dp wide).
- A window can still be wider than tall where the system decides: Android's split screen and desktop windows, and an iPad's windows. The screens lay out in it, scrolling.
- The Android opt-out ends with target API 37, and iPadOS 27 no longer lets an app built with its SDK refuse to be resized (TN3192). By then the screens must be good in a landscape window, or the app stays on the lower target (STATUS D-170).
- `testLayouts` runs each screen on a tablet as well, in both languages, so a stretched or cut screen of that kind fails there.
- The widths are an `ASSUMPTION(design)` until the designer draws a tablet.
