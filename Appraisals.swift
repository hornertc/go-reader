import AppKit

struct Appraisal: Codable {
    let name,cp:String
    let stats:[String]
    var traits:String?
    let favorite:Bool
    let next:Int
    let number:Int
    let session:String
    let hp:String
    let signature:String
    let time:Double
    var key:String { [name,cp,hp,signature,stats.joined(separator:"/")].joined(separator:"|") }

    init?(_ image:CGImage, reading:Reading, number:Int, session:String) {
        let w=image.width, h=image.height
        guard w>300,h>w*18/10,h<w*25/10,
              let context=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue),
              let bytes=context.data?.assumingMemoryBound(to:UInt8.self) else { return nil }
        context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        func rgb(_ x:Int,_ y:Int)->(Int,Int,Int) {
            let p=4*(y*w+x)
            return (Int(bytes[p]),Int(bytes[p+1]),Int(bytes[p+2]))
        }
        func white(_ x:Int,_ y:Int)->Bool {
            let (r,g,b)=rgb(x,y)
            return min(r,g,b)>228
        }
        let text=reading.raw.lowercased()
        let labels=["attack","defense","hp"].filter{ text.contains($0) }.count
        guard labels>=2 || (reading.stats.first != "" && text.contains("caught")) else {return nil}
        // Verify a white right-facing arrow on a dark field, aligned to the
        // appraisal panel. Never infer navigation from a text label alone.
        var arrow=0
        for y in h*66/100 ..< h*86/100 {
            let x=w*94/100
            if white(x,y) && white(x-6,y) && white(x-6,y-8) && white(x-6,y+8)
                && !white(x+6,y-10) && !white(x+6,y+10)
                && !white(x-15,y) && !white(x+16,y) && !white(x,y-20) && !white(x,y+20) {
                arrow=y
                break
            }
        }
        var gold=0
        for y in h*10/100 ..< h*15/100 {
            for x in w*84/100 ..< w*93/100 {
                let (r,g,b)=rgb(x,y)
                if r>222 && g>150 && g<232 && b<85 {gold+=1}
            }
        }
        favorite=gold>w/3
        next=arrow
        name=reading.name
        cp=reading.cp
        stats=reading.stats
        self.number=number
        self.session=session
        time=Date().timeIntervalSince1970
        hp=reading.labels.first{ $0.text.contains("/") && $0.y>0.43 && $0.y<0.55 }?.text ?? ""
        signature=reading.labels.filter{ $0.y>0.50 && $0.y<0.63 && ($0.text.lowercased().contains("kg") || $0.text.lowercased().hasSuffix("m")) }.map(\.text).joined(separator:" ")
    }
    func store(_ image:CGImage) throws {
        let folder=Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Inventory/Appraisals/"+session)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let url=folder.appendingPathComponent(String(format:"%05d",number))
        let top=image.height*106/1000
        let bottom=next>0 ? min(image.height*90/100,next+100) : image.height*90/100
        guard let card=image.cropping(to:CGRect(x:0,y:top,width:image.width,height:bottom-top)),
              let data=NSBitmapImageRep(cgImage:card).representation(using:.jpeg,properties:[.compressionFactor:0.86]) else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to:url.appendingPathExtension("jpg"),options:.atomic)
        try JSONEncoder().encode(self).write(to:url.appendingPathExtension("json"),options:.atomic)
    }
}

struct AppraisalLog {
    let session=UUID().uuidString
    var entries = [ReviewEntry]()
    var favorite = false
    var count=0
    var last="", pending=""
    var frames=0
    mutating func observe(_ image:CGImage, _ reading:Reading, traits:String = "") throws -> String {
        guard var card=Appraisal(image,reading:reading,number:count+1,session:session) else {
            favorite=false
            pending="";frames=0
            return "Waiting for an appraisal…"
        }
        favorite=card.favorite
        if card.key != pending { pending=card.key; frames=0 }
        frames+=1
        guard frames>=2 else { return "Checking appraisal…" }
        if card.key != last {
            card.traits = traits
            try card.store(image)
            let flags = [traits, card.favorite ? "Favorite" : ""].filter { !$0.isEmpty }
            let photo = "Appraisals/" + session + "/" + String(format:"%05d.jpg",card.number)
            let copy = Reading(name:card.name, cp:card.cp, stats:card.stats)
            entries.append(ReviewEntry(copy, traits:flags.joined(separator:", "), photo:photo))
            count+=1
            last=card.key
        }
        return "IV record \(count) · next \(card.next) · \(card.stats.joined(separator:"/"))"
    }
}
