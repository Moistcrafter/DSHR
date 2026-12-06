import UIKit

private struct CKTranscriptBackgroundLuminosityTrait: UITraitDefinition {
    static let defaultValue = 0.0
    static let affectsColorAppearance = true
    static let name = "TranscriptBackgroundLuminosity"
    static let identifier = "com.apple.messages.transcriptBackgroundLuminosity"
}

final class CKUnborderedBackdropMaterialView: UIView {
    override class var layerClass: AnyClass { NSClassFromString("CABackdropLayer")! }

    override init(frame: CGRect) {
        super.init(frame: frame)
        overrideUserInterfaceStyle = .dark
        isUserInteractionEnabled = false
        updateMaterial()
        registerForTraitChanges([UITraitUserInterfaceStyle.self, CKTranscriptBackgroundLuminosityTrait.self]) {
            (view: CKUnborderedBackdropMaterialView, _) in view.updateMaterial()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    private func updateMaterial() {
        CKConfigureClearPluginBackdrop(layer)
    }
}

final class VibrancyBackgroundLayerView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        isUserInteractionEnabled = false
        CKSetBalloonOutlineFilter(layer, traitCollection.userInterfaceStyle)
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: VibrancyBackgroundLayerView, _) in
            CKSetBalloonOutlineFilter(view.layer, view.traitCollection.userInterfaceStyle)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }
}

@objc(CKMaterialCloseButton)
final class CKMaterialCloseButton: UIButton {
    private let vibrancyBorderView = VibrancyBackgroundLayerView(frame: .zero)
    private let materialBackgroundView = CKUnborderedBackdropMaterialView(frame: .zero)
    private let buttonImageView = UIImageView(frame: .zero)
    private let padding: CGFloat = 3.5

    override init(frame: CGRect) {
        super.init(frame: frame)
        let configuration = UIImage.SymbolConfiguration(pointSize: 10, weight: .bold, scale: .medium)
        buttonImageView.image = UIImage(systemName: "xmark", withConfiguration: configuration)?
            .withRenderingMode(.alwaysTemplate)
        buttonImageView.tintColor = .white
        accessibilityLabel = "Cancel Button"
        addSubview(vibrancyBorderView)
        addSubview(materialBackgroundView)
        addSubview(buttonImageView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = traitCollection.displayScale
        let outline = scale > 0 ? 3 / scale : 3
        let imageSize = buttonImageView.sizeThatFits(bounds.size)
        let materialBounds = CGRect(x: outline, y: outline,
                                    width: imageSize.width + 2 * padding,
                                    height: imageSize.height + 2 * padding)
        materialBackgroundView.frame = materialBounds
        let borderBounds = materialBounds.insetBy(dx: -outline, dy: -outline)
        vibrancyBorderView.frame = borderBounds
        vibrancyBorderView.layer.cornerRadius = borderBounds.height / 2
        materialBackgroundView.layer.cornerRadius = borderBounds.height / 2 - outline
        buttonImageView.frame = CGRect(x: borderBounds.midX - imageSize.width / 2,
                                       y: borderBounds.midY - imageSize.height / 2,
                                       width: imageSize.width, height: imageSize.height)
    }
}
