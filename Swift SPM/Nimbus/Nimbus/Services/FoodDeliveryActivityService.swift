//
//  FoodDeliveryActivityService.swift
//  Nimbus
//
//  Seam for the journey-driven food-delivery Live Activity. An AJO journey
//  normally starts, updates and ends it remotely (push-to-start + content-state
//  pushes). These calls cover the local-start case (the app starts it, the
//  journey updates and ends it) and offline rehearsal of the demo.
//

protocol FoodDeliveryActivityService {
    /// Starts an activity on this device. Throws when Live Activities are disabled.
    func start(
        liveActivityID: String,
        restaurantName: String,
        orderNumber: String?,
        initialState: FoodDeliveryLiveActivityAttributes.ContentState
    ) async throws

    /// Applies a content-state update locally (what an AJO update push does remotely).
    func update(_ state: FoodDeliveryLiveActivityAttributes.ContentState) async

    /// Ends the running activity. With a final state it stays on the Lock Screen
    /// until the system dismisses it; without one it is removed immediately.
    func end(finalState: FoodDeliveryLiveActivityAttributes.ContentState?) async

    /// Emits the running activity when it starts, on every content-state change
    /// (local update OR remote AJO push), and nil once none is running.
    func updates() -> AsyncStream<FoodDeliverySnapshot?>
}

nonisolated struct FoodDeliverySnapshot: Equatable {
    let liveActivityID: String
    let restaurantName: String
    let orderNumber: String?
    let state: FoodDeliveryLiveActivityAttributes.ContentState
}
