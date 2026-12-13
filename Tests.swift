import AppKit

@main struct Tests {
    static func fixture(_ stats:[Int], segmented:Bool = true) -> CGImage {
        let ctx = CGContext(data:nil,width:600,height:1200,bitsPerComponent:8,bytesPerRow:2400,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:false)
        ctx.setFillColor(NSColor.white.cgColor)
        ctx.fill(CGRect(x:0,y:0,width:600,height:1200))
        for (label,y) in [("CP 1234",1100),("Sample",745)] {
            let attributes:[NSAttributedString.Key:Any] = [.font:NSFont.boldSystemFont(ofSize:38),.foregroundColor:NSColor.black]
            let width = label.size(withAttributes:attributes).width
            label.draw(at:CGPoint(x:300-width/2,y:CGFloat(y)),withAttributes:attributes)
        }
        for (i,n) in stats.enumerated() {
            let y = 380-65*i
            ctx.setFillColor(CGColor(gray:0.88,alpha:1))
            ctx.fill(CGRect(x:45,y:y,width:240,height:14))
            ctx.setFillColor(n == 15 ? CGColor(red:1,green:0.45,blue:0.6,alpha:1) : CGColor(red:1,green:0.7,blue:0.25,alpha:1))
            ctx.fill(CGRect(x:45,y:y,width:n*16,height:14))
            ctx.setFillColor(NSColor.white.cgColor)
            if segmented {
                for x in [124,204] { ctx.fill(CGRect(x:x,y:y,width:3,height:14)) }
            }
        }
        return ctx.makeImage()!
    }
    static func main() throws {
        for n in 1...15 {
            let stats = [n,15,10]
            precondition(Reading.bars(fixture(stats)) == stats,"failed \(n)")
        }
        for stats in [[0,0,0],[0,5,15],[15,0,1],[10,9,0],[0,0,14],[11,10,12]] {
            precondition(Reading.bars(fixture(stats)) == stats)
        }
        precondition(Reading.bars(fixture([0,0])) == nil)
        precondition(Reading.bars(fixture([0,0,0],segmented:false)) == nil)
        precondition(Reading.bars(fixture([])) == nil)
        precondition(Reading(name:"Zero",cp:"10",stats:["0","0","0"]).complete)
        precondition(!Reading(name:"Test",cp:"123",stats:["16","1","2"]).complete)
        precondition(csv([Reading(name:"=A,\"B",cp:"123",stats:["4","5","6"])]).contains("\"'=A,\"\"B\",123,4,5,6"))
        let entry = ReviewEntry(Reading(name:"Aron</script>",cp:"99",stats:["14","15","15"]), traits:"Favorite, Trade", verified:true)
        let exported = ReviewEntry.csv([entry])
        precondition(exported.contains("\"Favorite, Trade\""))
        let page = try ReviewEntry.page("const initial=[]",entries:[entry])
        precondition(!page.contains("<") && page.contains("Aron"))
        var dex = LuckyDexLog()
        let boxes = [LabelBox(text:"#0025 Pikachu",x:0.5,y:0.5,w:0.2,h:0.1)]
        dex.observe(boxes)
        precondition(dex.matches.isEmpty)
        dex.observe(boxes)
        precondition(dex.matches.contains("Pikachu"))
        let template = try String(contentsOfFile:".build/check.html", encoding:.utf8)
        let dexPage = try ReviewEntry.page(template,entries:[],dex:dex.matches.sorted()+["private label", "#9999"])
        precondition(dexPage.contains("const capturedDex=[25]") && !dexPage.contains("private label"))
        print("Bars, validation, Lucky Dex, review embedding and CSV checks passed")
        let image = fixture([11,15,7])
        try NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/sample.png"))
        let reading = try Reading.read(image)
        print("Vision:",reading.key)
        guard reading.key == "Sample|1234|11|15|7" else { throw CocoaError(.coderInvalidValue) }
    }
}
