# Native heart rendering

The native tapback heart is a pink image asset, not the red ❤️ emoji.

## Extraction

ChatKit's Assets.car contains heart assets. heart_108 is 44x44 pt nominal, 132x132 px @3x. It was extracted at runtime from a copied ChatKit.car using CUICatalog:
- CUINamedImage via imageWithName:scaleFactor:3.0,
- CUINamedImage.imageObj returned UIImage {44,44},
- saved with UIImagePNGRepresentation.
No ChatKit image was loaded into the demo process for this extraction; the .car was in app Documents only during the probe and was removed afterward.

Source: 76-hearts/heart_108.png; also heart_107/heart_064/heart_047 and Acknowledgments-Menu-Heart for comparison.

## Demo integration

- Added TapbackHeart.imageset with 44/88/132 px renditions from heart_108.
- Badge now uses UIImageView(image: UIImage(named:"TapbackHeart")) in the same 18 x 15 frame at (11.3, 10.3).
- The demo now uses a pink heart extracted from the native catalog. The recorded catalog lookup establishes the asset’s availability. It does not establish that the reference badge selects heart_108 or that the demo’s scaling, compositing, and rendered pixels match. Geometry and AX are unchanged.

## Verification

- testTapbackHeartFixture passes: 77-tapback-native-heart-test.log.
- AX: Cell {{0,228.7},{402,48}} label "Your iMessage, hello from reference, You loved this, 3:14 PM"; Sticker {{187.0,200.9},{37.7,43.7}}.
- Screenshot: 78-tapback-native-heart.png.
- Full suite 9/9 passed: 78-full-suite-native-heart.log.
- Isolation after cleanup: 538 images, no ChatKit/BubbleKit, probe classes nil: 78-unloaded-native-heart.log.

Remaining: tail is a circle+lobe approximation and only .heart applies.
