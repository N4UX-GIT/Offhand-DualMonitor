import Foundation

public enum DisplayDisconnect {
    public enum Decision { case unaffected, review, restore }

    /// Both AX frames use the primary display's top-left. A changed primary or a
    /// relocated surviving display makes it unsafe to infer who moved the window.
    public static func decision(selected: [Display], previous: [Display], current: [Display],
                                confirmedAX: ScreenRect, observedAX: ScreenRect?) -> Decision {
        func matches(_ d: Display) -> [Display] {
            if let uuid = d.persistentID, !uuid.isEmpty { return current.filter { $0.persistentID == uuid } }
            return current.filter { $0.id == d.id && $0.name == d.name }
        }
        let survivors = selected.map(matches)
        guard !survivors.allSatisfy({ $0.count == 1 }) else { return .unaffected }
        guard survivors.contains(where: { $0.isEmpty }), survivors.allSatisfy({ $0.count <= 1 }),
              survivors.contains(where: { $0.count == 1 }),
              selected.allSatisfy({ display in
                  guard let uuid = display.persistentID, !uuid.isEmpty else { return false }
                  return previous.filter { $0.persistentID == uuid }.count == 1
              }),
              let primary = previous.first(where: { $0.isPrimary }), let uuid = primary.persistentID,
              !uuid.isEmpty, let currentPrimary = current.first(where: { $0.isPrimary }),
              matches(primary).count == 1, currentPrimary.persistentID == uuid,
              currentPrimary.frame == primary.frame, currentPrimary.scale == primary.scale,
              zip(selected, survivors).allSatisfy({ pair in
                  guard let display = pair.1.first else { return true }
                  return display.frame == pair.0.frame && display.scale == pair.0.scale
              }),
              confirmedAX.isUsable, observedAX == confirmedAX else { return .review }
        return .restore
    }
}
