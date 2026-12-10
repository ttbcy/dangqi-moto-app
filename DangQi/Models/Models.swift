import Foundation
import SwiftData
import SwiftUI

/// 服务类型：保养 / 维修 / 改装
enum ServiceType: String, CaseIterable, Codable {
    case maintenance = "保养"
    case repair = "维修"
    case modification = "改装"

    var color: Color {
        switch self {
        case .maintenance: return Color(red: 0.2, green: 0.7, blue: 0.4)
        case .repair: return Color(red: 0.3, green: 0.6, blue: 1.0)
        case .modification: return Color.racingOrange
        }
    }
}

/// 客户档案
@Model
final class Customer {
    // 注意：所有非可选属性都必须带默认值，否则 SwiftData 轻量迁移时
    // 给旧数据库加新列会失败，容器创建失败后 App 会静默退回内存存储，
    // 数据在每次重启后丢失（v1.1 的 PartItem.laborFee 就是这么出问题的）。
    var name: String = ""
    var phone: String = ""
    var wechat: String = ""
    var bikeModel: String = ""
    var displacement: Int = 0
    var plate: String = ""
    var mileage: Int = 0
    var notes: String = ""
    var createdAt: Date = Date()
    var lastRemindedAt: Date?

    @Relationship(deleteRule: .cascade)
    var records: [ServiceRecord] = []

    init(
        name: String,
        phone: String,
        wechat: String = "",
        bikeModel: String,
        displacement: Int = 0,
        plate: String = "",
        mileage: Int = 0,
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.name = name
        self.phone = phone
        self.wechat = wechat
        self.bikeModel = bikeModel
        self.displacement = displacement
        self.plate = plate
        self.mileage = mileage
        self.notes = notes
        self.createdAt = createdAt
    }

    /// 列表显示名：姓名为空时用车型，车型为空时用车牌，都没有时显示“未命名客户”
    var displayName: String {
        if !name.isEmpty { return name }
        if !bikeModel.isEmpty { return bikeModel }
        if !plate.isEmpty { return plate }
        return "未命名客户"
    }

    /// 最近一条记录（按日期）
    var latestRecord: ServiceRecord? {
        records.sorted { $0.date > $1.date }.first
    }

    /// 上次服务日期
    var lastServiceDate: Date? {
        latestRecord?.date
    }

    /// 是否到期保养：下次保养日期已到，或当前里程已达到下次保养里程
    var isDue: Bool {
        guard let latest = latestRecord else { return false }
        if let dueDate = latest.nextServiceDate, dueDate <= Date() {
            return true
        }
        if let dueMileage = latest.nextServiceMileage, mileage >= dueMileage {
            return true
        }
        return false
    }

    /// 当前这条保养提醒是否已完成（看最近一条记录）
    var isReminderCompleted: Bool {
        latestRecord?.reminderCompleted ?? false
    }

    /// 到期原因文案
    var dueReason: String {
        guard let latest = latestRecord else { return "" }
        var reasons: [String] = []
        if let dueDate = latest.nextServiceDate, dueDate <= Date() {
            let days = -daysFromToday(dueDate)
            if days <= 0 {
                reasons.append("今天应保养")
            } else {
                reasons.append("已逾期 \(days) 天")
            }
        }
        if let dueMileage = latest.nextServiceMileage, mileage >= dueMileage {
            reasons.append("里程已达 \(mileage) km，超过保养里程 \(dueMileage) km")
        }
        return reasons.joined(separator: "；")
    }
}

/// 一次维修 / 保养 / 改装记录
@Model
final class ServiceRecord {
    // 非可选属性必须带默认值，原因同 Customer（保证旧库能轻量迁移）。
    var date: Date = Date()
    var typeRaw: String = ServiceType.maintenance.rawValue
    var items: [String] = []
    /// 检查发现有问题的保养项目（保养页面打 ✗ 的）；旧记录默认空
    var issueItems: [String] = []
    /// 改装/维修项目每项的配件费用（项目名 → 金额）；旧记录默认空
    var itemPartsCosts: [String: Double] = [:]
    /// 改装/维修项目每项的工时费（项目名 → 金额）；旧记录默认空
    var itemLaborFees: [String: Double] = [:]
    var cost: Double = 0
    var laborFee: Double = 0
    var mileage: Int = 0
    var nextServiceDate: Date?
    var nextServiceMileage: Int?
    var notes: String = ""
    /// 本次保养用的机油品牌（师傅在保养页面自填，如“壳牌”）；旧记录默认空
    var oilBrand: String = ""
    /// 本次保养用的机油滤芯品牌（师傅在保养页面自填，如“马勒”）；旧记录默认空
    var oilFilterBrand: String = ""
    /// 客户手写签名（PNG 图片数据，可选；客户在师傅手机上直接签名留存确认）
    var signatureData: Data?
    /// 该次保养提醒是否已完成（师傅在提醒页点“已完成提醒”后置 true）；
    /// 完成后不再出现在保养提醒页，改在已提醒页里；下次记新记录时新记录默认 false，会重新出现。
    /// 带默认值，旧库轻量迁移安全（见 v1.1.4 的教训）。
    var reminderCompleted: Bool = false
    /// 完成提醒的时间（已提醒页显示“已于某日完成提醒”用）
    var reminderCompletedAt: Date?

    @Relationship(deleteRule: .cascade)
    var parts: [PartItem] = []

    init(
        date: Date = Date(),
        type: ServiceType,
        items: [String] = [],
        issueItems: [String] = [],
        itemPartsCosts: [String: Double] = [:],
        itemLaborFees: [String: Double] = [:],
        cost: Double = 0,
        laborFee: Double = 0,
        mileage: Int = 0,
        nextServiceDate: Date? = nil,
        nextServiceMileage: Int? = nil,
        notes: String = "",
        oilBrand: String = "",
        oilFilterBrand: String = "",
        signatureData: Data? = nil
    ) {
        self.date = date
        self.typeRaw = type.rawValue
        self.items = items
        self.issueItems = issueItems
        self.itemPartsCosts = itemPartsCosts
        self.itemLaborFees = itemLaborFees
        self.cost = cost
        self.laborFee = laborFee
        self.mileage = mileage
        self.nextServiceDate = nextServiceDate
        self.nextServiceMileage = nextServiceMileage
        self.notes = notes
        self.oilBrand = oilBrand
        self.oilFilterBrand = oilFilterBrand
        self.signatureData = signatureData
    }

    var type: ServiceType {
        ServiceType(rawValue: typeRaw) ?? .maintenance
    }

    /// 改件合计
    var partsTotal: Double {
        parts.reduce(0) { $0 + $1.subtotal }
    }

    /// 改装工时合计：每个改件单独的工时费之和
    var partsLaborTotal: Double {
        parts.reduce(0) { $0 + $1.laborFee }
    }

    /// 改装/维修项目配件费用合计（每项小项目单独填的配件费之和）
    var itemPartsCostsTotal: Double {
        itemPartsCosts.values.reduce(0, +)
    }

    /// 改装/维修项目工时费合计（每项小项目单独填的工时费之和）
    var itemLaborFeesTotal: Double {
        itemLaborFees.values.reduce(0, +)
    }

    /// 本次总费用：改装 = 各项目配件费 + 各项目工时费 + 改件合计 + 各改件工时费（+ 旧版整单工时费，兼容 v1.0 数据）；
    /// 维修 = 费用（整单）+ 各项目配件费 + 各项目工时费；保养 = 费用
    var total: Double {
        if type == .modification {
            return itemPartsCostsTotal + itemLaborFeesTotal + partsTotal + partsLaborTotal + laborFee
        }
        if type == .repair {
            return cost + itemPartsCostsTotal + itemLaborFeesTotal
        }
        return cost
    }
}

/// 一个改件：名称 + 品牌 + 数量 + 单价 + 单独工时费
@Model
final class PartItem {
    // 非可选属性必须带默认值，原因同 Customer。
    // v1.1 新增的 laborFee 当时没有默认值，导致从 v1.0 升级上来的旧库
    // 无法迁移，持久化容器创建失败，App 静默退回内存存储，数据每次重启丢失。
    var name: String = ""
    var brand: String = ""
    var quantity: Int = 1
    var unitPrice: Double = 0
    var laborFee: Double = 0

    init(name: String, brand: String, quantity: Int = 1, unitPrice: Double = 0, laborFee: Double = 0) {
        self.name = name
        self.brand = brand
        self.quantity = quantity
        self.unitPrice = unitPrice
        self.laborFee = laborFee
    }

    var subtotal: Double {
        Double(quantity) * unitPrice
    }

    /// 该改件小计（含工时费）
    var partTotal: Double {
        subtotal + laborFee
    }
}
