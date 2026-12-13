import AppKit

struct LabelBox:Codable {
    let text:String
    let x,y,w,h:Double
}

// Record filtered storage pages only, never the status bar or other phone screens.
struct GridPage:Codable {
    let boxes:[LabelBox]
    let query:String
    let count:Int
    let width,height:Int
    static let folder = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Inventory/Pages")
    init?(_ image:CGImage, _ value:Reading) {
        guard value.raw.uppercased().contains("TAGS"),
              value.raw.uppercased().contains("EGGS"),
              value.raw.uppercased().contains("EVOLUTION") else { return nil }
        boxes = value.labels
        width = image.width
        height = image.height
        let q = boxes.filter { $0.x>0.23 && $0.x<0.75 && $0.y>0.15 && $0.y<0.25 && $0.w>0.065 }.map(\.text).joined().lowercased().replacingOccurrences(of:" ",with:"")
        query = String(q.drop(while:{!"abcdefghijklmnopqrstuvwxyz0123456789!@".contains($0) || $0=="q"}))
        let total = boxes.first { abs($0.x-0.5)<0.09 && $0.y<0.19 && $0.text.contains("(") }
        count = Int(total?.text.split(separator:"(").last?.filter(\.isNumber) ?? "") ?? -1
    }
    func write(_ image:CGImage) throws {
        try FileManager.default.createDirectory(at:Self.folder,withIntermediateDirectories:true)
        let url = Self.folder.appendingPathComponent(UUID().uuidString)
        guard let crop = image.cropping(to:CGRect(x:0,y:height/8,width:width,height:height-height/8)),
              let data = NSBitmapImageRep(cgImage:crop).representation(using:.jpeg,properties:[.compressionFactor:0.89]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to:url.appendingPathExtension("jpg"),options:.atomic)
        try JSONEncoder().encode(self).write(to:url.appendingPathExtension("json"),options:.atomic)
    }
}
