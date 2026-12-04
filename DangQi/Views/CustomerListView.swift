import SwiftData
import SwiftUI

/// 客户列表：搜索（姓名/电话/微信/车型/车牌/项目）、待提醒徽章、客户卡片
struct CustomerListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Customer.createdAt, order: .reverse) private var customers: [Customer]
    @State private var searchText = ""
    @State private var showNewCustomer = false

    private var dueCount: Int {
        customers.filter { $0.isDue }.count
    }

    private var filteredCustomers: [Customer] {
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        if keyword.isEmpty {
            return customers
        }
        return customers.filter { customer in
            if customer.name.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.phone.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.wechat.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.bikeModel.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.plate.localizedCaseInsensitiveContains(keyword) { return true }
            if customer.records.contains(where: { $0.items.contains { $0.localizedCaseInsensitiveContains(keyword) } }) {
                return true
            }
            return false
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if dueCount > 0 {
                    HStack {
                        Image(systemName: "bell.fill")
                            .foregroundColor(Color.racingOrange)
                        Text("\(dueCount) 位客户待保养提醒")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.racingOrange.opacity(0.15))
                }

                List(filteredCustomers) { customer in
                    NavigationLink(destination: CustomerDetailView(customer: customer)) {
                        CustomerCardView(customer: customer)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            modelContext.delete(customer)
                            try? modelContext.save()
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .background(Color.garageBackground)
            .navigationTitle("客户")
            .searchable(text: $searchText, prompt: "搜姓名 / 电话 / 微信 / 车型 / 车牌 / 项目")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: SearchView()) {
                        Image(systemName: "magnifyingglass.circle")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showNewCustomer = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showNewCustomer) {
                NavigationStack {
                    CustomerFormView()
                }
            }
        }
    }
}

/// 客户卡片
struct CustomerCardView: View {
    let customer: Customer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(customer.displayName)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                if customer.isDue {
                    Text("待提醒")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.racingOrange)
                        .cornerRadius(9)
                }
                Spacer()
                if customer.displacement > 0 {
                    Text("\(customer.displacement)cc")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color.racingOrange)
                }
            }
            Text(customer.bikeModel)
                .font(.system(size: 15))
                .foregroundColor(.white)
            HStack(spacing: 12) {
                if !customer.plate.isEmpty {
                    Label(customer.plate, systemImage: "car.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                Label("\(customer.mileage) km", systemImage: "gauge.with.dots.needle.50percent")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            }
            if let last = customer.lastServiceDate {
                Text("上次保养 \(dateText(last))")
                    .font(.system(size: 13))
                    .foregroundColor(Color.mutedText)
            } else {
                Text("暂无保养记录")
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
