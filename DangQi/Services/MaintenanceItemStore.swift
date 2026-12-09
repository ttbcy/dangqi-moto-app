import Foundation

/// 保养项目：基础保养 / 深度保养两类，存在 UserDefaults，跨启动保留。
/// 内置项目是用户电话里定的顺序；用户可以改名、新增、删除。
/// 改名、删除内置项目用“覆盖表”实现，不动内置列表本身。
enum MaintenanceItemStore {

    enum Category: String, CaseIterable {
        case basic = "basic"
        case deep = "deep"

        var title: String {
            switch self {
            case .basic: return "基础保养"
            case .deep: return "深度保养"
            }
        }

        /// 内置项目（顺序就是用户定的顺序）
        var builtins: [String] {
            switch self {
            case .basic:
                return [
                    "机油更换", "机油滤芯清洁", "机油螺丝扭矩确认", "机油滤芯更换",
                    "车辆灯光检查", "刹车制动油检查", "车辆基础清洁", "车辆轮胎胎压检查",
                    "车辆刹车检查", "发动机基础检查", "车辆离合器检查", "轮胎常规检查",
                ]
            case .deep:
                return [
                    "火花塞更换", "水箱冷却液更换", "空气滤芯更换", "轮胎更换",
                    "刹车片更换", "刹车制动油更换", "传动清洁", "传动保养",
                    "齿轮油更换", "链条更换", "牙盘更换",
                ]
            }
        }

        var customKey: String { "dangqi.maintenance.\(rawValue).custom.v1" }
        var renamedKey: String { "dangqi.maintenance.\(rawValue).renamed.v1" }
        var deletedKey: String { "dangqi.maintenance.\(rawValue).deleted.v1" }
    }

    // MARK: - 读取

    /// 当前生效的项目列表：内置（去掉删除的、改名后的）+ 用户新增的
    static func items(for category: Category) -> [String] {
        let renamed = renamedMap(for: category)
        let deleted = Set(deletedBuiltins(for: category))
        var list = category.builtins
            .filter { !deleted.contains($0) }
            .map { renamed[$0] ?? $0 }
        for custom in customItems(for: category) where !list.contains(custom) {
            list.append(custom)
        }
        return list
    }

    /// 该显示名是不是用户自己加的项目
    static func isCustom(_ name: String, in category: Category) -> Bool {
        customItems(for: category).contains(name)
    }

    // MARK: - 增删改

    static func add(_ name: String, to category: Category) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !items(for: category).contains(trimmed) else { return }
        var list = customItems(for: category)
        list.append(trimmed)
        setCustomItems(list, for: category)
    }

    static func remove(_ name: String, from category: Category) {
        // 自定义项目：直接从自定义列表里删
        if customItems(for: category).contains(name) {
            setCustomItems(customItems(for: category).filter { $0 != name }, for: category)
            return
        }
        // 内置项目：记到删除表里（同时清掉改名记录）
        guard let original = originalName(of: name, in: category) else { return }
        var deleted = deletedBuiltins(for: category)
        if !deleted.contains(original) { deleted.append(original) }
        setDeletedBuiltins(deleted, for: category)
        var renamed = renamedMap(for: category)
        renamed.removeValue(forKey: original)
        setRenamedMap(renamed, for: category)
    }

    static func rename(_ name: String, to newName: String, in category: Category) {
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != name, !items(for: category).contains(trimmed) else { return }
        // 自定义项目：原地改名
        if customItems(for: category).contains(name) {
            setCustomItems(customItems(for: category).map { $0 == name ? trimmed : $0 }, for: category)
            return
        }
        // 内置项目：记改名表
        guard let original = originalName(of: name, in: category) else { return }
        var renamed = renamedMap(for: category)
        renamed[original] = trimmed
        setRenamedMap(renamed, for: category)
    }

    // MARK: - 内部存储

    /// 显示名对应的内置原名（改过名的返回原名，没改过的返回自身）；自定义项目返回 nil
    private static func originalName(of displayName: String, in category: Category) -> String? {
        let renamed = renamedMap(for: category)
        if let original = renamed.first(where: { $0.value == displayName })?.key {
            return original
        }
        if category.builtins.contains(displayName) {
            return displayName
        }
        return nil
    }

    private static func customItems(for category: Category) -> [String] {
        guard let data = UserDefaults.standard.data(forKey: category.customKey),
              let list = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return list
    }

    private static func setCustomItems(_ list: [String], for category: Category) {
        let data = try? JSONEncoder().encode(list)
        UserDefaults.standard.set(data, forKey: category.customKey)
    }

    private static func renamedMap(for category: Category) -> [String: String] {
        guard let data = UserDefaults.standard.data(forKey: category.renamedKey),
              let map = try? JSONDecoder().decode([String: String].self, from: data)
        else { return [:] }
        return map
    }

    private static func setRenamedMap(_ map: [String: String], for category: Category) {
        let data = try? JSONEncoder().encode(map)
        UserDefaults.standard.set(data, forKey: category.renamedKey)
    }

    private static func deletedBuiltins(for category: Category) -> [String] {
        guard let data = UserDefaults.standard.data(forKey: category.deletedKey),
              let list = try? JSONDecoder().decode([String].self, from: data)
        else { return [] }
        return list
    }

    private static func setDeletedBuiltins(_ list: [String], for category: Category) {
        let data = try? JSONEncoder().encode(list)
        UserDefaults.standard.set(data, forKey: category.deletedKey)
    }
}
