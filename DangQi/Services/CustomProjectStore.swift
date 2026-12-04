import Foundation

/// 自定义维修项目：用户自己添加的项目，存在 UserDefaults，跨启动保留。
enum CustomProjectStore {
    private static let key = "dangqi.customProjects.v1"

    /// 内置常用项目
    static let builtins: [String] = [
        "换机油", "换机滤", "换刹车片", "换轮胎", "换链条",
        "换火花塞", "洗链条", "调气门", "换空滤", "换刹车油",
        "改排气", "改避震", "改刹车", "改轮毂", "改车灯", "改坐垫",
    ]

    /// 用户自定义的项目
    static var customProjects: [String] {
        get {
            guard let data = UserDefaults.standard.data(forKey: key),
                  let list = try? JSONDecoder().decode([String].self, from: data)
            else {
                return []
            }
            return list
        }
        set {
            let data = try? JSONEncoder().encode(newValue)
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    /// 全部可选项目：内置 + 自定义（去重）
    static var allProjects: [String] {
        builtins + customProjects.filter { !builtins.contains($0) }
    }

    static func isCustom(_ name: String) -> Bool {
        customProjects.contains(name)
    }

    static func add(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !allProjects.contains(trimmed) else { return }
        var list = customProjects
        list.append(trimmed)
        customProjects = list
    }

    static func remove(_ name: String) {
        customProjects = customProjects.filter { $0 != name }
    }
}
