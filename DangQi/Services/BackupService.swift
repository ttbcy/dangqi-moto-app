import Foundation
import SwiftData
import UIKit

/// 备份文件格式（JSON，v1）
struct BackupPart: Codable {
    var name: String
    var brand: String
    var quantity: Int
    var unitPrice: Double
    var laborFee: Double
}

struct BackupRecord: Codable {
    var date: Date
    var typeRaw: String
    var items: [String]
    var cost: Double
    var laborFee: Double
    var mileage: Int
    var nextServiceDate: Date?
    var nextServiceMileage: Int?
    var notes: String
    var parts: [BackupPart]
    /// 客户手写签名 PNG 数据（base64，可选）
    var signatureData: Data?
}

struct BackupCustomer: Codable {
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
    var records: [BackupRecord]
}

struct BackupFile: Codable {
    var app: String
    var version: Int
    var exportedAt: Date
    var customers: [BackupCustomer]
}

/// 导入结果汇总
struct ImportSummary {
    var addedCustomers: Int
    var mergedCustomers: Int
    var addedRecords: Int
    var skippedRecords: Int

    var message: String {
        "导入完成：新增 \(addedCustomers) 位客户，合并 \(mergedCustomers) 位客户，新增 \(addedRecords) 条记录，跳过 \(skippedRecords) 条重复记录。"
    }
}

enum BackupError: LocalizedError {
    case invalidFormat
    case readFailed

    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "文件不是有效的荡骑机车工作室备份文件，请选择正确的备份文件（.json）。"
        case .readFailed:
            return "无法读取该文件，请重试。"
        }
    }
}

enum BackupService {
    private static let filePrefix = "荡骑机车工作室"

    private static var dateStamp: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyyMMdd-HHmm"
        return f.string(from: Date())
    }

    // MARK: - JSON 备份导出

    /// 导出全部客户为结构化 JSON 备份文件，返回临时目录里的文件 URL
    static func exportJSON(customers: [Customer]) throws -> URL {
        let file = BackupFile(
            app: "DangQi",
            version: 1,
            exportedAt: Date(),
            customers: customers.map { toBackup($0) }
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(file)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(filePrefix)-备份-\(dateStamp).json")
        try data.write(to: url, options: .atomic)
        return url
    }

    // MARK: - JSON 备份导入

    /// 导入备份文件并合并到当前数据。匹配规则：手机号非空时按手机号匹配，
    /// 否则按车牌号+车型匹配；都没有时按姓名+车型匹配。完全重复的记录跳过。
    static func importBackup(from url: URL, context: ModelContext) throws -> ImportSummary {
        let accessing = url.startAccessingSecurityScopedResource()
        defer {
            if accessing { url.stopAccessingSecurityScopedResource() }
        }
        guard let data = try? Data(contentsOf: url) else {
            throw BackupError.readFailed
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let file = try? decoder.decode(BackupFile.self, from: data),
              file.app == "DangQi", file.version == 1
        else {
            throw BackupError.invalidFormat
        }

        var existing = (try? context.fetch(FetchDescriptor<Customer>())) ?? []
        var summary = ImportSummary(addedCustomers: 0, mergedCustomers: 0, addedRecords: 0, skippedRecords: 0)

        for backupCustomer in file.customers {
            if let target = findMatch(for: backupCustomer, in: existing) {
                summary.mergedCustomers += 1
                let merged = mergeRecords(backupCustomer.records, into: target, context: context)
                summary.addedRecords += merged.added
                summary.skippedRecords += merged.skipped
                // 补全空字段，但不覆盖已有内容
                if target.name.isEmpty { target.name = backupCustomer.name }
                if target.phone.isEmpty { target.phone = backupCustomer.phone }
                if target.wechat.isEmpty { target.wechat = backupCustomer.wechat }
                if target.bikeModel.isEmpty { target.bikeModel = backupCustomer.bikeModel }
                if target.displacement == 0 { target.displacement = backupCustomer.displacement }
                if target.plate.isEmpty { target.plate = backupCustomer.plate }
                if target.mileage < backupCustomer.mileage { target.mileage = backupCustomer.mileage }
            } else {
                let customer = fromBackup(backupCustomer)
                context.insert(customer)
                summary.addedCustomers += 1
                summary.addedRecords += backupCustomer.records.count
                existing.append(customer)
            }
        }
        try? context.save()
        return summary
    }

    private static func findMatch(for backup: BackupCustomer, in existing: [Customer]) -> Customer? {
        if !backup.phone.isEmpty {
            if let hit = existing.first(where: { !$0.phone.isEmpty && $0.phone == backup.phone }) {
                return hit
            }
        }
        if !backup.plate.isEmpty {
            if let hit = existing.first(where: { $0.plate == backup.plate && $0.bikeModel == backup.bikeModel }) {
                return hit
            }
        }
        if !backup.name.isEmpty, !backup.bikeModel.isEmpty {
            return existing.first(where: { $0.name == backup.name && $0.bikeModel == backup.bikeModel })
        }
        return nil
    }

    /// 把备份记录合并进已有客户，返回（新增记录数，跳过的重复记录数）
    private static func mergeRecords(_ backupRecords: [BackupRecord], into customer: Customer, context: ModelContext) -> (added: Int, skipped: Int) {
        var added = 0
        var skipped = 0
        for backupRecord in backupRecords {
            let isDuplicate = customer.records.contains { record in
                record.date == backupRecord.date
                    && record.typeRaw == backupRecord.typeRaw
                    && record.items == backupRecord.items
                    && record.cost == backupRecord.cost
            }
            if isDuplicate {
                skipped += 1
                continue
            }
            let record = fromBackup(backupRecord)
            context.insert(record)
            customer.records.append(record)
            added += 1
        }
        return (added, skipped)
    }

    // MARK: - 模型 <-> 备份转换

    private static func toBackup(_ customer: Customer) -> BackupCustomer {
        BackupCustomer(
            name: customer.name,
            phone: customer.phone,
            wechat: customer.wechat,
            bikeModel: customer.bikeModel,
            displacement: customer.displacement,
            plate: customer.plate,
            mileage: customer.mileage,
            notes: customer.notes,
            createdAt: customer.createdAt,
            lastRemindedAt: customer.lastRemindedAt,
            records: customer.records.map { record in
                BackupRecord(
                    date: record.date,
                    typeRaw: record.typeRaw,
                    items: record.items,
                    cost: record.cost,
                    laborFee: record.laborFee,
                    mileage: record.mileage,
                    nextServiceDate: record.nextServiceDate,
                    nextServiceMileage: record.nextServiceMileage,
                    notes: record.notes,
                    parts: record.parts.map {
                        BackupPart(name: $0.name, brand: $0.brand, quantity: $0.quantity, unitPrice: $0.unitPrice, laborFee: $0.laborFee)
                    },
                    signatureData: record.signatureData
                )
            }
        )
    }

    private static func fromBackup(_ backup: BackupCustomer) -> Customer {
        let customer = Customer(
            name: backup.name,
            phone: backup.phone,
            wechat: backup.wechat,
            bikeModel: backup.bikeModel,
            displacement: backup.displacement,
            plate: backup.plate,
            mileage: backup.mileage,
            notes: backup.notes,
            createdAt: backup.createdAt
        )
        customer.lastRemindedAt = backup.lastRemindedAt
        customer.records = backup.records.map { fromBackup($0) }
        return customer
    }

    private static func fromBackup(_ backup: BackupRecord) -> ServiceRecord {
        let record = ServiceRecord(
            date: backup.date,
            type: ServiceType(rawValue: backup.typeRaw) ?? .maintenance,
            items: backup.items,
            cost: backup.cost,
            laborFee: backup.laborFee,
            mileage: backup.mileage,
            nextServiceDate: backup.nextServiceDate,
            nextServiceMileage: backup.nextServiceMileage,
            notes: backup.notes,
            signatureData: backup.signatureData
        )
        record.parts = backup.parts.map {
            PartItem(name: $0.name, brand: $0.brand, quantity: $0.quantity, unitPrice: $0.unitPrice, laborFee: $0.laborFee)
        }
        return record
    }

    // MARK: - PDF 导出（供查看 / 打印，不能导入）

    /// 导出全部客户资料为 PDF（A4），返回临时目录里的文件 URL
    static func exportPDF(customers: [Customer]) throws -> URL {
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4 @72dpi
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: "荡骑机车工作室 · 客户资料",
            kCGPDFContextCreator as String: "荡骑机车工作室",
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let drawer = PDFDrawer(pageRect: pageRect)
        let data = renderer.pdfData { context in
            drawer.context = context
            drawer.beginPage()
            drawer.drawTitle("荡骑机车工作室 · 客户资料")
            let dateText = dateFormatter.string(from: Date())
            drawer.drawLine("导出日期：\(dateText)　　共 \(customers.count) 位客户", font: .systemFont(ofSize: 11), color: .darkGray)
            drawer.drawRule()
            for customer in customers {
                drawer.drawCustomer(customer)
            }
            drawer.drawLine("—— 本资料由荡骑机车工作室导出，仅供查看与打印 ——", font: .systemFont(ofSize: 10), color: .gray)
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(filePrefix)-客户资料-\(dateStamp).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()
}

/// 简易 PDF 绘制器：跟踪纵向游标，自动换页
private final class PDFDrawer {
    private let pageRect: CGRect
    private let margin: CGFloat = 48
    private let bottomMargin: CGFloat = 56
    private var y: CGFloat = 0
    private var pageNumber = 0
    var context: UIGraphicsPDFRendererContext?

    init(pageRect: CGRect) {
        self.pageRect = pageRect
    }

    private var contentWidth: CGFloat { pageRect.width - margin * 2 }
    private var contentBottom: CGFloat { pageRect.height - bottomMargin }

    func beginPage() {
        context?.beginPage()
        pageNumber += 1
        y = margin
    }

    private func ensureSpace(_ height: CGFloat) {
        if y + height > contentBottom {
            drawFooter()
            beginPage()
        }
    }

    private func drawFooter() {
        let text = "第 \(pageNumber) 页"
        let font = UIFont.systemFont(ofSize: 10)
        let size = text.size(withAttributes: [.font: font])
        text.draw(
            at: CGPoint(x: (pageRect.width - size.width) / 2, y: pageRect.height - 36),
            withAttributes: [.font: font, .foregroundColor: UIColor.gray]
        )
    }

    @discardableResult
    func drawLine(_ text: String, font: UIFont, color: UIColor, indent: CGFloat = 0) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byCharWrapping
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
        let rect = CGRect(x: margin + indent, y: y, width: contentWidth - indent, height: .greatestFiniteMagnitude)
        let bounding = (text as NSString).boundingRect(with: CGSize(width: rect.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
        ensureSpace(bounding.height)
        (text as NSString).draw(with: CGRect(x: rect.minX, y: y, width: rect.width, height: bounding.height), options: [.usesLineFragmentOrigin], attributes: attributes, context: nil)
        y += bounding.height + 4
        return bounding.height
    }

    func drawTitle(_ text: String) {
        let font = UIFont.boldSystemFont(ofSize: 22)
        let size = (text as NSString).size(withAttributes: [.font: font])
        ensureSpace(size.height)
        (text as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: font, .foregroundColor: UIColor.black])
        y += size.height + 10
    }

    func drawRule() {
        ensureSpace(10)
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
        UIColor.lightGray.setStroke()
        path.lineWidth = 1
        path.stroke()
        y += 12
    }

    func drawCustomer(_ customer: Customer) {
        // 客户标题
        let titleParts = [customer.displayName, customer.bikeModel].filter { !$0.isEmpty }
        let title = titleParts.joined(separator: " · ")
        ensureSpace(24)
        drawLine(title, font: .boldSystemFont(ofSize: 16), color: .black)
        // 信息行
        var info: [String] = []
        if !customer.phone.isEmpty { info.append("电话：\(customer.phone)") }
        if !customer.wechat.isEmpty { info.append("微信：\(customer.wechat)") }
        if customer.displacement > 0 { info.append("排量：\(customer.displacement)cc") }
        if !customer.plate.isEmpty { info.append("车牌：\(customer.plate)") }
        info.append("当前里程：\(customer.mileage) km")
        if !customer.notes.isEmpty { info.append("备注：\(customer.notes)") }
        drawLine(info.joined(separator: "　　"), font: .systemFont(ofSize: 11), color: .darkGray)
        // 服务记录
        let sorted = customer.records.sorted { $0.date > $1.date }
        if sorted.isEmpty {
            drawLine("暂无服务记录。", font: .systemFont(ofSize: 11), color: .gray)
        } else {
            drawLine("服务记录（\(sorted.count) 条）：", font: .boldSystemFont(ofSize: 12), color: .black)
            for record in sorted {
                var line = "\(dateText(record.date))　\(record.type.rawValue)　"
                line += record.items.isEmpty ? "" : record.items.joined(separator: "、") + "　"
                line += "\(moneyText(record.total))　\(record.mileage) km"
                if let next = record.nextServiceDate {
                    line += "　下次保养 \(dateText(next))"
                }
                drawLine(line, font: .systemFont(ofSize: 11), color: .black)
                for part in record.parts {
                    var partLine = "　　改件：\(part.name)"
                    if !part.brand.isEmpty { partLine += "（\(part.brand)）" }
                    partLine += " ×\(part.quantity)　\(moneyText(part.subtotal))"
                    if part.laborFee > 0 { partLine += "　工时 \(moneyText(part.laborFee))" }
                    drawLine(partLine, font: .systemFont(ofSize: 11), color: .darkGray)
                }
                if !record.notes.isEmpty {
                    drawLine("　　备注：\(record.notes)", font: .systemFont(ofSize: 11), color: .darkGray)
                }
                if let data = record.signatureData, let image = UIImage(data: data) {
                    drawSignature(image)
                }
            }
        }
        y += 8
        drawRule()
    }

    /// 在 PDF 里画客户签名图片（按宽度缩放，最高 56pt）
    func drawSignature(_ image: UIImage) {
        let maxWidth: CGFloat = 200
        let maxHeight: CGFloat = 56
        let scale = min(maxWidth / image.size.width, maxHeight / image.size.height, 1)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        ensureSpace(size.height + 18)
        drawLine("　　客户签名：", font: .systemFont(ofSize: 11), color: .darkGray)
        image.draw(in: CGRect(x: margin + 16, y: y, width: size.width, height: size.height))
        y += size.height + 4
    }
}
