import UIKit

@objc(CKEntryViewBlurrableButtonContainer)
final class CKEntryViewBlurrableButtonContainer: UIView {}

@objc(CKEntryViewButton)
final class CKEntryViewButton: UIView, UIPointerInteractionDelegate {
    enum Kind { case audio, dictation }

    static let buttonSize = CGSize(width: 22, height: 22)
    private let vibrancyView = UIVisualEffectView(effect: nil)
    private let blurrableButtonContainer = CKEntryViewBlurrableButtonContainer()
    private let button = UIButton(type: .system)

    init(type: Kind) {
        super.init(frame: .zero)
        addSubview(vibrancyView)
        blurrableButtonContainer.addSubview(button)
        vibrancyView.contentView.addSubview(blurrableButtonContainer)
        addInteraction(UIPointerInteraction(delegate: self))

        // The recovered text-only fixture suppresses both alternate empty-entry actions.
        isHidden = true
        isOpaque = false
        button.imageView?.contentMode = .scaleAspectFit
        button.imageView?.clipsToBounds = true
        switch type {
        case .audio:
            accessibilityIdentifier = "audioButton"
            isExclusiveTouch = true
            button.setImage(UIImage(named: "AudioMessageEntryViewButton"), for: .normal)
        case .dictation:
            accessibilityIdentifier = "dictationButton"
            let size = UIImage.SymbolConfiguration(textStyle: .body, scale: .medium)
            let weight = UIImage.SymbolConfiguration(weight: .regular)
            button.setImage(UIImage(systemName: "microphone", withConfiguration: size.applying(weight)), for: .normal)
            CKConfigureEntryMicButton(button)
        }
    }

    required init?(coder: NSCoder) { super.init(coder: coder) }

    override func layoutSubviews() {
        super.layoutSubviews()
        vibrancyView.frame = bounds
        blurrableButtonContainer.frame = bounds
        button.frame = convert(bounds, to: blurrableButtonContainer)
    }
}
