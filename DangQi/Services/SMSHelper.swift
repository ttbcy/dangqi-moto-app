import MessageUI
import SwiftUI

/// 系统短信发送器：打开系统短信 App，收件人与内容已预填，
/// 由用户在短信 App 内点一下发送。iOS 不允许 App 在后台自动发短信。
struct MessageComposer: UIViewControllerRepresentable {
    var recipients: [String]
    var body: String
    var onFinish: (MessageComposeResult) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = recipients
        vc.body = body
        vc.messageComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let onFinish: (MessageComposeResult) -> Void

        init(onFinish: @escaping (MessageComposeResult) -> Void) {
            self.onFinish = onFinish
        }

        func messageComposeViewController(
            _ controller: MFMessageComposeViewController,
            didFinishWith result: MessageComposeResult
        ) {
            onFinish(result)
            controller.dismiss(animated: true)
        }
    }
}

/// 保养提醒短信文案
func reminderSMSBody(for customer: Customer) -> String {
    var body = "您好，我是荡骑机车工作室，您的\(customer.bikeModel)"
    if !customer.plate.isEmpty {
        body += "（\(customer.plate)）"
    }
    body += "已到保养时间，欢迎预约到店保养。"
    if let latest = customer.latestRecord, let dueDate = latest.nextServiceDate {
        body += "（上次保养 \(dateText(latest.date))，应保养 \(dateText(dueDate))）"
    }
    return body
}
