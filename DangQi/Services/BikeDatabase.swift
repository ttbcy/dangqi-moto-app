import Foundation

/// 摩托车数据库条目（来自绑定的 moto-database.json）
struct BikeModel: Codable, Identifiable, Hashable {
    var brand: String
    var brandEn: String
    var model: String
    var modelCn: String
    var displacementCc: Int
    var category: String
    var oilCapacityLiters: Double?
    var oilCapacityWithoutFilterLiters: Double?
    var source: String?
    /// 款型年份（如 2025），未知时为空
    var modelYear: Int?

    var id: String { brand + "|" + model }

    enum CodingKeys: String, CodingKey {
        case brand
        case brandEn = "brand_en"
        case model
        case modelCn = "model_cn"
        case displacementCc = "displacement_cc"
        case category
        case oilCapacityLiters = "oil_capacity_liters"
        case oilCapacityWithoutFilterLiters = "oil_capacity_without_filter_liters"
        case source
        case modelYear = "model_year"
    }

    /// 显示名：品牌 + 车型，如“川崎 Ninja 400”
    var displayName: String { "\(brand) \(model)" }

    /// 类别中文名
    var categoryName: String {
        switch category {
        case "street": return "街车"
        case "sport": return "跑车"
        case "ADV": return "ADV"
        case "cruiser": return "巡航"
        case "scooter": return "踏板"
        case "offroad": return "越野"
        default: return "其他"
        }
    }

    /// 保养参考文案：机油量（仅作服务参考，未收录时如实说明）
    var oilReferenceText: String {
        if let oil = oilCapacityLiters {
            var text = "保养参考：机油约 \(formatLiters(oil)) L（含机滤）"
            if let without = oilCapacityWithoutFilterLiters {
                text += "，\(formatLiters(without)) L（不含机滤）"
            }
            return text
        }
        return "保养参考：该车型机油量未收录"
    }
}

/// 升数格式化：2.0 显示为 2，2.6 显示为 2.6
func formatLiters(_ value: Double) -> String {
    if value.truncatingRemainder(dividingBy: 1) == 0 {
        return String(format: "%.0f", value)
    }
    return String(format: "%.1f", value)
}

/// 数据库文件格式：{"data_as_of": "2026-12-04", "models": [...]}（兼容旧版纯数组）
private struct BikeDatabaseFile: Codable {
    var dataAsOf: String?
    var models: [BikeModel]

    enum CodingKeys: String, CodingKey {
        case dataAsOf = "data_as_of"
        case models
    }
}

/// 摩托车数据库：启动时从绑定的 moto-database.json 加载一次
enum BikeDatabase {
    static let all: [BikeModel] = load()

    /// 数据截止日期（文件头 data_as_of，未提供时为空）
    static let dataAsOf: String? = loadDataAsOf()

    private static func loadDataAsOf() -> String? {
        guard let url = Bundle.main.url(forResource: "moto-database", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(BikeDatabaseFile.self, from: data)
        else {
            return nil
        }
        return file.dataAsOf
    }

    private static func load() -> [BikeModel] {
        guard let url = Bundle.main.url(forResource: "moto-database", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else {
            return []
        }
        if let file = try? JSONDecoder().decode(BikeDatabaseFile.self, from: data) {
            return file.models
        }
        // 兼容旧版纯数组格式
        return (try? JSONDecoder().decode([BikeModel].self, from: data)) ?? []
    }

    /// 所有品牌（按出现顺序去重）
    static var brands: [String] {
        var seen: [String] = []
        for model in all where !seen.contains(model.brand) {
            seen.append(model.brand)
        }
        return seen
    }

    /// 按品牌和关键词筛选
    static func search(query: String, brand: String? = nil) -> [BikeModel] {
        let keyword = query.trimmingCharacters(in: .whitespaces).lowercased()
        return all.filter { model in
            if let brand = brand, model.brand != brand {
                return false
            }
            if keyword.isEmpty {
                return true
            }
            let haystack = "\(model.brand) \(model.brandEn) \(model.model) \(model.modelCn) \(model.displacementCc)"
                .lowercased()
            // 支持按排量数字搜，如搜“400”能找到 399cc 的车
            return haystack.contains(keyword)
        }
    }

    /// 按客户档案里的车型文字反查数据库条目（去掉空格、忽略大小写做包含匹配）
    static func lookup(modelName: String) -> BikeModel? {
        let normalized = normalize(modelName)
        guard !normalized.isEmpty else { return nil }
        // 先找显示名完全相等的
        if let exact = all.first(where: { normalize($0.displayName) == normalized }) {
            return exact
        }
        // 再找车型名相等的
        if let byModel = all.first(where: { normalize($0.model) == normalized }) {
            return byModel
        }
        // 最后找包含关系的（档案里写“川崎 Ninja 400”能匹配到 Ninja 400）
        return all.first { model in
            let display = normalize(model.displayName)
            let modelOnly = normalize(model.model)
            return display.contains(normalized) || normalized.contains(display)
                || modelOnly.contains(normalized) || normalized.contains(modelOnly)
        }
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "·", with: "")
            .replacingOccurrences(of: "-", with: "")
    }
}
