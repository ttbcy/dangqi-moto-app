import Foundation
import SwiftData

/// 首次启动写入示例客户与记录，方便立刻演示。
/// 数据为空时可随时调用；设置页提供清空与恢复。
func seedIfNeeded(context: ModelContext) {
    let count = (try? context.fetchCount(FetchDescriptor<Customer>())) ?? 0
    if count > 0 { return }
    seedSampleData(context: context)
}

func seedSampleData(context: ModelContext) {
    let calendar = Calendar.current
    func daysAgo(_ n: Int) -> Date {
        calendar.date(byAdding: .day, value: -n, to: Date()) ?? Date()
    }
    func daysLater(_ n: Int) -> Date {
        calendar.date(byAdding: .day, value: n, to: Date()) ?? Date()
    }

    // 王磊：川崎 Ninja 400，改装 + 保养各一笔，保养已到期
    let wang = Customer(
        name: "王磊",
        phone: "13812345678",
        wechat: "wanglei_moto",
        bikeModel: "川崎 Ninja 400",
        displacement: 399,
        plate: "豫A·88888",
        mileage: 15200,
        notes: "喜欢跑山，定期保养"
    )
    let wangMod = ServiceRecord(
        date: daysAgo(50),
        type: .modification,
        items: ["改排气", "改刹车", "改避震", "换链条"],
        laborFee: 0,
        mileage: 14800,
        nextServiceDate: daysAgo(35),
        nextServiceMileage: 15500,
        notes: "整车改装，客户很满意"
    )
    wangMod.parts = [
        PartItem(name: "排气", brand: "天蝎 Akrapovič", quantity: 1, unitPrice: 4800, laborFee: 300),
        PartItem(name: "前刹车卡钳", brand: "Brembo", quantity: 1, unitPrice: 2300, laborFee: 150),
        PartItem(name: "后避震", brand: "欧林斯 Öhlins", quantity: 1, unitPrice: 6800, laborFee: 250),
        PartItem(name: "链条", brand: "DID", quantity: 1, unitPrice: 680, laborFee: 100),
    ]
    let wangService = ServiceRecord(
        date: daysAgo(35),
        type: .maintenance,
        items: ["换机油", "换机滤"],
        cost: 320,
        mileage: 15000,
        nextServiceDate: daysAgo(1),
        nextServiceMileage: 15500,
        notes: "常规保养"
    )
    wang.records = [wangMod, wangService]

    // 赵强：本田 CB400，保养已到期
    let zhao = Customer(
        name: "赵强",
        phone: "13987654321",
        wechat: "zhaoqiang666",
        bikeModel: "本田 CB400",
        displacement: 399,
        plate: "豫A·K1234",
        mileage: 9800
    )
    let zhaoService = ServiceRecord(
        date: daysAgo(42),
        type: .maintenance,
        items: ["换机油", "换机滤", "换刹车片"],
        cost: 560,
        mileage: 9600,
        nextServiceDate: daysAgo(3),
        nextServiceMileage: 10300,
        notes: ""
    )
    zhao.records = [zhaoService]

    // 陈志：豪爵 DR300，里程已超保养里程
    let chen = Customer(
        name: "陈志",
        phone: "13755556666",
        wechat: "chenzhi_moto",
        bikeModel: "豪爵 DR300",
        displacement: 300,
        plate: "豫A·M5678",
        mileage: 15200
    )
    let chenOld = ServiceRecord(
        date: daysAgo(90),
        type: .maintenance,
        items: ["换机油"],
        cost: 180,
        mileage: 14000,
        nextServiceDate: daysAgo(30),
        nextServiceMileage: 14500,
        notes: ""
    )
    let chenRepair = ServiceRecord(
        date: daysAgo(3),
        type: .repair,
        items: ["换轮胎"],
        cost: 900,
        mileage: 14800,
        nextServiceDate: daysLater(60),
        nextServiceMileage: 15000,
        notes: "后轮扎钉，更换新胎"
    )
    chen.records = [chenOld, chenRepair]

    context.insert(wang)
    context.insert(zhao)
    context.insert(chen)
    try? context.save()
}

/// 删除全部客户（记录与改件随之级联删除）
func deleteAllData(context: ModelContext) {
    let customers = (try? context.fetch(FetchDescriptor<Customer>())) ?? []
    for customer in customers {
        context.delete(customer)
    }
    try? context.save()
}
