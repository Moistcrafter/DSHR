# 14 — expand (+) long-press menu

- Goal: long-press the + button; capture the balloon/expand menu.
- Interaction: long-press 'add' button at (48,826) for 1.0 s, capture. Retried once after dismissing and waiting 2.5 s.
- Coordinates used (attempt 1): t 48 826 1.0 w 1.0.
- Coordinates used (attempt 2): w 0.5; t 36 503 1.0 w 2.5 (entry view had moved up because a drawer was open).

## Hierarchy facts
- Attempt 1: a half-screen sheet appeared: Other {{8,544.3},{386,321.7}} with Button identifier 'SheetGrabber' label 'Sheet Grabber' value 'Half screen' (hitPoint 201,552); sheet content had no AX children (blank gray in screenshot).
- Attempt 2: the same sheet, now populated with a 3x2 photo grid (Photos picker inside the drawer). Screenshot shows the photo grid; hierarchy still exposes no children inside the sheet.

## Observations
- The '+' long-press opens the app-drawer sheet (CKAppCardContainerViewController) rather than an actions balloon; the first attempt rendered an empty/loading sheet, the retry rendered the Photos card.
- Runtime (lldb): CKAppCardContainerViewController presented with _UIPageSheetPresentationController; child MSMessageExtensionBrowserViewController > _MSMessageExtensionRemoteViewController > _UISceneHostingViewController/_UISceneHostingView hosting 'com.apple.mobileslideshow.PhotosMessagesApp'.
- Balloon/drawer controller class names: CKAppCardContainerViewController, MSMessageExtensionBrowserViewController, _MSMessageExtensionRemoteViewController, _UISceneHostingViewController.

Files: hierarchy.txt, screenshot.png (blank sheet), hierarchy-attempt2.txt, screenshot-attempt2.png (photo grid). The populated drawer is also promoted to 15-photo-library.
