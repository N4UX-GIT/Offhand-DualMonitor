import Foundation
import OffhandCore

func checkClientSelection() {
    let root = URL(fileURLWithPath: "/Applications/World of Warcraft", isDirectory: true)
    let retail = root.appendingPathComponent("_retail_", isDirectory: true)
    let forever = root.appendingPathComponent("_forever_", isDirectory: true)
    check(AddonInstall.clientFolder(forBundle: retail.appendingPathComponent("World of Warcraft.app"))?.path == retail.path,
          "bundle resolves to its own WoW flavour")
    let ids = ["42/100", "43/101"]
    func choose(_ selected: String, _ folder: URL) -> Int? {
        AddonInstall.targetIndex(clientIDs: ids, folders: [retail, forever], selection: selected, install: folder)
    }
    check(choose("", retail) == nil, "multiple running clients require a selection")
    check(choose(ids[1], forever) == 1, "selected process and installation match")
    check(choose(ids[1], retail) == nil, "a different installation cannot receive this client's layout")
    check(choose("43/99", forever) == nil, "a recycled PID cannot inherit an earlier selection")
    check(AddonInstall.targetIndex(clientIDs: [ids[0]], folders: [retail], selection: "", install: retail) == 0,
          "one matching client is selected automatically")
    let prefix = "## Version: 2.1.5\n## X-Offhand-Addon-Release: beta.44\n"
    let status = AddonInstall.status(fromTOC: prefix + "## X-Offhand-Companion-Protocol: 1", coreExists: true)
    check(status.version == "2.1.5-beta.44" && status.supportsDualDisplay, "addon release and protocol")
    check(!AddonInstall.status(fromTOC: prefix + "## X-Offhand-Companion-Protocol: 2", coreExists: true).supportsDualDisplay,
          "unknown bridge protocol requires update")
    check(!AddonInstall.status(fromTOC: prefix + "## X-Offhand-Topology-Schemas: unknown", coreExists: true).supportsDualDisplay,
          "malformed schema metadata cannot permit a write")
}
