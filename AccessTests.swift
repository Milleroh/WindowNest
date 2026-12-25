import Cocoa
import ApplicationServices

@main struct AccessTests {
    static func main() {
        let ids:Set<String> = ["test.one","test.two",""]
        assert(WindowAccess.targets(ids,check:{_ in false}).isEmpty)
        assert(WindowAccess.targets(ids,check:{$0 == "test.one"}) == ["test.one"])
        assert(WindowAccess.targets(ids,check:{_ in true}) == ["test.one","test.two"])
        assert(WindowAccess.targets([],check:{_ in true}).isEmpty)
        assert(!WindowAccess.allowed(""))
        let quiet = WindowAccess.options(for:"test.one")
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        assert(quiet[prompt] == nil)
        if #available(macOS 27.3, *) {
            let target = kAXTrustedCheckOptionTargetBundleIdentifier as String
            assert(quiet[target] as? String == "test.one")
            let request = WindowAccess.options(for:"test.one",prompt:true)
            assert(request[target] as? String == "test.one")
            assert(request[prompt] as? Bool == true)
        }
        print("Access checks passed")
    }
}
