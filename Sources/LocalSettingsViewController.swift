import UIKit

@objc(LocalSettingsViewController)
public final class LocalSettingsViewController: UITableViewController {
    private enum Section: Int, CaseIterable {
        case stars
        case gram
        case gifts
        case options
    }

    private var gifts: [LocalGiftRecord] = []

    public init() {
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        super.init(style: .insetGrouped)
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        title = "LocalGram"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(dismissSelf)
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reloadData),
            name: Notification.Name("LocalGramStoreDidUpdate"),
            object: nil
        )
        reloadData()
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }

    @objc private func reloadData() {
        gifts = LocalStore.shared.allGifts()
        tableView.reloadData()
    }

    public override func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    public override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .stars: return "Локальный баланс Stars"
        case .gram: return "Локальный баланс GRAM"
        case .gifts: return "Локальные подарки и NFT (\(gifts.count))"
        case .options: return "Настройки"
        }
    }

    public override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .stars: return 4
        case .gram: return 4
        case .gifts: return max(1, gifts.count) + 1
        case .options: return 2
        }
    }

    public override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        cell.accessoryType = .none

        switch Section(rawValue: indexPath.section)! {
        case .stars:
            switch indexPath.row {
            case 0:
                cell.textLabel?.text = "Баланс Stars"
                cell.detailTextLabel?.text = "\(LocalStore.shared.starsBalance) ★"
                cell.selectionStyle = .none
            case 1:
                cell.textLabel?.text = "+1 000 Stars"
                cell.textLabel?.textColor = .systemBlue
            case 2:
                cell.textLabel?.text = "-1 000 Stars"
                cell.textLabel?.textColor = .systemOrange
            default:
                cell.textLabel?.text = "Задать точное значение..."
                cell.textLabel?.textColor = .systemBlue
            }

        case .gram:
            let gramValue = Double(LocalStore.shared.gramBalanceNano) / 1_000_000_000.0
            switch indexPath.row {
            case 0:
                cell.textLabel?.text = "Баланс GRAM"
                cell.detailTextLabel?.text = String(format: "%.2f GRAM", gramValue)
                cell.selectionStyle = .none
            case 1:
                cell.textLabel?.text = "+100 GRAM"
                cell.textLabel?.textColor = .systemBlue
            case 2:
                cell.textLabel?.text = "-100 GRAM"
                cell.textLabel?.textColor = .systemOrange
            default:
                cell.textLabel?.text = "Задать точное значение..."
                cell.textLabel?.textColor = .systemBlue
            }

        case .gifts:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Добавить подарок / NFT в профиль..."
                cell.textLabel?.textColor = .systemBlue
            } else if gifts.isEmpty {
                cell.textLabel?.text = "Нет локальных подарков"
                cell.textLabel?.textColor = .secondaryLabel
                cell.selectionStyle = .none
            } else {
                let gift = gifts[indexPath.row - 1]
                let tag = gift.isNFT ? "NFT" : "Подарок"
                cell.textLabel?.text = "[\(tag)] \(gift.title)"
                cell.detailTextLabel?.text = "Peer \(gift.peerId) • \(gift.starsCost)★"
            }

        case .options:
            if indexPath.row == 0 {
                cell.textLabel?.text = "Списывать баланс при отправке"
                let sw = UISwitch()
                sw.isOn = LocalStore.shared.autoDeductOnSend
                sw.addTarget(self, action: #selector(toggleAutoDeduct(_:)), for: .valueChanged)
                cell.accessoryView = sw
                cell.selectionStyle = .none
            } else {
                cell.textLabel?.text = "Сбросить локальные данные"
                cell.textLabel?.textColor = .systemRed
            }
        }
        return cell
    }

    public override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section)! {
        case .stars:
            if indexPath.row == 1 {
                LocalStore.shared.adjustStars(by: 1000)
            } else if indexPath.row == 2 {
                LocalStore.shared.adjustStars(by: -1000)
            } else if indexPath.row == 3 {
                promptNumber(title: "Баланс Stars", message: "Введите количество Stars") { val in
                    LocalStore.shared.starsBalance = Int64(val)
                }
            }

        case .gram:
            if indexPath.row == 1 {
                LocalStore.shared.adjustGram(byNano: 100_000_000_000)
            } else if indexPath.row == 2 {
                LocalStore.shared.adjustGram(byNano: -100_000_000_000)
            } else if indexPath.row == 3 {
                promptNumber(title: "Баланс GRAM", message: "Введите количество GRAM") { val in
                    LocalStore.shared.gramBalanceNano = Int64(val * 1_000_000_000.0)
                }
            }

        case .gifts:
            if indexPath.row == 0 {
                promptAddGift()
            } else if !gifts.isEmpty {
                let gift = gifts[indexPath.row - 1]
                LocalStore.shared.removeGift(id: gift.id)
            }

        case .options:
            if indexPath.row == 1 {
                LocalStore.shared.resetAll()
            }
        }
    }

    @objc private func toggleAutoDeduct(_ sender: UISwitch) {
        LocalStore.shared.autoDeductOnSend = sender.isOn
    }

    private func promptNumber(title: String, message: String, completion: @escaping (Double) -> Void) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.keyboardType = .decimalPad
            tf.placeholder = "0"
        }
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Сохранить", style: .default) { _ in
            let text = alert.textFields?.first?.text?.replacingOccurrences(of: ",", with: ".") ?? "0"
            if let num = Double(text) {
                completion(max(0, num))
            }
        })
        present(alert, animated: true)
    }

    private func promptAddGift() {
        let alert = UIAlertController(
            title: "Новый локальный подарок / NFT",
            message: "Укажите Peer ID, название и стоимость в Stars",
            preferredStyle: .alert
        )
        alert.addTextField { $0.placeholder = "Peer ID (например 0 для себя)"; $0.keyboardType = .numberPad }
        alert.addTextField { $0.placeholder = "Название (например Plush Pepe)" }
        alert.addTextField { $0.placeholder = "Цена в Stars (например 500)"; $0.keyboardType = .numberPad }

        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        alert.addAction(UIAlertAction(title: "Добавить как подарок", style: .default) { _ in
            self.createGiftFromAlert(alert, isNFT: false)
        })
        alert.addAction(UIAlertAction(title: "Добавить как NFT", style: .default) { _ in
            self.createGiftFromAlert(alert, isNFT: true)
        })
        present(alert, animated: true)
    }

    private func createGiftFromAlert(_ alert: UIAlertController, isNFT: Bool) {
        let peerId = Int64(alert.textFields?[0].text ?? "0") ?? 0
        let title = (alert.textFields?[1].text ?? "").isEmpty ? "Local Gift" : alert.textFields![1].text!
        let cost = Int64(alert.textFields?[2].text ?? "100") ?? 100
        let record = LocalGiftRecord(
            peerId: peerId,
            giftId: Int64.random(in: 100000...999999),
            title: title,
            starsCost: cost,
            isNFT: isNFT
        )
        if !LocalStore.shared.addGift(record) {
            let err = UIAlertController(
                title: "Недостаточно Stars",
                message: "Пополните локальный баланс Stars в меню LocalGram.",
                preferredStyle: .alert
            )
            err.addAction(UIAlertAction(title: "OK", style: .default))
            present(err, animated: true)
        }
    }
}

@objc(LocalGramBridge)
public final class LocalGramBridge: NSObject {
    @objc public static func openSettings(from presenter: UIViewController?) {
        let vc = LocalSettingsViewController()
        let nav = UINavigationController(rootViewController: vc)
        nav.modalPresentationStyle = .formSheet
        let target = presenter ?? topViewController()
        target?.present(nav, animated: true)
    }

    @objc public static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
        var top = keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
