import Foundation
import ActivityKit

/// Manages the iOS Dynamic Island & Lock Screen Live Activity HUD during navigation.
public final class LiveActivityManager {
    public static let shared = LiveActivityManager()
    private var currentActivity: Activity<GT5NavAttributes>?

    private init() {}

    public func start(destination: String, initialState: GT5NavAttributes.ContentState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        end()
        let attrs = GT5NavAttributes(destinationName: destination)
        let content = ActivityContent(state: initialState, staleDate: Date().addingTimeInterval(60))
        currentActivity = try? Activity.request(attributes: attrs, content: content, pushType: nil)
    }

    public func update(state: GT5NavAttributes.ContentState) {
        guard let activity = currentActivity else { return }
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(60))
        Task {
            await activity.update(content)
        }
    }

    public func end() {
        guard let activity = currentActivity else { return }
        currentActivity = nil
        Task {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
