import AppKit
import Vision

struct Reading {
    var name = ""
    var cp = ""
    var stats = ["","",""]
    var raw = ""
    var labels = [LabelBox]()
    var key: String { ([name,cp]+stats).joined(separator:"|") }
    var complete: Bool {
        !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        (1...99999).contains(Int(cp) ?? -1) &&
        stats.count == 3 && stats.allSatisfy { (0...15).contains(Int($0) ?? -1) }
    }

    static func read(_ image: CGImage) throws -> Reading {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]
        try VNImageRequestHandler(cgImage:image).perform([request])
        var result = Reading()
        var lines = [String]()
        var candidates = [(String, CGFloat)]()
        for observation in request.results ?? [] {
            guard let text = observation.topCandidates(1).first?.string else { continue }
            lines.append(text)
            let b = observation.boundingBox
            if b.midY < 0.88 { result.labels.append(LabelBox(text:text,x:b.midX,y:1-b.midY,w:b.width,h:b.height)) }
            let compact = text.uppercased().filter { !$0.isWhitespace }
            if b.midY > 0.75, compact.hasPrefix("CP"),
               let number = Int(compact.dropFirst(2)), number > 0 {
                result.cp = String(number)
            }
            if (0.52...0.76).contains(b.midY), abs(b.midX-0.5)<0.16,
               text.contains(where: { $0.isLetter }), !compact.contains("HP/"),
               !compact.hasSuffix("HP"), !compact.hasPrefix("CP"), !text.contains("/") {
                candidates.append((text,b.height))
            }
        }
        result.name = candidates.max(by: { $0.1 < $1.1 })?.0 ?? ""
        result.raw = lines.joined(separator:"\n")
        if let values = bars(image) { result.stats = values.map(String.init) }
        return result
    }

    // Work in a fixed-width, top-down RGB buffer. Require three aligned
    // tracks with matching widths and regular vertical spacing.
    static func bars(_ image: CGImage) -> [Int]? {
        let w = 600, h = image.height*w/image.width
        guard (850...1600).contains(h),
              let ctx = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:4*w,
                 space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue),
              let pixels = ctx.data?.assumingMemoryBound(to:UInt8.self) else { return nil }
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        // 1 = orange, 2 = full pink, 3 = unfilled track
        func kind(_ x:Int,_ y:Int)->Int {
            let i = 4*(y*w+x)
            let r = Int(pixels[i]), g = Int(pixels[i+1]), b = Int(pixels[i+2])
            if r>205 && g>120 && r-g>15 && g-b>45 { return 1 }
            if r>190 && r-g>65 && b>g && b<210 { return 2 }
            if r>170 && r<245 && abs(r-g)<14 && abs(g-b)<14 { return 3 }
            return 0
        }
        struct Track { let x,y,width,value:Int }
        // A zero must have three gray segments separated by two white
        // dividers. Missing pixels or a solid gray background aren't zeros.
        func emptyTrack(_ y:Int) -> Track? {
            var x = 15
            while x < 140 {
                guard kind(x,y) == 3 else { x += 1; continue }
                let start = x
                while x < 415 && kind(x,y) == 3 { x += 1 }
                let segment = x-start
                guard (50...106).contains(segment) else { continue }
                var cursor = x
                var matched = 0
                for _ in 0..<2 {
                    let gap = cursor
                    while cursor < 415 && cursor-gap < 6 {
                        let i = 4*(y*w+cursor)
                        guard pixels[i]>=245 && pixels[i+1]>=245 && pixels[i+2]>=245 else { break }
                        cursor += 1
                    }
                    guard (1...5).contains(cursor-gap) else { break }
                    let next = cursor
                    while cursor < 415 && kind(cursor,y) == 3 { cursor += 1 }
                    guard abs(cursor-next-segment)<=5 else { break }
                    matched += 1
                }
                if matched == 2 && (165...320).contains(cursor-start) {
                    return Track(x:start,y:y,width:cursor-start,value:0)
                }
            }
            return nil
        }
        var rows = [Track]()
        for y in h*46/100..<h*91/100 {
            if let empty = emptyTrack(y) {
                rows.append(empty)
                continue
            }
            var x = 15
            while x < 140 {
                let color = kind(x,y)
                if color != 1 && color != 2 { x += 1; continue }
                let start = x
                var filled = x, end = x
                while x<415 && x-end<=5 {
                    let k = kind(x,y)
                    if k == color { filled = x; end = x }
                    else if k == 3 { end = x }
                    x += 1
                }
                let width = end-start+1
                guard (165...320).contains(width) else { continue }
                let units = 15.0*Double(filled-start+1)/Double(width)
                let value = Int(units.rounded())
                guard abs(units-Double(value))<0.33, value>0, (value==15)==(color==2) else { continue }
                rows.append(Track(x:start,y:y,width:width,value:value))
                break
            }
        }
        var groups = [[Track]]()
        for row in rows {
            if let last = groups.last?.last, row.y-last.y<=2 {
                groups[groups.count-1].append(row)
            } else { groups.append([row]) }
        }
        let tracks = groups.filter { (4...26).contains($0.count) }.map { $0[$0.count/2] }
        guard tracks.count == 3 else { return nil }
        let a = tracks[0], gap = tracks[1].y-a.y
        guard (35...110).contains(gap), abs(tracks[2].y-tracks[1].y-gap)<7,
              tracks.allSatisfy({ abs($0.x-a.x)<6 && abs($0.width-a.width)<8 }) else { return nil }
        return tracks.map(\.value)
    }
}

func csv(_ entries:[Reading]) -> String {
    var result = "Name,CP,Attack,Defense,HP\r\n"
    for row in entries {
        var name = row.name.trimmingCharacters(in:.whitespacesAndNewlines)
        if let first = name.first, "=+-@".contains(first) { name = "'" + name }
        result += "\"" + name.replacingOccurrences(of:"\"",with:"\"\"") + "\","
        result += ([row.cp]+row.stats).joined(separator:",") + "\r\n"
    }
    return result
}
