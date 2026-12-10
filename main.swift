// CC Guard：白名单、地区、设置、关于在同一个窗口里切换。
// 当前地址不在白名单，或开启的时区/语言检查对不上地区名单时，关掉 Claude 桌面版和 Claude Code 命令行。
import Cocoa
import Darwin
import Foundation
import Network

let allowedPath = NSString(string: "~/.config/claude-ip-allow/allowed-ips").expandingTildeInPath
let regionsPath = NSString(string: "~/.config/claude-ip-allow/allowed-regions").expandingTildeInPath
let logPath = NSString(string: "~/Library/Logs/CompanyIpGuard.log").expandingTildeInPath
let lockPath = NSString(string: "~/Library/Application Support/CompanyIpGuard/guard.lock").expandingTildeInPath
let seenPath = NSString(string: "~/Library/Application Support/CompanyIpGuard/seen").expandingTildeInPath

/// Anthropic 2026-11-12 公布的支持地区。那个仓库没有 IP 清单，只有一份更早的国家黑名单，和这份官方名单不完全一致。
/// claude-ip-guard 的禁止地区。只展示，不能在界面里改。
let blockedRegions = ["CN", "RU", "KP", "IR", "SY", "CU", "BY", "VE", "MM", "LY", "SO", "YE", "ML", "CF", "SS", "CD", "ER", "AF", "UA"]

/// 黑名单原因，顺序和文案来自 claude-ip-guard 的禁止国家列表。
let blockReasons = [
    "CN": "监管/地缘政治",
    "RU": "美国制裁",
    "KP": "OFAC 制裁",
    "IR": "OFAC 制裁",
    "SY": "OFAC 制裁",
    "CU": "OFAC 制裁",
    "BY": "制裁相关",
    "VE": "未列入支持名单",
    "MM": "未列入支持名单",
    "LY": "未列入支持名单",
    "SO": "未列入支持名单",
    "YE": "未列入支持名单",
    "ML": "未列入支持名单",
    "CF": "未列入支持名单",
    "SS": "未列入支持名单",
    "CD": "未列入支持名单",
    "ER": "未列入支持名单",
    "AF": "未列入支持名单",
    "UA": "俄占区受限，因无法识别具体省份，按整国处理"
]

let defaultRegions = [
    "AD", "AE", "AG", "AL", "AM", "AO", "AR", "AT", "AU", "AZ",
    "BA", "BB", "BD", "BE", "BF", "BG", "BH", "BI", "BJ", "BN", "BO", "BR", "BS", "BT", "BW",
    "CA", "CD", "CF", "CG", "CH", "CI", "CL", "CM", "CO", "CR", "CV", "CY", "CZ",
    "DE", "DJ", "DK", "DM", "DO", "DZ",
    "EC", "EE", "EG", "ER", "ES", "ET",
    "FI", "FJ", "FM", "FR",
    "GA", "GB", "GD", "GE", "GH", "GM", "GN", "GQ", "GR", "GT", "GW", "GY",
    "HN", "HR", "HT", "HU",
    "ID", "IE", "IL", "IN", "IS", "IT",
    "JM", "JO", "JP",
    "KE", "KG", "KH", "KI", "KN", "KR", "KW", "KZ",
    "LA", "LB", "LC", "LI", "LK", "LR", "LS", "LT", "LU", "LV", "LY",
    "MA", "MC", "MD", "ME", "MG", "MH", "MK", "ML", "MR", "MT", "MU", "MV", "MW", "MX", "MY", "MZ",
    "NA", "NE", "NG", "NI", "NL", "NO", "NP", "NR", "NZ",
    "OM",
    "PA", "PE", "PG", "PH", "PK", "PL", "PS", "PT", "PW", "PY",
    "QA",
    "RO", "RS", "RW",
    "SA", "SB", "SC", "SD", "SE", "SG", "SI", "SK", "SL", "SM", "SN", "SO", "SR", "SS", "ST", "SV", "SZ",
    "TD", "TG", "TH", "TJ", "TL", "TM", "TN", "TO", "TR", "TT", "TV", "TW", "TZ",
    "UA", "UG", "US", "UY", "UZ",
    "VA", "VC", "VN", "VU",
    "WS",
    "ZA", "ZM", "ZW"
]

let countryNames: [String: String] = [
    "AD": "安道尔", "AE": "阿联酋", "AF": "阿富汗", "AG": "安提瓜和巴布达", "AL": "阿尔巴尼亚",
    "AM": "亚美尼亚", "AO": "安哥拉", "AR": "阿根廷", "AT": "奥地利", "AU": "澳大利亚", "AZ": "阿塞拜疆",
    "BA": "波黑", "BB": "巴巴多斯", "BD": "孟加拉国", "BE": "比利时", "BF": "布基纳法索", "BG": "保加利亚",
    "BH": "巴林", "BI": "布隆迪", "BJ": "贝宁", "BN": "文莱", "BO": "玻利维亚", "BR": "巴西", "BS": "巴哈马",
    "BT": "不丹", "BW": "博茨瓦纳", "BY": "白俄罗斯",
    "CA": "加拿大", "CD": "刚果（金）", "CF": "中非", "CG": "刚果（布）", "CH": "瑞士", "CI": "科特迪瓦",
    "CL": "智利", "CM": "喀麦隆", "CN": "中国大陆", "CO": "哥伦比亚", "CR": "哥斯达黎加", "CU": "古巴",
    "CV": "佛得角", "CY": "塞浦路斯", "CZ": "捷克",
    "DE": "德国", "DJ": "吉布提", "DK": "丹麦", "DM": "多米尼克", "DO": "多米尼加", "DZ": "阿尔及利亚",
    "EC": "厄瓜多尔", "EE": "爱沙尼亚", "EG": "埃及", "ER": "厄立特里亚", "ES": "西班牙", "ET": "埃塞俄比亚",
    "FI": "芬兰", "FJ": "斐济", "FM": "密克罗尼西亚", "FR": "法国",
    "GA": "加蓬", "GB": "英国", "GD": "格林纳达", "GE": "格鲁吉亚", "GH": "加纳", "GM": "冈比亚",
    "GN": "几内亚", "GQ": "赤道几内亚", "GR": "希腊", "GT": "危地马拉", "GW": "几内亚比绍", "GY": "圭亚那",
    "HK": "中国香港", "HN": "洪都拉斯", "HR": "克罗地亚", "HT": "海地", "HU": "匈牙利",
    "ID": "印度尼西亚", "IE": "爱尔兰", "IL": "以色列", "IN": "印度", "IR": "伊朗", "IS": "冰岛", "IT": "意大利",
    "JM": "牙买加", "JO": "约旦", "JP": "日本",
    "KE": "肯尼亚", "KG": "吉尔吉斯斯坦", "KH": "柬埔寨", "KI": "基里巴斯", "KM": "科摩罗", "KN": "圣基茨和尼维斯",
    "KP": "朝鲜", "KR": "韩国", "KW": "科威特", "KZ": "哈萨克斯坦",
    "LA": "老挝", "LB": "黎巴嫩", "LC": "圣卢西亚", "LI": "列支敦士登", "LK": "斯里兰卡", "LR": "利比里亚",
    "LS": "莱索托", "LT": "立陶宛", "LU": "卢森堡", "LV": "拉脱维亚", "LY": "利比亚",
    "MA": "摩洛哥", "MC": "摩纳哥", "MD": "摩尔多瓦", "ME": "黑山", "MG": "马达加斯加", "MH": "马绍尔群岛",
    "MK": "北马其顿", "ML": "马里", "MM": "缅甸", "MO": "中国澳门", "MR": "毛里塔尼亚", "MT": "马耳他",
    "MU": "毛里求斯", "MV": "马尔代夫", "MW": "马拉维", "MX": "墨西哥", "MY": "马来西亚", "MZ": "莫桑比克",
    "NA": "纳米比亚", "NE": "尼日尔", "NG": "尼日利亚", "NI": "尼加拉瓜", "NL": "荷兰", "NO": "挪威",
    "NP": "尼泊尔", "NR": "瑙鲁", "NZ": "新西兰",
    "OM": "阿曼",
    "PA": "巴拿马", "PE": "秘鲁", "PG": "巴布亚新几内亚", "PH": "菲律宾", "PK": "巴基斯坦", "PL": "波兰",
    "PS": "巴勒斯坦", "PT": "葡萄牙", "PW": "帕劳", "PY": "巴拉圭",
    "QA": "卡塔尔",
    "RO": "罗马尼亚", "RS": "塞尔维亚", "RU": "俄罗斯", "RW": "卢旺达",
    "SA": "沙特阿拉伯", "SB": "所罗门群岛", "SC": "塞舌尔", "SD": "苏丹", "SE": "瑞典", "SG": "新加坡",
    "SI": "斯洛文尼亚", "SK": "斯洛伐克", "SL": "塞拉利昂", "SM": "圣马力诺", "SN": "塞内加尔", "SO": "索马里",
    "SR": "苏里南", "SS": "南苏丹", "ST": "圣多美和普林西比", "SV": "萨尔瓦多", "SY": "叙利亚", "SZ": "斯威士兰",
    "TD": "乍得", "TG": "多哥", "TH": "泰国", "TJ": "塔吉克斯坦", "TL": "东帝汶", "TM": "土库曼斯坦",
    "TN": "突尼斯", "TO": "汤加", "TR": "土耳其", "TT": "特立尼达和多巴哥", "TV": "图瓦卢", "TW": "台湾",
    "TZ": "坦桑尼亚",
    "UA": "乌克兰", "UG": "乌干达", "US": "美国", "UY": "乌拉圭", "UZ": "乌兹别克斯坦",
    "VA": "梵蒂冈", "VC": "圣文森特和格林纳丁斯", "VE": "委内瑞拉", "VN": "越南", "VU": "瓦努阿图",
    "WS": "萨摩亚",
    "YE": "也门",
    "ZA": "南非", "ZM": "赞比亚", "ZW": "津巴布韦"
]

let pageTitles = ["状态", "IP白名单", "地区白名单", "设置", "关于"]

/// 输入框里的字和占位符垂直居中。
final class CenteredFieldCell: NSTextFieldCell {
    func centered(_ rect: NSRect) -> NSRect {
        let font = self.font ?? .systemFont(ofSize: 13)
        let height = ceil(font.boundingRectForFont.height)
        guard rect.height > height else { return rect }
        var result = rect
        result.origin.y += floor((rect.height - height) / 2)
        result.size.height = height
        return result
    }

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        centered(super.drawingRect(forBounds: rect))
    }

    override func titleRect(forBounds rect: NSRect) -> NSRect {
        centered(super.titleRect(forBounds: rect))
    }

    override func edit(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, event: NSEvent?) {
        super.edit(withFrame: centered(rect), in: controlView, editor: textObj, delegate: delegate, event: event)
    }

    override func select(withFrame rect: NSRect, in controlView: NSView, editor textObj: NSText, delegate: Any?, start selStart: Int, length selLength: Int) {
        super.select(withFrame: centered(rect), in: controlView, editor: textObj, delegate: delegate, start: selStart, length: selLength)
    }
}

/// 保证同时只有一个进程。重复启动时正常退出，避免登录项反复拉起。
func acquireSingleInstanceLock() {
    let directory = (lockPath as NSString).deletingLastPathComponent
    try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
    let fd = open(lockPath, O_CREAT | O_RDWR, 0o644)
    if fd < 0 || flock(fd, LOCK_EX | LOCK_NB) != 0 {
        exit(0)
    }
}

func appendLog(_ message: String) {
    let line = ISO8601DateFormatter().string(from: Date()) + " " + message + "\n"
    let data = line.data(using: .utf8) ?? Data()
    if let handle = FileHandle(forWritingAtPath: logPath) {
        handle.seekToEndOfFile()
        handle.write(data)
        try? handle.close()
    } else {
        FileManager.default.createFile(atPath: logPath, contents: data)
    }
}

func isIPv4(_ text: String) -> Bool {
    let parts = text.split(separator: ".")
    guard parts.count == 4 else { return false }
    return parts.allSatisfy { part in
        guard let value = Int(part), (0...255).contains(value), String(value) == part else { return false }
        return true
    }
}

func isCountryCode(_ text: String) -> Bool {
    text.count == 2 && text.allSatisfy { $0.isLetter }
}

func regionLabel(_ code: String) -> String {
    if let name = countryNames[code] {
        return "\(name)（\(code)）"
    }
    return code
}

func loadLines(_ path: String, keep: (String) -> Bool) -> [String] {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return [] }
    var found: [String] = []
    for raw in text.split(whereSeparator: \.isNewline) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.isEmpty || line.hasPrefix("#") || !keep(line) || found.contains(line) { continue }
        found.append(line)
    }
    return found
}

func saveLines(_ lines: [String], to path: String) {
    let directory = (path as NSString).deletingLastPathComponent
    try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
    let body = lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n")
    try? body.write(toFile: path, atomically: true, encoding: .utf8)
}

func loadAllowedIPs() -> [String] {
    loadLines(allowedPath) { isIPv4($0) }
}

func saveAllowedIPs(_ ips: [String]) {
    saveLines(ips, to: allowedPath)
}

func loadAllowedRegions() -> [String] {
    if !FileManager.default.fileExists(atPath: regionsPath) {
        let seeded = defaultRegions.filter { !blockedRegions.contains($0) }.sorted()
        saveLines(seeded, to: regionsPath)
        return seeded
    }
    return loadLines(regionsPath) { isCountryCode($0.uppercased()) }.map { $0.uppercased() }.sorted()
}

func saveAllowedRegions(_ codes: [String]) {
    saveLines(codes, to: regionsPath)
}

/// 读完输出再等待退出。先等进程结束再读管道时，输出一大就会把进程卡死。
func runCapturing(_ executable: String, _ arguments: [String], timeout: TimeInterval) -> (status: Int32, output: String)? {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let output = Pipe()
    let errorPipe = Pipe()
    process.standardOutput = output
    process.standardError = errorPipe
    var outData = Data()
    let group = DispatchGroup()
    group.enter()
    DispatchQueue.global(qos: .utility).async {
        outData = output.fileHandleForReading.readDataToEndOfFile()
        _ = errorPipe.fileHandleForReading.readDataToEndOfFile()
        group.leave()
    }
    do {
        try process.run()
    } catch {
        group.wait()
        return nil
    }
    let deadline = Date().addingTimeInterval(timeout)
    while process.isRunning && Date() < deadline {
        Thread.sleep(forTimeInterval: 0.05)
    }
    if process.isRunning {
        process.terminate()
        Thread.sleep(forTimeInterval: 0.2)
        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
    }
    process.waitUntilExit()
    group.wait()
    let text = String(data: outData, encoding: .utf8) ?? ""
    return (process.terminationStatus, text)
}

/// 只用 ifconfig.me。别的查询网站走的线路不同，会得到另一个地址，造成误拦。
func fetchPublicIPv4() -> String? {
    guard let result = runCapturing("/usr/bin/curl", ["-4", "-fsS", "--max-time", "4", "https://ifconfig.me"], timeout: 6),
          result.status == 0 else { return nil }
    let text = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    return isIPv4(text) ? text : nil
}

/// 查询某个地址属于哪个国家或地区。这是在问这个 IP 的归属，不是在问本机出口。
func lookupCountry(_ ip: String) -> String? {
    if let result = runCapturing("/usr/bin/curl", ["-4", "-fsS", "--max-time", "5", "https://ipinfo.io/\(ip)/country"], timeout: 7),
       result.status == 0 {
        let text = result.output.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if isCountryCode(text) { return text }
    }
    if let result = runCapturing("/usr/bin/curl", ["-4", "-fsS", "--max-time", "5", "http://ip-api.com/json/\(ip)?fields=countryCode"], timeout: 7),
       result.status == 0 {
        return countryCode(in: result.output)
    }
    return nil
}

func countryCode(in json: String) -> String? {
    guard let range = json.range(of: "\"countryCode\"") else { return nil }
    let tail = json[range.upperBound...]
    guard let colon = tail.firstIndex(of: ":") else { return nil }
    let after = tail[tail.index(after: colon)...]
    guard let open = after.firstIndex(of: "\""), let close = after[after.index(after: open)...].firstIndex(of: "\"") else { return nil }
    let code = after[after.index(after: open)..<close].uppercased()
    return isCountryCode(code) ? code : nil
}

func loadZoneCountries() -> [String: String] {
    guard let text = try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8) else { return [:] }
    var map: [String: String] = [:]
    for raw in text.split(whereSeparator: \.isNewline) {
        let line = String(raw)
        if line.isEmpty || line.hasPrefix("#") { continue }
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
        if fields.count >= 3 {
            map[String(fields[2])] = String(fields[0])
        }
    }
    return map
}

let zoneCountries = loadZoneCountries()

func countryForTimezone(_ identifier: String) -> String? {
    zoneCountries[identifier]
}

/// 第一种系统语言里的地区。en-ID 得到 ID。语言本身不带地区时返回空。
func languageRegion() -> (tag: String, code: String?) {
    let tag = Locale.preferredLanguages.first ?? ""
    let code = Locale(identifier: tag).region?.identifier ?? ""
    let upper = code.uppercased()
    return (tag, isCountryCode(upper) ? upper : nil)
}

func parsePids(_ output: String) -> [Int32] {
    output.split(whereSeparator: \.isNewline).compactMap { Int32($0.trimmingCharacters(in: .whitespaces)) }
}

func isClaudeCodeCommand(_ command: String) -> Bool {
    if command.contains("Cursor.app") { return false }
    if command.contains("CC Guard") { return false }
    if command.contains("Claude.app") { return false }
    if command.contains("claude-code/cli.js") { return true }
    if command.contains("@anthropic-ai/claude-code") { return true }
    if command.contains("/bin/claude") { return true }
    let executable = (command.split(separator: " ").first.map(String.init) ?? command) as NSString
    return executable.lastPathComponent == "claude"
}

func claudeCodePids() -> [Int32] {
    guard let result = runCapturing("/bin/ps", ["-ax", "-o", "pid=,command="], timeout: 3) else { return [] }
    var found: [Int32] = []
    for line in result.output.split(whereSeparator: \.isNewline) {
        let raw = line.trimmingCharacters(in: .whitespaces)
        guard let space = raw.firstIndex(where: { $0.isWhitespace }) else { continue }
        guard let pid = Int32(String(raw[..<space])) else { continue }
        let command = String(raw[space...]).trimmingCharacters(in: .whitespaces)
        if isClaudeCodeCommand(command), !found.contains(pid) {
            found.append(pid)
        }
    }
    return found
}

func claudeDesktopPids() -> [Int32] {
    guard let result = runCapturing("/usr/bin/pgrep", ["-x", "Claude"], timeout: 3) else { return [] }
    return parsePids(result.output)
}

func claudeIsRunning() -> Bool {
    !claudeCodePids().isEmpty || !claudeDesktopPids().isEmpty
}

func killClaudeTree() {
    var notes: [String] = []
    for pid in claudeCodePids() {
        // 负号发给这一组进程，避免只杀掉外壳、底下的 node 还在。
        _ = kill(-pid, SIGKILL)
        _ = kill(pid, SIGKILL)
        notes.append("命令行 \(pid)")
    }
    let desktop = claudeDesktopPids()
    for pid in desktop {
        _ = kill(-pid, SIGKILL)
        _ = kill(pid, SIGKILL)
        notes.append("桌面版 \(pid)")
    }
    if !desktop.isEmpty {
        _ = runCapturing("/usr/bin/pkill", ["-9", "-f", "Claude.app/Contents/Frameworks/"], timeout: 3)
    }
    _ = runCapturing("/usr/bin/pkill", ["-9", "-f", "claude-code/cli.js"], timeout: 3)
    _ = runCapturing("/usr/bin/pkill", ["-9", "-f", "/bin/claude"], timeout: 3)
    if !notes.isEmpty {
        appendLog("已结束 Claude：\(notes.joined(separator: "，"))")
    } else {
        appendLog("没有找到正在运行的 Claude 进程")
    }
}

func makeField(_ placeholder: String) -> NSTextField {
    let field = NSTextField()
    let cell = CenteredFieldCell()
    cell.placeholderString = placeholder
    cell.stringValue = ""
    cell.isEditable = true
    cell.isSelectable = true
    cell.isBezeled = true
    cell.bezelStyle = .roundedBezel
    cell.drawsBackground = true
    cell.backgroundColor = .textBackgroundColor
    cell.font = .systemFont(ofSize: 13)
    field.cell = cell
    field.stringValue = ""
    field.placeholderString = placeholder
    field.font = .systemFont(ofSize: 13)
    field.isEditable = true
    field.isSelectable = true
    field.isBezeled = true
    field.bezelStyle = .roundedBezel
    field.drawsBackground = true
    field.backgroundColor = .textBackgroundColor
    field.focusRingType = .exterior
    return field
}

/// 关于页的一条说明：前面一个圆点，正文按实际宽度折行，行高跟文字一致。
final class BulletRow: NSView {
    let body: NSTextField

    init(text: String) {
        let dot = makeLabel("•")
        let body = makeLabel(text)
        self.body = body
        super.init(frame: .zero)
        for label in [dot, body] {
            label.translatesAutoresizingMaskIntoConstraints = false
            addSubview(label)
        }
        NSLayoutConstraint.activate([
            dot.leadingAnchor.constraint(equalTo: leadingAnchor),
            dot.topAnchor.constraint(equalTo: topAnchor),
            dot.widthAnchor.constraint(equalToConstant: 14),
            body.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 4),
            body.trailingAnchor.constraint(equalTo: trailingAnchor),
            body.topAnchor.constraint(equalTo: topAnchor),
            body.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    /// 折行高度按正文真实宽度算。宽度写死时，短句会多出一行空白，条目间距就忽大忽小。
    override func layout() {
        super.layout()
        let width = floor(body.bounds.width)
        guard width > 1, abs(body.preferredMaxLayoutWidth - width) > 1 else { return }
        body.preferredMaxLayoutWidth = width
        body.invalidateIntrinsicContentSize()
        DispatchQueue.main.async { [weak self] in
            self?.superview?.needsLayout = true
        }
    }
}

func makeLabel(_ text: String, bold: Bool = false, secondary: Bool = false) -> NSTextField {
    let label = NSTextField(wrappingLabelWithString: text)
    label.font = bold ? .boldSystemFont(ofSize: 13) : .systemFont(ofSize: 13)
    if secondary { label.textColor = .secondaryLabelColor }
    label.preferredMaxLayoutWidth = 560
    return label
}

/// 和设置页里时区、语言那行同一套颜色：可用绿，不可用红，检查中橙。
func statusTint(_ title: String) -> NSColor {
    switch title {
    case "可用": return .systemGreen
    case "不可用": return .systemRed
    default: return .systemOrange
    }
}

func pin(_ view: NSView, to parent: NSView) {
    view.translatesAutoresizingMaskIntoConstraints = false
    parent.addSubview(view)
    NSLayoutConstraint.activate([
        view.topAnchor.constraint(equalTo: parent.topAnchor),
        view.leadingAnchor.constraint(equalTo: parent.leadingAnchor),
        view.trailingAnchor.constraint(equalTo: parent.trailingAnchor),
        view.bottomAnchor.constraint(equalTo: parent.bottomAnchor)
    ])
}

final class GuardApp: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let workQueue = DispatchQueue(label: "company-ip-guard")
    private let lookupQueue = DispatchQueue(label: "company-ip-guard.lookup")
    private var checking = false
    private var pending = false
    private var pendingForce = false
    private var addingIP = false
    private var lastFetch = Date.distantPast
    private var ips: [String] = []
    private var regions: [String] = []
    private var currentIP = ""
    private var stateText = "正在查询当前网络IP"
    private var menuTitle = "检查中"
    private var window: NSWindow?
    private var sidebarButtons: [NSButton] = []
    private var currentPage = 0
    private var ipTable: NSTableView?
    private var regionTable: NSTableView?
    private var regionCountLabel: NSTextField?
    private var regionHintLabel: NSTextField?
    private var blockNote: NSTextView?
    private var regionEditors: [NSView] = []
    private var showingBlocklist = false
    private var tableAboveEditors: NSLayoutConstraint?
    private var tableToPageBottom: NSLayoutConstraint?
    private var pages: [NSView] = []
    private var currentLabel: NSTextField?
    private var stateLabel: NSTextField?
    private var statusZoneLabel: NSTextField?
    private var statusRegionLabel: NSTextField?
    private var statusLanguageLabel: NSTextField?
    private var reasonLabel: NSTextField?
    private var reasonList: NSView?
    private var reasonListBottom: NSLayoutConstraint?
    private var statusColor: NSColor = statusTint("检查中")
    private var menuOpen = false
    /// 菜单弹开后底部空白只收一次，避免重复把窗口裁矮。
    private var menuTightened = false
    /// 状态栏宽度只记一次，避免每 2 秒刷日志。
    private var loggedStatusWidth = false
    private var statusIcons: [String: NSImage] = [:]
    private var inputField: NSTextField?
    private var regionField: NSTextField?
    private var addCurrentButton: NSButton?
    private var launchCheckbox: NSButton?
    private var timezoneCheckbox: NSButton?
    private var languageCheckbox: NSButton?
    private var timezoneLabel: NSTextField?
    private var languageLabel: NSTextField?
    private let pathMonitor = NWPathMonitor()
    private let launchAtLoginKey = "launchAtLogin"
    private let checkTimezoneKey = "checkTimezone"
    private let checkLanguageKey = "checkLanguage"

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 没有窗口时不占 Dock。打开窗口才切成普通应用。
        NSApp.setActivationPolicy(.accessory)
        ips = loadAllowedIPs()
        regions = loadAllowedRegions()
        if UserDefaults.standard.object(forKey: launchAtLoginKey) == nil {
            UserDefaults.standard.set(true, forKey: launchAtLoginKey)
        }
        if UserDefaults.standard.object(forKey: checkTimezoneKey) == nil {
            UserDefaults.standard.set(true, forKey: checkTimezoneKey)
        }
        if UserDefaults.standard.object(forKey: checkLanguageKey) == nil {
            UserDefaults.standard.set(true, forKey: checkLanguageKey)
        }
        buildWindow()
        buildStatusItem()
        removeClaudeHook()
        if UserDefaults.standard.bool(forKey: launchAtLoginKey) {
            registerLoginItem()
        }
        let language = languageRegion()
        let zone = TimeZone.current.identifier
        appendLog("CC Guard 已启动，白名单 \(ips.joined(separator: ","))，地区 \(regions.count) 项，时区 \(zone) \(countryForTimezone(zone) ?? "未知")，语言 \(language.tag) \(language.code ?? "无地区")")
        pathMonitor.pathUpdateHandler = { [weak self] _ in
            self?.scheduleCheck(force: true)
        }
        pathMonitor.start(queue: DispatchQueue(label: "company-ip-guard.net"))
        scheduleCheck(force: true)
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.scheduleCheck(force: false)
        }
        let seen = FileManager.default.fileExists(atPath: seenPath)
        if !seen {
            FileManager.default.createFile(atPath: seenPath, contents: Data())
            showWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
        return false
    }

    func buildWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 520),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "CC Guard"
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 600, height: 440)
        window.center()

        let content = NSView()
        let sidebar = makeSidebar()
        let separator = NSBox()
        separator.boxType = .separator
        let host = NSView()
        for view in [sidebar, separator, host] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            sidebar.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            sidebar.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            sidebar.widthAnchor.constraint(equalToConstant: 128),
            separator.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            separator.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
            separator.leadingAnchor.constraint(equalTo: sidebar.trailingAnchor, constant: 8),
            host.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            host.leadingAnchor.constraint(equalTo: separator.trailingAnchor, constant: 16),
            host.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            host.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20)
        ])

        let status = makeStatusPage()
        let whitelist = makeWhitelistPage()
        let regionPage = makeRegionPage()
        let settings = makeSettingsPage()
        let about = makeAboutPage()
        pages = [status, whitelist, regionPage, settings, about]
        for page in pages { pin(page, to: host) }

        window.contentView = content
        self.window = window
        showPage(0)
    }

    /// 左侧菜单。选中项用浅灰底、深色字，避免亮蓝底配白字看不清。
    func makeSidebar() -> NSView {
        let bar = NSView()
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: bar.topAnchor),
            stack.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bar.bottomAnchor)
        ])
        for (index, title) in pageTitles.enumerated() {
            let button = NSButton(title: title, target: self, action: #selector(sidebarClicked(_:)))
            button.tag = index
            button.isBordered = false
            button.wantsLayer = true
            button.layer?.cornerRadius = 8
            button.font = .systemFont(ofSize: 13)
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 116).isActive = true
            button.heightAnchor.constraint(equalToConstant: 32).isActive = true
            stack.addArrangedSubview(button)
            sidebarButtons.append(button)
        }
        return bar
    }

    func updateSidebar() {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        for (index, button) in sidebarButtons.enumerated() {
            let selected = index == currentPage
            button.layer?.backgroundColor = (selected ? NSColor.unemphasizedSelectedContentBackgroundColor : NSColor.clear).cgColor
            button.attributedTitle = NSAttributedString(
                string: pageTitles[index],
                attributes: [
                    .font: NSFont.systemFont(ofSize: 13, weight: selected ? .semibold : .regular),
                    .foregroundColor: NSColor.labelColor,
                    .paragraphStyle: paragraph
                ]
            )
        }
    }

    func makeStatusPage() -> NSView {
        let page = NSView()
        let state = makeLabel("当前状态：检查中", bold: true)
        let current = makeLabel("当前网络IP：正在查询")
        let zone = makeLabel("当前系统时区：")
        let region = makeLabel("当前系统地区：")
        let language = makeLabel("当前系统语言：")
        let reason = makeLabel("原因：")
        let list = NSView()
        let stack = NSStackView(views: [state, current, zone, region, language, reason, list])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        // 藏起来的原因行不占高度。
        stack.detachesHiddenViews = true
        stack.setCustomSpacing(8, after: zone)
        stack.setCustomSpacing(8, after: region)
        stack.setCustomSpacing(6, after: reason)
        place(page, views: [stack])
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: page.topAnchor),
            stack.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            state.widthAnchor.constraint(equalTo: stack.widthAnchor),
            current.widthAnchor.constraint(equalTo: stack.widthAnchor),
            zone.widthAnchor.constraint(equalTo: stack.widthAnchor),
            region.widthAnchor.constraint(equalTo: stack.widthAnchor),
            language.widthAnchor.constraint(equalTo: stack.widthAnchor),
            reason.widthAnchor.constraint(equalTo: stack.widthAnchor),
            list.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        stateLabel = state
        currentLabel = current
        statusZoneLabel = zone
        statusRegionLabel = region
        statusLanguageLabel = language
        reasonLabel = reason
        reasonList = list
        return page
    }

    /// 关于页顶部的仓库地址，点开后用浏览器打开。
    func makeGitHubLine() -> NSTextView {
        let text = NSTextView()
        text.isEditable = false
        text.isSelectable = true
        text.drawsBackground = false
        text.textContainerInset = NSSize(width: 0, height: 0)
        text.textContainer?.lineFragmentPadding = 0
        text.textContainer?.widthTracksTextView = true
        let url = "https://github.com/zhangxiongwen/CC-Guard"
        let content = NSMutableAttributedString(
            string: "GitHub：\(url)",
            attributes: [
                .font: NSFont.systemFont(ofSize: 13),
                .foregroundColor: NSColor.labelColor
            ]
        )
        let link = (content.string as NSString).range(of: url)
        content.addAttributes([
            .link: URL(string: url)!,
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ], range: link)
        text.textStorage?.setAttributedString(content)
        text.linkTextAttributes = [
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        return text
    }

    func makeWhitelistPage() -> NSView {
        let page = NSView()
        let hint = makeLabel("地址要在下面的列表里。新地址会先核对所属地区，不在「地区白名单」里就加不进去。", secondary: true)
        let scroll = makeTable(columns: [("ip", "IP 地址", 300)]) { self.ipTable = $0 }
        let input = makeField("输入 IPv4 地址")
        let addButton = NSButton(title: "添加", target: self, action: #selector(addTypedIP))
        let currentButton = NSButton(title: "把当前网络IP加入白名单", target: self, action: #selector(addCurrentIP))
        let removeButton = NSButton(title: "删除选中", target: self, action: #selector(removeSelectedIP))
        place(page, views: [hint, scroll, input, addButton, currentButton, removeButton])
        NSLayoutConstraint.activate([
            hint.topAnchor.constraint(equalTo: page.topAnchor),
            hint.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            hint.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: hint.trailingAnchor),
            input.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 12),
            input.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            input.heightAnchor.constraint(equalToConstant: 28),
            addButton.centerYAnchor.constraint(equalTo: input.centerYAnchor),
            addButton.leadingAnchor.constraint(equalTo: input.trailingAnchor, constant: 8),
            addButton.trailingAnchor.constraint(equalTo: hint.trailingAnchor),
            addButton.widthAnchor.constraint(equalToConstant: 72),
            currentButton.topAnchor.constraint(equalTo: input.bottomAnchor, constant: 12),
            currentButton.leadingAnchor.constraint(equalTo: hint.leadingAnchor),
            currentButton.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            removeButton.centerYAnchor.constraint(equalTo: currentButton.centerYAnchor),
            removeButton.trailingAnchor.constraint(equalTo: hint.trailingAnchor)
        ])
        inputField = input
        addCurrentButton = currentButton
        return page
    }

    func makeRegionPage() -> NSView {
        let page = NSView()
        let tabs = NSSegmentedControl(labels: ["白名单", "黑名单"], trackingMode: .selectOne, target: self, action: #selector(switchRegionTab(_:)))
        tabs.selectedSegment = 0
        let count = makeLabel("共 0 个")
        let noteHost = NSView()
        let hint = makeLabel("内置名单是官方支持地区。添加 IP、检查时区和语言都用这份名单。", secondary: true)
        let note = makeBlockNote()
        note.isHidden = true
        let scroll = makeTable(columns: [("code", "代码", 72), ("name", "名称", 240)]) { self.regionTable = $0 }
        regionTable?.rowHeight = 32
        let input = makeField("输入两位地区代码，例如 ID")
        let addButton = NSButton(title: "添加", target: self, action: #selector(addTypedRegion))
        let removeButton = NSButton(title: "删除选中", target: self, action: #selector(removeSelectedRegion))
        let restoreButton = NSButton(title: "恢复默认白名单", target: self, action: #selector(restoreDefaultRegions))
        let editors = NSView()
        place(editors, views: [input, addButton, removeButton, restoreButton])
        NSLayoutConstraint.activate([
            input.topAnchor.constraint(equalTo: editors.topAnchor),
            input.leadingAnchor.constraint(equalTo: editors.leadingAnchor),
            input.heightAnchor.constraint(equalToConstant: 28),
            addButton.centerYAnchor.constraint(equalTo: input.centerYAnchor),
            addButton.leadingAnchor.constraint(equalTo: input.trailingAnchor, constant: 8),
            addButton.widthAnchor.constraint(equalToConstant: 72),
            removeButton.centerYAnchor.constraint(equalTo: input.centerYAnchor),
            removeButton.leadingAnchor.constraint(equalTo: addButton.trailingAnchor, constant: 8),
            removeButton.trailingAnchor.constraint(equalTo: editors.trailingAnchor),
            restoreButton.topAnchor.constraint(equalTo: input.bottomAnchor, constant: 12),
            restoreButton.leadingAnchor.constraint(equalTo: editors.leadingAnchor),
            restoreButton.bottomAnchor.constraint(equalTo: editors.bottomAnchor)
        ])
        place(noteHost, views: [hint, note])
        pin(hint, to: noteHost)
        note.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            note.topAnchor.constraint(equalTo: noteHost.topAnchor),
            note.leadingAnchor.constraint(equalTo: noteHost.leadingAnchor),
            note.trailingAnchor.constraint(equalTo: noteHost.trailingAnchor),
            note.bottomAnchor.constraint(equalTo: noteHost.bottomAnchor)
        ])
        place(page, views: [tabs, count, noteHost, scroll, editors])
        let aboveEditors = scroll.bottomAnchor.constraint(equalTo: editors.topAnchor, constant: -12)
        let toPageBottom = scroll.bottomAnchor.constraint(equalTo: page.bottomAnchor)
        toPageBottom.isActive = false
        let editorsBottom = editors.bottomAnchor.constraint(equalTo: page.bottomAnchor)
        NSLayoutConstraint.activate([
            tabs.topAnchor.constraint(equalTo: page.topAnchor),
            tabs.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            tabs.widthAnchor.constraint(equalToConstant: 180),
            count.centerYAnchor.constraint(equalTo: tabs.centerYAnchor),
            count.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            noteHost.topAnchor.constraint(equalTo: tabs.bottomAnchor, constant: 12),
            noteHost.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            noteHost.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            noteHost.heightAnchor.constraint(equalToConstant: 36),
            scroll.topAnchor.constraint(equalTo: noteHost.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            aboveEditors,
            editors.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            editors.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            editorsBottom
        ])
        regionField = input
        regionCountLabel = count
        regionHintLabel = hint
        blockNote = note
        regionEditors = [editors]
        tableAboveEditors = aboveEditors
        tableToPageBottom = toPageBottom
        refreshRegionCount()
        return page
    }

    /// 黑名单说明。中间的「Anthropic 官方支持地区」可以点开。
    func makeBlockNote() -> NSTextView {
        let text = NSTextView()
        text.isEditable = false
        text.isSelectable = true
        text.drawsBackground = false
        text.textContainerInset = NSSize(width: 0, height: 0)
        text.textContainer?.lineFragmentPadding = 0
        text.textContainer?.widthTracksTextView = true
        let content = NSMutableAttributedString(
            string: "基于 Anthropic 官方支持地区 及美国 OFAC 出口管制规定：",
            attributes: [
                .font: NSFont.systemFont(ofSize: 13),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )
        let link = (content.string as NSString).range(of: "Anthropic 官方支持地区")
        content.addAttributes([
            .link: URL(string: "https://www.anthropic.com/supported-countries")!,
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ], range: link)
        text.textStorage?.setAttributedString(content)
        text.linkTextAttributes = [
            .foregroundColor: NSColor.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        return text
    }

    @objc func switchRegionTab(_ sender: NSSegmentedControl) {
        showingBlocklist = sender.selectedSegment == 1
        regionHintLabel?.isHidden = showingBlocklist
        blockNote?.isHidden = !showingBlocklist
        for view in regionEditors { view.isHidden = showingBlocklist }
        tableAboveEditors?.isActive = !showingBlocklist
        tableToPageBottom?.isActive = showingBlocklist
        updateRegionColumns()
        regionTable?.reloadData()
        refreshRegionCount()
    }

    /// 原因只在黑名单里出现。白名单仍是代码和名称两列。
    func updateRegionColumns() {
        guard let table = regionTable else { return }
        let reasonId = NSUserInterfaceItemIdentifier("reason")
        if table.tableColumn(withIdentifier: reasonId) == nil {
            let column = NSTableColumn(identifier: reasonId)
            column.title = "原因"
            column.minWidth = 180
            column.width = 280
            table.addTableColumn(column)
        }
        table.tableColumn(withIdentifier: reasonId)?.isHidden = !showingBlocklist
        if let name = table.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier("name")) {
            name.width = showingBlocklist ? 120 : 240
        }
    }

    func makeSettingsPage() -> NSView {
        let page = NSView()
        let launch = NSButton(checkboxWithTitle: "登录后自动启动", target: self, action: #selector(toggleLaunchAtLogin(_:)))
        launch.state = UserDefaults.standard.bool(forKey: launchAtLoginKey) ? .on : .off
        let timezone = NSButton(checkboxWithTitle: "检查系统时区", target: self, action: #selector(toggleTimezone(_:)))
        timezone.state = UserDefaults.standard.bool(forKey: checkTimezoneKey) ? .on : .off
        let timezoneDetail = makeLabel("", secondary: true)
        let language = NSButton(checkboxWithTitle: "检查系统语言", target: self, action: #selector(toggleLanguage(_:)))
        language.state = UserDefaults.standard.bool(forKey: checkLanguageKey) ? .on : .off
        let languageDetail = makeLabel("", secondary: true)
        let hint = makeLabel("勾选后，时区或语言对应的地区不在地区白名单里，也会关掉 Claude。默认两项都检查。", secondary: true)
        place(page, views: [launch, timezone, timezoneDetail, language, languageDetail, hint])
        NSLayoutConstraint.activate([
            launch.topAnchor.constraint(equalTo: page.topAnchor),
            launch.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            timezone.topAnchor.constraint(equalTo: launch.bottomAnchor, constant: 20),
            timezone.leadingAnchor.constraint(equalTo: launch.leadingAnchor),
            timezoneDetail.topAnchor.constraint(equalTo: timezone.bottomAnchor, constant: 6),
            timezoneDetail.leadingAnchor.constraint(equalTo: launch.leadingAnchor, constant: 20),
            timezoneDetail.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            language.topAnchor.constraint(equalTo: timezoneDetail.bottomAnchor, constant: 16),
            language.leadingAnchor.constraint(equalTo: launch.leadingAnchor),
            languageDetail.topAnchor.constraint(equalTo: language.bottomAnchor, constant: 6),
            languageDetail.leadingAnchor.constraint(equalTo: timezoneDetail.leadingAnchor),
            languageDetail.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            hint.topAnchor.constraint(equalTo: languageDetail.bottomAnchor, constant: 20),
            hint.leadingAnchor.constraint(equalTo: launch.leadingAnchor),
            hint.trailingAnchor.constraint(equalTo: page.trailingAnchor)
        ])
        launchCheckbox = launch
        timezoneCheckbox = timezone
        languageCheckbox = language
        timezoneLabel = timezoneDetail
        languageLabel = languageDetail
        return page
    }

    func makeAboutPage() -> NSView {
        let page = NSView()
        let sections: [(String, [String])] = [
            ("功能：", [
                "菜单栏显示可用、不可用或检查中。",
                "不可用时，自动关闭 Claude 桌面版，也自动关闭命令行里的 Claude Code。",
                "可用需要同时通过这三项：公网地址在 IP 白名单里；系统时区对应的地区在地区白名单里；第一种系统语言里的地区也在地区白名单里。",
                "时区和语言两项在「设置」里，默认都开启，可以关闭。"
            ]),
            ("原理：", [
                "切换 Wi-Fi，或者 VPN 连上、断开时，立刻检查一次公网地址。",
                "除此之外每 2 秒检查一次。",
                "Claude 桌面版或命令行正在运行时，每 2 秒向 ifconfig.me 检查一次。两个都没有运行时，每 20 秒检查一次。",
                "一次检查最多等待 4 秒，6 秒还没有结果就停止这次检查。",
                "检查到的地址不在 IP 白名单，或者时区、语言不在地区白名单里，状态改为不可用，并自动关闭正在运行的 Claude。",
                "这次没有检查到地址，状态改为检查中，不关闭 Claude，窗口里仍显示上次的地址。",
                "正在检查时又切换了网络，这次检查结束后会马上再检查一次。",
                "往 IP 白名单里添加地址时，先向 ipinfo.io 查询这个地址属于哪个地区，查询不到再向 ip-api.com 查询。一次最多等待 5 秒。",
                "查询不到地区，地区不在地区白名单里，或者地区在黑名单里，这个地址不会加入。",
                "地区白名单可以自行添加、删除。黑名单里的地区加不进去。点击「恢复默认白名单」会恢复内置名单，并去掉黑名单里的地区。",
                "黑名单是 19 个禁止地区，只能查看，不能加入白名单。"
            ]),
            ("风险：", [
                "从网络切换，到检查出新地址，中间最多大约 6 秒。这 6 秒里已经发出去的内容无法收回。",
                "这次没有检查到地址时，不会关闭 Claude。如果已经切换到其他网络，会继续使用上次的结果，直到下一次检查到地址。",
                "公网地址只采用 ifconfig.me 的结果。其他网站可能得到另一个出口地址。",
                "ipinfo.io 返回的地区，可能和 Anthropic 的判定不一致。",
                "时区和语言检查的是这台 Mac 的系统设置。",
                "官方不支持的地区，即使地址在白名单里，账号仍可能受到限制。"
            ])
        ]
        let document = NSView()
        let github = makeGitHubLine()
        github.translatesAutoresizingMaskIntoConstraints = false
        document.addSubview(github)
        NSLayoutConstraint.activate([
            github.topAnchor.constraint(equalTo: document.topAnchor, constant: 2),
            github.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 2),
            github.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -2),
            github.heightAnchor.constraint(equalToConstant: 20)
        ])
        var previous: NSView? = github
        for (title, items) in sections {
            let heading = makeLabel(title, bold: true)
            heading.preferredMaxLayoutWidth = 340
            heading.translatesAutoresizingMaskIntoConstraints = false
            document.addSubview(heading)
            heading.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 2).isActive = true
            heading.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -2).isActive = true
            if let previous {
                heading.topAnchor.constraint(equalTo: previous.bottomAnchor, constant: 16).isActive = true
            }
            previous = heading
            for item in items {
                let row = BulletRow(text: item)
                row.translatesAutoresizingMaskIntoConstraints = false
                document.addSubview(row)
                NSLayoutConstraint.activate([
                    row.leadingAnchor.constraint(equalTo: document.leadingAnchor, constant: 2),
                    row.trailingAnchor.constraint(equalTo: document.trailingAnchor, constant: -2),
                    row.topAnchor.constraint(equalTo: previous!.bottomAnchor, constant: 8)
                ])
                previous = row
            }
        }
        previous?.bottomAnchor.constraint(equalTo: document.bottomAnchor, constant: -8).isActive = true
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.documentView = document
        document.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        page.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: page.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: page.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: page.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: page.bottomAnchor),
            document.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            document.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            // 右侧留给滚动条，避免条子盖住最后几个字。
            document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor, constant: -18)
        ])
        return page
    }

    func makeTable(columns: [(String, String, CGFloat)], assign: (NSTableView) -> Void) -> NSScrollView {
        let table = NSTableView()
        for item in columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(item.0))
            column.title = item.1
            column.width = item.2
            table.addTableColumn(column)
        }
        table.headerView = columns.count > 1 ? NSTableHeaderView() : nil
        table.rowHeight = 28
        table.allowsEmptySelection = true
        assign(table)
        table.dataSource = self
        table.delegate = self
        table.reloadData()
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        return scroll
    }

    func place(_ page: NSView, views: [NSView]) {
        for view in views {
            view.translatesAutoresizingMaskIntoConstraints = false
            page.addSubview(view)
        }
    }

    func showPage(_ index: Int) {
        guard pages.indices.contains(index) else { return }
        currentPage = index
        for (offset, page) in pages.enumerated() {
            page.isHidden = offset != index
        }
        updateSidebar()
        if index == 2 { regionTable?.reloadData() }
    }

    @objc func sidebarClicked(_ sender: NSButton) {
        showPage(sender.tag)
    }

    @objc func openPage(_ sender: NSMenuItem) {
        showPage(sender.tag)
        showWindow()
    }

    /// 菜单里的状态只写可用或不可用。点它打开窗口，看具体原因。
    @objc func openStatus() {
        showPage(0)
        showWindow()
    }

    func buildStatusItem() {
        let menu = NSMenu()
        // 状态行离菜单顶边再留一点，大约 6 点。
        let topGap = NSMenuItem()
        topGap.view = NSView(frame: NSRect(x: 0, y: 0, width: 20, height: 6))
        topGap.isEnabled = false
        menu.addItem(topGap)
        let state = NSMenuItem(title: "状态：检查中", action: #selector(openStatus), keyEquivalent: "")
        state.target = self
        state.tag = 101
        let now = NSMenuItem(title: "当前网络IP：正在查询", action: #selector(openStatus), keyEquivalent: "")
        now.target = self
        now.tag = 102
        menu.addItem(state)
        menu.addItem(now)
        menu.addItem(.separator())
        // 顶部「状态：可用/不可用」已经能打开状态页，下面不再重复放「状态」。
        for (index, title) in pageTitles.enumerated() where index != 0 {
            let item = NSMenuItem(title: title, action: #selector(openPage(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            menu.addItem(item)
        }
        let stopClaude = NSMenuItem(title: "关闭 Claude 和命令行", action: #selector(confirmStopClaude(_:)), keyEquivalent: "")
        stopClaude.target = self
        menu.addItem(stopClaude)
        let quit = NSMenuItem(title: "退出", action: #selector(confirmQuit(_:)), keyEquivalent: "")
        quit.target = self
        menu.addItem(quit)
        menu.delegate = self
        statusItem.menu = menu
        paintStatusTitle("检查中")
    }

    /// 手动关掉桌面版和命令行。守卫自己还继续跑。
    @objc func confirmStopClaude(_ sender: Any?) {
        DispatchQueue.main.async {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = "要关掉正在运行的 Claude 吗？"
            alert.informativeText = "会同时关掉 Claude 桌面版，和命令行里的 Claude Code。CC Guard 还在菜单栏继续运行。"
            alert.addButton(withTitle: "取消")
            alert.addButton(withTitle: "关闭")
            if alert.runModal() == .alertSecondButtonReturn {
                killClaudeTree()
            }
        }
    }

    /// 退出后守卫不再运行，Claude 也不会再被自动关掉。先问一句，确认了才退。
    @objc func confirmQuit(_ sender: Any?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "要退出 CC Guard 吗？"
            alert.informativeText = "退出之后，这个软件不再检查网络，也不会自动关闭 Claude 桌面版和命令行里的 Claude Code。如果之后不在公司网络上使用 Claude，可能会有风险。"
            alert.addButton(withTitle: "取消")
            alert.addButton(withTitle: "退出")
            if alert.runModal() == .alertSecondButtonReturn {
                NSApp.terminate(self)
            }
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        menuTightened = false
        paintStatusTitle(menuTitle)
        let timer = Timer(timeInterval: 0.01, repeats: false) { [weak self] _ in
            self?.matchMenuBackground()
        }
        RunLoop.main.add(timer, forMode: .common)
    }

    /// 状态栏菜单默认是另一层灰。改成和主窗口一样的窗口底色。
    func matchMenuBackground() {
        for candidate in NSApp.windows where String(describing: type(of: candidate)).contains("Menu") {
            guard let effect = candidate.contentView as? NSVisualEffectView else { continue }
            effect.material = .windowBackground
            // 菜单从状态栏往下长，原点在左下。高度减 4、原点上移，底部空白少 4 点，不裁上面的菜单项。
            if !menuTightened {
                menuTightened = true
                var frame = candidate.frame
                frame.origin.y += 4
                frame.size.height -= 4
                candidate.setFrame(frame, display: true)
            }
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        paintStatusTitle(menuTitle)
    }

    /// 菜单栏只用三张状态图：可用、检查中、不可用。文字留在菜单里。
    func statusBarImage(for title: String) -> NSImage? {
        let name: String
        switch title {
        case "可用": name = "status-pass"
        case "不可用": name = "status-blocked"
        default: name = "status-checking"
        }
        if let cached = statusIcons[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "png"),
              let source = NSImage(contentsOf: url) else { return nil }
        // 15 点再向四周各加 2 像素（视网膜屏 2 像素 = 1 点）。不跟随按钮放大。
        let side: CGFloat = 17
        let image = NSImage(size: NSSize(width: side, height: side))
        image.isTemplate = false
        image.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        source.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        image.unlockFocus()
        statusIcons[name] = image
        return image
    }

    func paintStatusTitle(_ title: String) {
        let color = statusTint(title)
        if let image = statusBarImage(for: title), let button = statusItem.button {
            button.image = image
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleNone
            button.title = ""
            // 先让系统按内容算出带点击底的宽度，再左右各收 5 像素。
            // 视网膜屏 2 像素 = 1 点，左右各 5 像素一共少 5 点。不能窄过图标，否则图会被裁掉。
            statusItem.length = NSStatusItem.variableLength
            let natural = max(button.intrinsicContentSize.width, button.fittingSize.width)
            let trim: CGFloat = 5
            let width = max(image.size.width, natural - trim)
            statusItem.length = width
            if !loggedStatusWidth {
                loggedStatusWidth = true
                appendLog("状态栏背景 自然 \(natural) 点，现 \(width) 点，图标 \(image.size.width) 点")
            }
        }
        let menuFont = NSFont.menuFont(ofSize: 0)
        let line = NSMutableAttributedString(
            string: "状态：",
            attributes: [.font: menuFont, .foregroundColor: NSColor.labelColor]
        )
        line.append(NSAttributedString(
            string: title,
            attributes: [.font: menuFont, .foregroundColor: color]
        ))
        statusItem.menu?.item(withTag: 101)?.attributedTitle = line
    }

    func registerLoginItem() {
        guard let executable = Bundle.main.executablePath else { return }
        // Xcode 的运行产物在 DerivedData 里。写进登录项的话，下次编译路径一变就启动失败。
        guard Bundle.main.bundlePath.contains("/Applications/") else {
            appendLog("当前不是「应用程序」里的副本，不改开机启动")
            return
        }
        let plistPath = NSString(string: "~/Library/LaunchAgents/com.zhangxw.company-ip-guard.plist").expandingTildeInPath
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
        \t<key>Label</key>
        \t<string>com.zhangxw.company-ip-guard</string>
        \t<key>ProgramArguments</key>
        \t<array>
        \t\t<string>\(executable)</string>
        \t</array>
        \t<key>RunAtLoad</key>
        \t<true/>
        \t<key>KeepAlive</key>
        \t<dict>
        \t\t<key>SuccessfulExit</key>
        \t\t<false/>
        \t</dict>
        \t<key>ThrottleInterval</key>
        \t<integer>2</integer>
        \t<key>LimitLoadToSessionType</key>
        \t<string>Aqua</string>
        \t<key>ProcessType</key>
        \t<string>Interactive</string>
        </dict>
        </plist>
        """
        let existing = try? String(contentsOfFile: plistPath, encoding: .utf8)
        let uid = getuid()
        if existing == plist,
           runCapturing("/bin/launchctl", ["print", "gui/\(uid)/com.zhangxw.company-ip-guard"], timeout: 3)?.status == 0 {
            appendLog("开机启动已开启")
            return
        }
        let directory = (plistPath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        do {
            try plist.write(toFile: plistPath, atomically: true, encoding: .utf8)
        } catch {
            appendLog("开机启动写入失败：\(error.localizedDescription)")
            return
        }
        _ = runCapturing("/bin/launchctl", ["bootout", "gui/\(uid)/com.zhangxw.company-ip-guard"], timeout: 3)
        if runCapturing("/bin/launchctl", ["bootstrap", "gui/\(uid)", plistPath], timeout: 3)?.status == 0 {
            appendLog("已设置开机启动")
        } else {
            appendLog("开机启动设置失败")
            launchCheckbox?.state = .off
            UserDefaults.standard.set(false, forKey: launchAtLoginKey)
        }
    }

    func unregisterLoginItem() {
        let plistPath = NSString(string: "~/Library/LaunchAgents/com.zhangxw.company-ip-guard.plist").expandingTildeInPath
        let uid = getuid()
        let loaded = runCapturing("/bin/launchctl", ["print", "gui/\(uid)/com.zhangxw.company-ip-guard"], timeout: 3)?.status == 0
        if loaded, let bundle = Bundle.main.bundlePath as String? {
            let reopen = Process()
            reopen.executableURL = URL(fileURLWithPath: "/bin/bash")
            reopen.arguments = ["-c", "sleep 1; /usr/bin/open \"\(bundle)\""]
            reopen.standardOutput = FileHandle.nullDevice
            reopen.standardError = FileHandle.nullDevice
            try? reopen.run()
            _ = runCapturing("/bin/launchctl", ["bootout", "gui/\(uid)/com.zhangxw.company-ip-guard"], timeout: 3)
        }
        try? FileManager.default.removeItem(atPath: plistPath)
        appendLog("已关闭开机启动")
    }

    /// 拆掉以前的全局 Hook，避免每次发消息前都跑脚本。
    func removeClaudeHook() {
        let python = Process()
        python.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        guard let bundled = Bundle.main.path(forResource: "ensure_hook", ofType: "py") else { return }
        python.arguments = [bundled]
        python.standardOutput = Pipe()
        python.standardError = Pipe()
        try? python.run()
        python.waitUntilExit()
    }

    @objc func showWindow() {
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        if tableView === regionTable {
            return showingBlocklist ? blockedRegions.count : regions.count
        }
        return ips.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let identifier = tableColumn?.identifier ?? NSUserInterfaceItemIdentifier("cell")
        if tableView === regionTable {
            let code = (showingBlocklist ? blockedRegions : regions)[row]
            let text: String
            switch identifier.rawValue {
            case "code": text = code
            case "reason": text = blockReasons[code] ?? ""
            default: text = countryNames[code] ?? code
            }
            return centeredCell(tableView, identifier: identifier, text: text, mono: identifier.rawValue == "code")
        }
        return centeredCell(tableView, identifier: identifier, text: ips[row], mono: true)
    }

    /// 格子里的字靠左，并落在行高的正中。
    func centeredCell(_ tableView: NSTableView, identifier: NSUserInterfaceItemIdentifier, text: String, mono: Bool) -> NSView {
        let font = mono ? NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular) : NSFont.systemFont(ofSize: 13)
        if let cell = tableView.makeView(withIdentifier: identifier, owner: self) as? NSTableCellView, let field = cell.textField {
            field.stringValue = text
            field.font = font
            field.alignment = .left
            return cell
        }
        let cell = NSTableCellView()
        cell.identifier = identifier
        let field = NSTextField(labelWithString: text)
        field.font = font
        field.alignment = .left
        field.translatesAutoresizingMaskIntoConstraints = false
        field.lineBreakMode = .byTruncatingTail
        cell.addSubview(field)
        cell.textField = field
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
            field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            field.trailingAnchor.constraint(lessThanOrEqualTo: cell.trailingAnchor, constant: -8)
        ])
        return cell
    }

    @objc func toggleLaunchAtLogin(_ sender: NSButton) {
        let enabled = sender.state == .on
        UserDefaults.standard.set(enabled, forKey: launchAtLoginKey)
        if enabled {
            registerLoginItem()
        } else {
            unregisterLoginItem()
        }
    }

    @objc func toggleTimezone(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: checkTimezoneKey)
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    @objc func toggleLanguage(_ sender: NSButton) {
        UserDefaults.standard.set(sender.state == .on, forKey: checkLanguageKey)
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    @objc func addTypedIP() {
        let text = (inputField?.stringValue ?? "").trimmingCharacters(in: .whitespaces)
        guard isIPv4(text) else {
            showAlert("请输入完整的 IPv4 地址", "例如 122.10.253.18")
            return
        }
        beginAddIP(text)
    }

    @objc func addCurrentIP() {
        guard isIPv4(currentIP) else { return }
        beginAddIP(currentIP)
    }

    func beginAddIP(_ ip: String) {
        if ips.contains(ip) {
            apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
            return
        }
        if addingIP { return }
        addingIP = true
        setReasonText("正在确认 \(ip) 的地区。")
        lookupQueue.async { [weak self] in
            let country = lookupCountry(ip)
            DispatchQueue.main.async {
                guard let self else { return }
                self.addingIP = false
                self.finishAddIP(ip, country: country)
            }
        }
    }

    func finishAddIP(_ ip: String, country: String?) {
        guard let country else {
            showAlert("这个地址没有加入", "暂时查不到 \(ip) 属于哪个地区。")
            apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
            return
        }
        if blockedRegions.contains(country) {
            showAlert("这个地址没有加入", "\(ip) 属于 \(regionLabel(country))。这个地区在黑名单里，不能加入。")
            apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
            return
        }
        guard regions.contains(country) else {
            showAlert("这个地址没有加入", "\(ip) 属于 \(regionLabel(country))。这个地区不在地区白名单里。可以先在「地区白名单」里添加 \(country)，再回来添加。")
            apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
            return
        }
        ips.append(ip)
        saveAllowedIPs(ips)
        ipTable?.reloadData()
        inputField?.stringValue = ""
        appendLog("白名单增加 \(ip)，地区 \(country)")
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    @objc func removeSelectedIP() {
        guard let ipTable, ipTable.selectedRow >= 0, ipTable.selectedRow < ips.count else { return }
        let removed = ips.remove(at: ipTable.selectedRow)
        saveAllowedIPs(ips)
        ipTable.reloadData()
        appendLog("白名单删除 \(removed)")
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    @objc func addTypedRegion() {
        let text = (regionField?.stringValue ?? "").trimmingCharacters(in: .whitespaces).uppercased()
        guard isCountryCode(text) else {
            showAlert("请输入两位地区代码", "例如 ID、US、SG。")
            return
        }
        if blockedRegions.contains(text) {
            showAlert("这个地区没有加入", "\(regionLabel(text)) 在黑名单里，不能加入地区白名单。")
            return
        }
        if !regions.contains(text) {
            regions.append(text)
            regions.sort()
            saveAllowedRegions(regions)
            regionTable?.reloadData()
            refreshRegionCount()
            appendLog("地区白名单增加 \(text)")
        }
        regionField?.stringValue = ""
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    @objc func removeSelectedRegion() {
        guard let regionTable, regionTable.selectedRow >= 0, regionTable.selectedRow < regions.count else { return }
        let removed = regions.remove(at: regionTable.selectedRow)
        saveAllowedRegions(regions)
        regionTable.reloadData()
        refreshRegionCount()
        appendLog("地区白名单删除 \(removed)")
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    /// 把地区白名单写回程序里内置的官方支持地区。
    @objc func restoreDefaultRegions() {
        regions = defaultRegions.filter { !blockedRegions.contains($0) }.sorted()
        saveAllowedRegions(regions)
        regionTable?.reloadData()
        refreshRegionCount()
        appendLog("地区白名单已恢复默认，\(regions.count) 项")
        apply(ip: currentIP.isEmpty ? nil : currentIP, allowed: ips)
    }

    func refreshRegionCount() {
        let count = showingBlocklist ? blockedRegions.count : regions.count
        regionCountLabel?.stringValue = "共 \(count) 个"
    }

    func showAlert(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.runModal()
    }

    func scheduleCheck(force: Bool) {
        workQueue.async { [weak self] in
            guard let self else { return }
            if self.checking {
                self.pending = true
                if force { self.pendingForce = true }
                return
            }
            var forceThis = force
            repeat {
                self.pending = false
                self.pendingForce = false
                self.checking = true
                let claudeRunning = claudeIsRunning()
                let due = forceThis || Date().timeIntervalSince(self.lastFetch) >= (claudeRunning ? 2 : 20)
                if due {
                    let ip = fetchPublicIPv4()
                    self.lastFetch = Date()
                    DispatchQueue.main.async {
                        self.apply(ip: ip, allowed: self.ips)
                    }
                } else {
                    DispatchQueue.main.async {
                        self.refreshLabels()
                    }
                }
                self.checking = false
                forceThis = self.pendingForce
            } while self.pending
        }
    }

    func apply(ip: String?, allowed: [String]) {
        if let ip { currentIP = ip }
        let decision = makeDecision(ip: ip, allowed: allowed)
        menuTitle = decision.menuTitle
        stateText = decision.detail
        statusColor = decision.color
        appendLog("查询结果 \(ip ?? "失败")，白名单 \(allowed.joined(separator: ","))，\(decision.menuTitle)")
        refreshLabels()
        if decision.shouldKill {
            let reason = decision.detail.replacingOccurrences(of: "\n", with: " ")
            workQueue.async {
                if claudeIsRunning() {
                    appendLog("不通过，结束正在运行的 Claude：\(reason)")
                    killClaudeTree()
                }
            }
        }
    }

    func makeDecision(ip: String?, allowed: [String]) -> (menuTitle: String, detail: String, color: NSColor, shouldKill: Bool) {
        var reasons: [String] = []
        if let ip, !allowed.contains(ip) {
            reasons.append("当前网络IP不在白名单。到「IP白名单」把当前地址加进去。")
        }
        if UserDefaults.standard.bool(forKey: checkTimezoneKey) {
            let zone = TimeZone.current.identifier
            if let code = countryForTimezone(zone) {
                if !regions.contains(code) {
                    reasons.append("系统时区 \(zone) 对应 \(regionLabel(code))，不在地区名单里。")
                }
            } else {
                reasons.append("系统时区 \(zone) 对不上地区。")
            }
        }
        if UserDefaults.standard.bool(forKey: checkLanguageKey) {
            let language = languageRegion()
            if let code = language.code {
                if !regions.contains(code) {
                    reasons.append("系统语言 \(language.tag) 对应 \(regionLabel(code))，不在地区名单里。")
                }
            } else {
                reasons.append("系统语言 \(language.tag) 里没有地区。")
            }
        }
        if !reasons.isEmpty {
            return ("不可用", reasons.joined(separator: "\n"), statusTint("不可用"), true)
        }
        if ip == nil {
            let detail = currentIP.isEmpty ? "正在查询当前网络IP。" : "这次没查到当前网络IP。上面仍显示上一次的结果。"
            return ("检查中", detail, statusTint("检查中"), false)
        }
        return ("可用", "", statusTint("可用"), false)
    }

    func timezoneStatusText() -> String {
        let zone = TimeZone.current.identifier
        guard UserDefaults.standard.bool(forKey: checkTimezoneKey) else {
            return "当前时区 \(zone)。这项检查已关闭。"
        }
        guard let code = countryForTimezone(zone) else {
            return "当前时区 \(zone)，对不上地区。"
        }
        if regions.contains(code) {
            return "当前时区 \(zone)，对应 \(regionLabel(code))。在地区名单里。"
        }
        return "当前时区 \(zone)，对应 \(regionLabel(code))。不在地区名单里。"
    }

    func languageStatusText() -> String {
        let language = languageRegion()
        guard UserDefaults.standard.bool(forKey: checkLanguageKey) else {
            return "当前语言 \(language.tag)。这项检查已关闭。"
        }
        guard let code = language.code else {
            return "当前语言 \(language.tag) 里没有地区。"
        }
        if regions.contains(code) {
            return "当前语言 \(language.tag)，对应 \(regionLabel(code))。在地区名单里。"
        }
        return "当前语言 \(language.tag)，对应 \(regionLabel(code))。不在地区名单里。"
    }

    /// 系统设置里的地区，不是时区推出来的国家，也不是语言里的地区。
    func systemRegionValue() -> String {
        let code = Locale.current.region?.identifier.uppercased() ?? ""
        guard isCountryCode(code) else { return "未知" }
        return regionLabel(code)
    }

    func systemLanguageValue() -> String {
        let tag = Locale.preferredLanguages.first ?? ""
        return tag.isEmpty ? "未知" : tag
    }

    /// 可用时不显示原因。没有具体原因时也不放「无」。
    func hideReason() {
        reasonLabel?.isHidden = true
        reasonList?.isHidden = true
        reasonListBottom?.isActive = false
        reasonList?.subviews.forEach { $0.removeFromSuperview() }
    }

    /// 原因标题下面，每一条前面一个圆点。
    func setReasonText(_ body: String) {
        let lines = body.components(separatedBy: "\n").filter { !$0.isEmpty }
        guard !lines.isEmpty else {
            hideReason()
            return
        }
        reasonLabel?.isHidden = false
        reasonLabel?.stringValue = "原因："
        reasonLabel?.textColor = .labelColor
        reasonList?.isHidden = false
        guard let list = reasonList else { return }
        reasonListBottom?.isActive = false
        list.subviews.forEach { $0.removeFromSuperview() }
        let items = lines
        var previous: NSView?
        for item in items {
            let row = BulletRow(text: item)
            row.body.textColor = .labelColor
            row.translatesAutoresizingMaskIntoConstraints = false
            list.addSubview(row)
            row.leadingAnchor.constraint(equalTo: list.leadingAnchor).isActive = true
            row.trailingAnchor.constraint(equalTo: list.trailingAnchor).isActive = true
            if let previous {
                row.topAnchor.constraint(equalTo: previous.bottomAnchor, constant: 6).isActive = true
            } else {
                row.topAnchor.constraint(equalTo: list.topAnchor).isActive = true
            }
            previous = row
        }
        if let previous {
            let bottom = previous.bottomAnchor.constraint(equalTo: list.bottomAnchor)
            bottom.isActive = true
            reasonListBottom = bottom
        }
    }

    func refreshLabels() {
        currentLabel?.stringValue = "当前网络IP：\(currentIP.isEmpty ? "正在查询" : currentIP)"
        statusZoneLabel?.stringValue = "当前系统时区：\(TimeZone.current.identifier)"
        statusRegionLabel?.stringValue = "当前系统地区：\(systemRegionValue())"
        statusLanguageLabel?.stringValue = "当前系统语言：\(systemLanguageValue())"
        stateLabel?.stringValue = "当前状态：\(menuTitle)"
        stateLabel?.textColor = statusColor
        if addingIP {
            // 正在核对新地址时，保留那一行说明。
        } else if menuTitle == "可用" {
            hideReason()
        } else {
            setReasonText(stateText)
        }
        addCurrentButton?.isEnabled = isIPv4(currentIP) && !addingIP
        timezoneLabel?.stringValue = timezoneStatusText()
        languageLabel?.stringValue = languageStatusText()
        timezoneLabel?.textColor = timezoneLabelColor()
        languageLabel?.textColor = languageLabelColor()
        paintStatusTitle(menuTitle)
        if let menu = statusItem.menu {
            let address = menu.item(withTag: 102)
            let addressText = "当前网络IP：\(currentIP.isEmpty ? "正在查询" : currentIP)"
            address?.attributedTitle = NSAttributedString(
                string: addressText,
                attributes: [
                    .font: NSFont.menuFont(ofSize: 0),
                    .foregroundColor: NSColor.tertiaryLabelColor
                ]
            )
        }
    }

    func timezoneLabelColor() -> NSColor {
        guard UserDefaults.standard.bool(forKey: checkTimezoneKey) else { return .secondaryLabelColor }
        guard let code = countryForTimezone(TimeZone.current.identifier) else { return .systemRed }
        return regions.contains(code) ? .systemGreen : .systemRed
    }

    func languageLabelColor() -> NSColor {
        guard UserDefaults.standard.bool(forKey: checkLanguageKey) else { return .secondaryLabelColor }
        guard let code = languageRegion().code else { return .systemRed }
        return regions.contains(code) ? .systemGreen : .systemRed
    }
}

acquireSingleInstanceLock()
let app = NSApplication.shared
let delegate = GuardApp()
app.delegate = delegate
app.run()
