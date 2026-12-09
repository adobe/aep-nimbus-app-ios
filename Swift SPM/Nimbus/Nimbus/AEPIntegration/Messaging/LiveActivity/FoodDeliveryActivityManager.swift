//
//  FoodDeliveryActivityManager.swift
//  Nimbus
//
//  Real FoodDeliveryActivityService, backed by ActivityKit. The SDK observes the
//  activity type (registered in AEPBootstrapper) and syncs its push-to-start and
//  update tokens to AJO, so the journey can start it remotely and drive updates:
//
//    "content-state": { "orderStatus": "On the Way", "eta": 1796400600, "currentStatus": "Delayed" }
//

import ActivityKit
import AEPMessagingLiveActivity
import AEPServices
import Foundation

final class FoodDeliveryActivityManager: FoodDeliveryActivityService {

    enum StartError: LocalizedError {
        case liveActivitiesDisabled

        var errorDescription: String? {
            "Live Activities are turned off for Nimbus. Enable them in Settings > Nimbus."
        }
    }

    func start(
        liveActivityID: String,
        restaurantName: String,
        orderNumber: String?,
        initialState: FoodDeliveryLiveActivityAttributes.ContentState
    ) async throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            throw StartError.liveActivitiesDisabled
        }
        await end(finalState: nil) // one demo order at a time

        let attributes = FoodDeliveryLiveActivityAttributes(
            liveActivityData: LiveActivityData(liveActivityID: liveActivityID),
            restaurantName: restaurantName,
            orderNumber: orderNumber
        )
        _ = try Activity.request(
            attributes: attributes,
            content: .init(state: initialState, staleDate: nil),
            pushType: .token
        )
        Log.debug(label: "Nimbus", "Food delivery Live Activity started locally — \(liveActivityID)")
    }

    func update(_ state: FoodDeliveryLiveActivityAttributes.ContentState) async {
        for activity in Activity<FoodDeliveryLiveActivityAttributes>.activities {
            await activity.update(.init(state: state, staleDate: nil))
        }
    }

    func end(finalState: FoodDeliveryLiveActivityAttributes.ContentState?) async {
        for activity in Activity<FoodDeliveryLiveActivityAttributes>.activities {
            if let finalState {
                await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .default)
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    // Follows ActivityKit itself, so remote AJO pushes (and push-to-start) reach the
    // app's screen, not only the Lock Screen / Dynamic Island.
    func updates() -> AsyncStream<FoodDeliverySnapshot?> {
        AsyncStream { continuation in
            let supervisor = Task {
                continuation.yield(Self.current())
                await withTaskGroup(of: Void.self) { group in
                    for activity in Activity<FoodDeliveryLiveActivityAttributes>.activities {
                        group.addTask { await Self.follow(activity, continuation) }
                    }
                    for await activity in Activity<FoodDeliveryLiveActivityAttributes>.activityUpdates {
                        group.addTask { await Self.follow(activity, continuation) }
                    }
                }
            }
            continuation.onTermination = { _ in supervisor.cancel() }
        }
    }

    private static func follow(
        _ activity: Activity<FoodDeliveryLiveActivityAttributes>,
        _ continuation: AsyncStream<FoodDeliverySnapshot?>.Continuation
    ) async {
        continuation.yield(current())
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                for await _ in activity.contentUpdates { continuation.yield(current()) }
            }
            group.addTask {
                for await _ in activity.activityStateUpdates { continuation.yield(current()) }
            }
        }
    }

    /// The most recently started activity that is still running, if any. Nonisolated:
    /// it is read from ActivityKit's update streams, off the main actor.
    private nonisolated static func current() -> FoodDeliverySnapshot? {
        Activity<FoodDeliveryLiveActivityAttributes>.activities
            .last { [.active, .stale, .pending].contains($0.activityState) }
            .map { activity in
                FoodDeliverySnapshot(
                    liveActivityID: activity.attributes.liveActivityData.liveActivityID ?? activity.id,
                    restaurantName: activity.attributes.restaurantName,
                    orderNumber: activity.attributes.orderNumber,
                    state: activity.content.state
                )
            }
    }
}
