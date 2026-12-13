import AppKit

// Only confirmed session rows carry an empty Verification field.
struct ReviewEntry {
    let reading: Reading
    let traits: String
    let moves: String
    let verified: Bool
    let photo: String
    init(_ reading: Reading, traits: String, moves: String = "", verified: Bool = false, photo: String = "") {
        self.reading = reading
        self.traits = traits
        self.moves = moves
        self.verified = verified
        self.photo = photo
    }
    static func csv(_ entries: [ReviewEntry]) -> String {
        func quote(_ value: String) -> String {
            var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if let first = text.first, "=+-@".contains(first) { text = "'" + text }
            return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        var result = "Species,CP,Attack,Defense,HP,Traits,Moves,Verification,Photo\r\n"
        for entry in entries {
            let r = entry.reading
            let check = entry.verified ? "" : "Confirm unique copy, species, tags and IVs."
            let fields = [r.name, r.cp] + r.stats + [entry.traits, entry.moves, check, entry.photo]
            result += fields.map(quote).joined(separator: ",") + "\r\n"
        }
        return result
    }
    static func dexIDs(in html:String, labels:[String]) throws -> [Int] {
        struct Reference: Decodable {
            struct Species: Decodable { let name:String }
            struct Form: Decodable { let name:String; let dex:Int }
            let dex:[String:Species]
            let forms:[String:Form]
        }
        guard let start=html.range(of:"<script>const reference=")?.upperBound,
              let end=html[start...].firstIndex(of:"\n") else { throw CocoaError(.fileReadCorruptFile) }
        let db=try JSONDecoder().decode(Reference.self,from:Data(html[start..<end].utf8))
        func key(_ s:String) -> String {
            s.lowercased().replacingOccurrences(of:"♀",with:"f").replacingOccurrences(of:"♂",with:"m")
                .folding(options:.diacriticInsensitive,locale:nil).filter { $0.isLetter || $0.isNumber }
        }
        var names=[String:Int]()
        for (id,p) in db.dex { names[key(p.name)]=Int(id) }
        for form in db.forms.values { names[key(form.name)]=form.dex }
        var ids=Set<Int>()
        for text in labels {
            let name=key(text)
            if let id=names[name] ?? Int(name), db.dex[String(id)] != nil { ids.insert(id) }
        }
        return ids.sorted()
    }
    static func page(_ html: String, entries: [ReviewEntry], dex: [String] = []) throws -> String {
        let data = try JSONEncoder().encode([csv(entries)])
        let payload = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "<", with: "\\u003c")
        guard let marker = html.range(of: "const initial=[]") else {throw CocoaError(.fileReadCorruptFile)}
        // Only export reference IDs, never arbitrary text read from the mirrored screen.
        let ids = try dex.isEmpty ? [] : dexIDs(in:html, labels:dex)
        let names = String(decoding: try JSONEncoder().encode(ids), as: UTF8.self)
        let template = html.replacingOccurrences(of:"const capturedDex=[]", with:"const capturedDex=" + names)
        return template.replacingCharacters(in: marker, with: "const initial=" + payload)
    }
}

// Text only. A visible Dex number does not prove registration.
struct LuckyDexLog {
    private var previous = Set<String>()
    private(set) var matches = Set<String>()
    mutating func resetFrame() { previous.removeAll() }
    mutating func observe(_ labels: [LabelBox], still: Bool = false) {
        var current = Set<String>()
        for box in labels where box.y > 0.1 && box.y < 0.96 {
            let text = box.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.range(of: #"^#?[0-9]{3,4}$"#,options:.regularExpression) != nil ||
                text.contains(where: { $0.isLetter }) {
                current.insert(text)
                let name = text.replacingOccurrences(of: #"^(?:No[.]?\s*)?#?[0-9]{1,4}\s+"#,with:"",options:[.regularExpression,.caseInsensitive])
                if name != text { current.insert(name) }
            }
        }
        matches.formUnion(still ? current : previous.intersection(current))
        previous = current
    }
}
