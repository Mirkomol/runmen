// Run with desktop/mac/test.sh, which compiles this together with Model.swift.
import Foundation

var failures = 0
func check(_ ok: Bool, _ what: String, line: Int = #line) {
    if !ok { failures += 1; print("FAIL line \(line): \(what)") }
}

func process(_ pid: Int, _ sockets: String, folder: String = "/Users/me/shop") -> Proc {
    let json = """
    {"PID":\(pid),"UID":501,"Name":"node","Start":"Fri Jan 1 09:05:00 2027","ID":"x","CPU":1.5,"KB":2048,"Directory":"\(folder)","Sockets":\(sockets),"CanStop":true}
    """
    return try! JSONDecoder().decode(Proc.self, from: Data(json.utf8))
}
func socket(_ port: Int, _ address: String = "127.0.0.1", _ family: String = "IPv4", web: String = "http", proto: String = "TCP") -> String {
    "{\"Web\":\"\(web)\",\"Protocol\":\"\(proto)\",\"Address\":\"\(address)\",\"Family\":\"\(family)\",\"Port\":\(port),\"Local\":true}"
}

// Decoding: the service sends null when a process has no ports.
let idle = process(7, "null")
check(idle.sockets.isEmpty, "null sockets")
check(idle.started != nil, "start time is parsed")
check(idle.folder == "shop", "folder")
check(process(7, "null", folder: "").folder.isEmpty, "no folder")
check(process(7, "null", folder: "/Users/me/Library/Containers/x/Data").folder.isEmpty, "app data is not a project")

// Addresses
func url(_ text: String) -> String? { process(1, "[\(text)]").sockets[0].url?.absoluteString }
check(url(socket(3000, "*")) == "http://127.0.0.1:3000", "any IPv4 interface")
check(url(socket(3000, "*", "IPv6")) == "http://[::1]:3000", "any IPv6 interface")
check(url(socket(3000, "::1", "IPv6")) == "http://[::1]:3000", "IPv6 loopback")
check(url(socket(8443, web: "")) == "https://127.0.0.1:8443", "usual HTTPS port")
check(url(socket(5353, web: "", proto: "UDP")) == nil, "UDP has no page")

// Web servers: both address families make one server.
let both = process(1, "[\(socket(3000)),\(socket(3000, "::1", "IPv6")),\(socket(3000)),\(socket(9229, web: ""))]")
let rows = portRows([both])
check(rows.count == 3, "repeated sockets collapse")
check(Set(rows.map(\.id)).count == rows.count, "row ids are unique")
check(webServers(rows).map(\.url.absoluteString) == ["http://localhost:3000"], "one server per port")
let rival = process(2, "[\(socket(3000, "::1", "IPv6"))]")
check(webServers(portRows([process(1, "[\(socket(3000))]"), rival])).map(\.url.absoluteString) == ["http://127.0.0.1:3000", "http://[::1]:3000"], "shared port keeps exact addresses")

// History
let moved = changes(from: rows, to: portRows([process(1, "[\(socket(3000)),\(socket(4000))]")]))
check(moved.filter(\.opened).map(\.row.port) == [4000], "opened port")
check(moved.filter { !$0.opened }.map(\.row.port).sorted() == [3000, 9229], "closed ports")
check(changes(from: rows, to: rows).isEmpty, "no changes")

// Search
check(rows[0].matches("SHOP") && rows[0].matches("localhost:3000") && !rows[0].matches("postgres"), "search")

// Charts break at pauses and at missing values.
func reading(_ second: Int, _ cpu: String) -> Reading {
    let json = "{\"At\":\(second * 1000),\"CPU\":\(cpu),\"GPU\":null,\"AppCPU\":null,\"Total\":200,\"Used\":50,\"AppRAM\":1}"
    return Reading(sample: try! JSONDecoder().decode(Sample.self, from: Data(json.utf8)), interval: 5, appCPU: nil, appRAM: 0)
}
let line = points([reading(0, "1"), reading(5, "2"), reading(60, "3"), reading(65, "null"), reading(70, "4")], \.cpu)
check(line.map(\.segment) == [0, 0, 1, 2], "segments \(line.map(\.segment))")
check(points([reading(0, "1")], \.gpu).isEmpty, "missing GPU")
check(reading(0, "1").sample.ram == 25, "memory share")
let begin = Date(timeIntervalSince1970: 1000)
check(timeTicks(begin...begin.addingTimeInterval(300)).map(\.timeIntervalSince1970) == [1020, 1080, 1140, 1200, 1260], "time ticks")

print(failures == 0 ? "Swift model: all checks passed" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
