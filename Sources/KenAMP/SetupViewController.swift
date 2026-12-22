import UIKit

/// First-run screen: asks for the KenAMP server address and stores it in
/// UserDefaults. Also used to change the address later. Nothing about the
/// server is baked into the app.
final class SetupViewController: UIViewController, UITextFieldDelegate {

    static let defaultsKey = "kenampBaseURL"

    /// Called after a valid address has been saved.
    var onSave: (() -> Void)?

    private let textField = UITextField()
    private let messageLabel = UILabel()
    private var stackCenterY: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let titleLabel = UILabel()
        titleLabel.text = "KenAMP"
        titleLabel.font = .preferredFont(forTextStyle: .largeTitle)
        titleLabel.textAlignment = .center

        let explainLabel = UILabel()
        explainLabel.text = "Enter the address of your KenAMP page, the same one you open in Safari. It is saved on this phone only."
        explainLabel.font = .preferredFont(forTextStyle: .body)
        explainLabel.numberOfLines = 0
        explainLabel.textAlignment = .center

        textField.placeholder = "http://your-pc-name:8081"
        textField.keyboardType = .URL
        textField.returnKeyType = .go
        textField.delegate = self
        textField.autocapitalizationType = .none
        textField.autocorrectionType = .no
        textField.borderStyle = .roundedRect
        textField.text = UserDefaults.standard.string(forKey: Self.defaultsKey)
        textField.clearButtonMode = .whileEditing

        messageLabel.font = .preferredFont(forTextStyle: .footnote)
        messageLabel.textColor = .systemRed
        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center

        let saveButton = UIButton(type: .system)
        saveButton.setTitle("Save and Open KenAMP", for: .normal)
        saveButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)

        var arranged: [UIView] = [titleLabel, explainLabel, textField, messageLabel, saveButton]
        // A way back out without saving, offered whenever an address is
        // already stored (the Change Address path). On first run there is
        // nothing to go back to, so no Cancel.
        if UserDefaults.standard.string(forKey: Self.defaultsKey) != nil {
            let cancelButton = UIButton(type: .system)
            cancelButton.setTitle("Cancel", for: .normal)
            cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
            arranged.append(cancelButton)
        }

        let stack = UIStackView(arrangedSubviews: arranged)
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        stackCenterY = stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -24),
            stackCenterY!,
            textField.heightAnchor.constraint(equalToConstant: 44)
        ])

        // Keep the form, especially the Save button, above the keyboard on
        // shorter screens.
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardFrameChanged(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    @objc private func keyboardFrameChanged(_ note: Notification) {
        guard let endFrame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let keyboardTop = view.convert(endFrame, from: nil).minY
        let overlap = max(0, view.bounds.height - keyboardTop)
        stackCenterY?.constant = -40 - overlap / 2
        UIView.animate(withDuration: 0.25) { self.view.layoutIfNeeded() }
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        saveTapped()
        return true
    }

    @objc private func saveTapped() {
        guard let url = Self.normalizedURL(from: textField.text) else {
            messageLabel.text = "That does not look like a full address. It should start with http:// and include the port, like :8081 at the end."
            return
        }
        UserDefaults.standard.set(url.absoluteString, forKey: Self.defaultsKey)
        onSave?()
    }

    /// Accepts a typed address, adds http:// if the scheme is missing, and
    /// returns nil unless the result is a usable http or https URL with an
    /// explicit port (KenAMP always runs on one, :8081; a missing port is
    /// the most likely typing slip and would otherwise load port 80 and
    /// fail with a misleading network error).
    static func normalizedURL(from raw: String?) -> URL? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        if !text.contains("://") {
            text = "http://" + text
        }
        guard let url = URL(string: text),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty,
              url.port != nil else {
            return nil
        }
        return url
    }
}
