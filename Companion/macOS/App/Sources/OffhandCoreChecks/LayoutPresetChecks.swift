import Foundation
import OffhandCore

func checkLayoutPresets() {
    var left = D(1, 1, "Panel", 0, 0, 1920, 1080, 1)
    var right = D(2, 2, "Panel", 1920, 0, 1920, 1080, 1)
    left.persistentID = "monitor-A"
    right.persistentID = "monitor-B"
    let screens = [left, right]
    do {
        let layouts: [SpanLayout] = [.dual, .split(gameOnLeft: false),
            .partial(occupiedWidth: 1600, workspaceWidth: 500, occupiedRight: true, gameOnLeft: false)]
        var store = LayoutPresets()
        for (i, layout) in layouts.enumerated() {
            let plan = try Planner.plan(displays: screens, mainhand: 1, workspace: 2, layout: layout)
            try store.save(LayoutPreset(name: "Mode \(i)", plan: plan, connected: screens))
        }
        let copy = try JSONDecoder().decode(LayoutPresets.self, from: JSONEncoder().encode(store))
        check(copy.items == store.items, "saved settings round trip for every layout mode")
        var reconnected = [right, left]
        reconnected[0].id = 55
        reconnected[1].id = 77
        for (i, item) in copy.items.enumerated() {
            let plan = try item.resolve(reconnected, titleBar: 28)
            check(plan.mainhand.id == 77 && plan.workspace.id == (i == 0 ? 55 : 77) && plan.layout == layouts[i],
                  "preset \(i) resolves its UUIDs across changed display IDs")
        }
        var duplicate = left
        duplicate.id = 99
        let wrongUUID = [right]
        for invalid in [wrongUUID, [left], [left, duplicate, right]] {
            do {
                _ = try copy.items[0].resolve(invalid, titleBar: 0)
                check(false, "missing or ambiguous display must refuse the preset")
            } catch LayoutPreset.Problem.display {
                check(true, "a missing or ambiguous display cannot be substituted by name")
            }
        }
        var scaled = left
        scaled.scale = 2
        do {
            _ = try copy.items[1].resolve([scaled], titleBar: 0)
            check(false, "changed display mode must refuse the saved layout")
        } catch LayoutPreset.Problem.displayMode { check(true, "saved display scale is checked") }
        let changed = try Planner.plan(displays: screens, mainhand: 2, workspace: 1, layout: .split(gameOnLeft: true))
        do {
            try store.save(LayoutPreset(name: "mode 1", plan: changed, connected: screens))
            check(false, "duplicate names must preserve the existing layout")
        } catch LayoutPreset.Problem.duplicate { check(true, "names are unique ignoring case") }
        let item = store.items[1]
        try store.save(LayoutPreset(id: item.id, name: item.name, plan: changed, connected: screens))
        let updated = try store.items[1].resolve(screens, titleBar: 0)
        check(store.items.count == 3 && updated.mainhand.id == right.id && updated.layout == changed.layout,
              "Update replaces exactly the selected layout")
        store.remove(item.id)
        check(store.items.count == 2 && store.items.allSatisfy { $0.id != item.id }, "Remove deletes only the selected layout")

        var third = D(3, 3, "Panel", 3840, 0, 1920, 1080, 1)
        third.persistentID = "monitor-C"
        let config = MultiWorkspaceLayout(game: RegionSelection(displayID: "monitor-A"), workspaces: [
            NamedWorkspace(id: "A", area: RegionSelection(displayID: "monitor-B")),
            NamedWorkspace(id: "B", area: RegionSelection(displayID: "monitor-C"))
        ], primaryWorkspace: "A")
        let arrangement = screens + [third]
        let multi = try Planner.plan(displays: arrangement, mainhand: 0, workspace: 0, layout: .regions(config))
        let custom = try LayoutPreset(name: "Map and bags", plan: multi, connected: arrangement)
        let loaded = try JSONDecoder().decode(LayoutPreset.self, from: JSONEncoder().encode(custom))
        let resolved = try loaded.resolve(Array(arrangement.reversed()), titleBar: 28)
        check(resolved.regions.map(\.id) == ["A", "B"] && resolved.primaryWorkspace == "A" &&
              resolved.mainhand.id == left.id && resolved.regions[1].display.id == third.id,
              "custom preset retains every workspace and its primary across enumeration changes")
        var smaller = third
        smaller.frame.width = 1600
        do {
            _ = try loaded.resolve(screens + [smaller], titleBar: 28)
            check(false, "secondary workspace display mode changed")
        } catch LayoutPreset.Problem.displayMode {
            check(true, "custom presets check even non-primary workspace display modes")
        }

        try store.save(loaded)
        while store.items.count < 20 {
            try store.save(LayoutPreset(name: "Extra \(store.items.count)", plan: multi, connected: arrangement))
        }
        let originalItems = store.items
        let renamed = try store.rename(custom.id, to: "  MAP AND BAGS  ")
        check(renamed.name == "MAP AND BAGS" && store.items.map(\.id) == originalItems.map(\.id),
              "a case-only rename trims the name and keeps every ID in order even at capacity")
        let reopened = try JSONDecoder().decode(LayoutPresets.self, from: JSONEncoder().encode(store))
        check(reopened.items == store.items, "the renamed library survives serialization")
        var reverted = reopened
        _ = try reverted.rename(custom.id, to: custom.name)
        check(reverted.items == originalItems, "rename changes only the label, including for custom layouts")
        do {
            _ = try renamed.resolve(screens, titleBar: 0)
            check(false, "renaming a disconnected layout must preserve its display requirements")
        } catch LayoutPreset.Problem.display { check(true, "disconnected display binding survives rename") }
        for invalid in ["   ", "a|b", "a\nb", String(repeating: "a", count: 49)] {
            do {
                _ = try store.rename(custom.id, to: invalid)
                check(false, "rename should reject an invalid layout name")
            } catch LayoutPreset.Problem.name { check(store.items == reopened.items, "invalid rename leaves the library intact") }
        }
        do {
            _ = try store.rename(custom.id, to: "mode 0")
            check(false, "rename must reject another profile's name")
        } catch LayoutPreset.Problem.duplicate { check(store.items == reopened.items, "colliding rename preserves both layouts") }
        do {
            _ = try store.rename(UUID(), to: "Missing")
            check(false, "an unknown ID cannot create a new layout through rename")
        } catch LayoutPreset.Problem.missing { check(store.items == reopened.items, "missing rename never creates a layout") }
    } catch { check(false, "saved layout checks threw \(error)") }
}
