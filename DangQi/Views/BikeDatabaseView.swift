import SwiftUI

/// 摩托车数据库：模糊搜索车型与保养机油量（服务参考）。
/// 传入 onSelect 时作为选择器使用（建档时选车型）；不传时为浏览模式。
struct BikeDatabaseView: View {
    var onSelect: ((BikeModel) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedBrand: String? = nil

    private var brands: [String] {
        BikeDatabase.brands
    }

    private var filtered: [BikeModel] {
        BikeDatabase.search(query: searchText, brand: selectedBrand)
    }

    var body: some View {
        List {
            if BikeDatabase.all.isEmpty {
                Text("数据库未加载，请检查 App 安装包。")
                    .foregroundColor(Color.mutedText)
                    .listRowBackground(Color.clear)
            } else {
                // 维修手册入口
                Section {
                    NavigationLink(destination: ManualsView()) {
                        HStack {
                            Image(systemName: "wrench.and.screwdriver.fill")
                                .foregroundColor(Color.racingOrange)
                            Text("维修手册")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text("按车型搜手册")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13))
                                .foregroundColor(Color.mutedText)
                        }
                    }
                    .listRowBackground(Color.cardBackground)
                }

                // 品牌筛选
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            BrandChip(title: "全部品牌", selected: selectedBrand == nil) {
                                selectedBrand = nil
                            }
                            ForEach(brands, id: \.self) { brand in
                                BrandChip(title: brand, selected: selectedBrand == brand) {
                                    selectedBrand = (selectedBrand == brand) ? nil : brand
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                }

                Section(header: Text("共 \(filtered.count) 款车型")) {
                    ForEach(filtered) { bike in
                        Button {
                            if let onSelect = onSelect {
                                onSelect(bike)
                                dismiss()
                            }
                        } label: {
                            BikeRow(bike: bike)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.cardBackground)
                    }
                }

                Section {
                    Text("机油量为保养服务参考（以含机滤更换为准），不同年款可能略有差异，请以车辆说明书为准。")
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.garageBackground)
        .navigationTitle(onSelect == nil ? "摩托车数据库" : "选择车型")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "搜品牌 / 车型 / 排量，支持模糊搜，如 忍者400")
        .hideKeyboardOnTap()
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if onSelect != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

private struct BrandChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(selected ? .white : Color.mutedText)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(selected ? Color.racingOrange : Color.white.opacity(0.1))
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}

/// 数据库里一条车型
struct BikeRow: View {
    let bike: BikeModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(bike.displayName)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(bike.displacementCc)cc")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color.racingOrange)
            }
            HStack(spacing: 10) {
                Text(bike.categoryName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.15))
                    .cornerRadius(8)
                if !bike.modelCn.isEmpty, bike.modelCn != bike.model {
                    Text(bike.modelCn)
                        .font(.system(size: 13))
                        .foregroundColor(Color.mutedText)
                }
            }
            if let oil = bike.oilCapacityLiters {
                Text("保养机油约 \(formatLiters(oil)) L（含机滤）")
                    .font(.system(size: 14))
                    .foregroundColor(Color.racingOrange)
            } else {
                Text("保养机油量未收录")
                    .font(.system(size: 14))
                    .foregroundColor(Color.mutedText)
            }
        }
        .padding(.vertical, 4)
    }
}
