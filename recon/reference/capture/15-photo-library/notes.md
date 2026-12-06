# 15 — photo library (drawer)

- Interaction: copy of the populated expand drawer produced by 14 (no additional touch): long-press + at (36,503) 1.0 s, wait 2.5 s.
- Coordinates used: t 36 503 1.0 w 2.5.

## Hierarchy facts
- The sheet hierarchy exposes only the empty container {{8,544.3},{386,321.7}} plus SheetGrabber; the photo grid is not represented in AX.
- Runtime: _UISceneHostingController for UIHostedScene 'com.apple.mobileslideshow.PhotosMessagesApp', hosted under CKAppCardContainerViewController > MSMessageExtensionBrowserViewController > _MSMessageExtensionRemoteViewController.

## Observations
- 6 photos in a 3x2 grid (flowers, waterfall, dolphin, coast, flower bud, lemon). No toolbar/labels exposed.
- This confirms the '+' drawer is a remote-view-controller app card, not an in-process CK view; AX children are unobtainable by design.

Files: hierarchy.txt, screenshot.png.
