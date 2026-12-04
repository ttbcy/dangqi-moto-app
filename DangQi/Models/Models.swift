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
    var name: String
    var phone: String
    var wechat: String
    var bikeModel: String
    var displacement: Int
    var plate: String
    var mileage: Int
    var notes: String
    var createdAt: Date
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
    var date: Date
    var typeRaw: String
    var items: [String]
    var cost: Double
    var laborFee: Double
    var mileage: Int
    var nextServiceDate: Date?
    var nextServiceMileage: Int?
    var notes: String
    /// 客户手写签名（PNG 图片数据，可选；客户在师傅手机上直接签名留存确认）
    var signatureData: Data?

    @Relationship(deleteRule: .cascade)
    var parts: [PartItem] = []

    init(
        date: Date = Date(),
        type: ServiceType,
        items: [String] = [],
        cost: Double = 0,
        laborFee: Double = 0,
        mileage: Int = 0,
        nextServiceDate: Date? = nil,
        nextServiceMileage: Int? = nil,
        notes: String = "",
        signatureData: Data? = nil
    ) {
        self.date = date
        self.typeRaw = type.rawValue
        self.items = items
        self.cost = cost
        self.laborFee = laborFee
        self.mileage = mileage
        self.nextServiceDate = nextServiceDate
        self.nextServiceMileage = nextServiceMileage
        self.notes = notes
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

    /// 本次总费用：改装 = 改件合计 + 各改件工时费（+ 旧版整单工时费，兼容 v1.0 数据）；
    /// 保养/维修 = 费用
    var total: Double {
        if type == .modification {
            return partsTotal + partsLaborTotal + laborFee
        }
        return cost
    }
}

/// 一个改件：名称 + 品牌 + 数量 + 单价 + 单独工时费
@Model
final class PartItem {
    var name: String
    var brand: String
    var quantity: Int
    var unitPrice: Double
    var laborFee: Double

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
