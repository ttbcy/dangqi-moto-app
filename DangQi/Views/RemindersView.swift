import MessageUI
import SwiftData
import SwiftUI

/// 保养提醒：到期客户列表，一键发短信提醒
struct RemindersView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Customer.createdAt, order: .reverse) private var customers: [Customer]

    @State private var smsCustomer: Customer?
    @State private var showCannotSendAlert = false
    @State private var showSentToast = false

    private var dueCustomers: [Customer] {
        customers.filter { $0.isDue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundColor(Color.racingOrange)
                    Text("短信提醒会打开系统短信 App，内容已预填，点一下发送即可；微信提醒会打开分享框（短信已排除，不会再跳到短信），在里面选微信、再选那位客户发过去。")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.racingOrange.opacity(0.08))

                if dueCustomers.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 44))
                            .foregroundColor(Color.mutedText)
                        Text("暂无到期客户")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                        Text("所有客户的保养都在有效期内。")
                            .font(.system(size: 14))
                            .foregroundColor(Color.mutedText)
                    }
                    Spacer()
                } else {
                    List(dueCustomers) { customer in
                        ReminderRowView(customer: customer) {
                            sendReminder(to: customer)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.garageBackground)
            .navigationTitle("保养提醒")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("保养提醒")
                        .font(.system(size: 17, weight: .bold))
                }
            }
            .sheet(item: $smsCustomer) { customer in
                MessageComposer(
                    recipients: [customer.phone],
                    body: reminderSMSBody(for: customer)
                ) { result in
                    if result == .sent {
                        customer.lastRemindedAt = Date()
                        try? modelContext.save()
                        showSentToast = true
                    }
                }
            }
            .alert("当前设备无法发送短信", isPresented: $showCannotSendAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text("这台设备不支持短信发送（如模拟器或无 SIM 卡），请在真机上使用。")
            }
            .alert("短信已发送", isPresented: $showSentToast) {
                Button("好", role: .cancel) {}
            }
        }
    }

    private func sendReminder(to customer: Customer) {
        if MFMessageComposeViewController.canSendText() {
            smsCustomer = customer
        } else {
            showCannotSendAlert = true
        }
    }
}

private struct ReminderRowView: View {
    let customer: Customer
    let onSend: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(customer.displayName)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Text("\(customer.bikeModel) · \(customer.plate)")
                        .font(.system(size: 14))
                        .foregroundColor(Color.racingOrange)
                }
                Spacer()
                VStack(spacing: 8) {
                    Button(action: onSend) {
                        Text("发短信提醒")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color.racingOrange)
                            .cornerRadius(10)
                    }
                    // 微信提醒：与短信共用同一份文案模板，通过系统分享框选微信客户发送
                    // （不接微信 SDK、不声称能直接发给指定联系人；分享框里已排除短信，不会再跳到短信）
                    WeChatShareButton(text: reminderSMSBody(for: customer)) {
                        Text("微信提醒")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color.wechatGreen)
                            .cornerRadius(10)
                    }
                }
            }
            if let latest = customer.latestRecord {
                HStack(spacing: 12) {
                    Label("距上次保养 \(max(0, -daysFromToday(latest.date))) 天", systemImage: "clock")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                    if let due = latest.nextServiceDate {
                        Label("应保养 \(dateText(due))", systemImage: "calendar")
                            .font(.system(size: 13))
                            .foregroundColor(Color.racingOrange)
                    }
                }
            }
            if !customer.dueReason.isEmpty {
                Text(customer.dueReason)
                    .font(.system(size: 13))
                    .foregroundColor(Color.racingOrange)
            }
            if let reminded = customer.lastRemindedAt {
                Text("已于 \(dateText(reminded)) 提醒过")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }
        }
        .padding(16)
        .background(Color.cardBackground)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.cardBorder, lineWidth: 1)
        )
    }
}
