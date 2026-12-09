//
//  FoodDeliveryLiveActivity.swift
//  OrderActivityWidget
//
//  Journey-driven food-delivery Live Activity. Lock Screen: restaurant header with
//  the on-time / early / delayed pill, the status headline with a live ETA
//  countdown, and a five-step tracker. Dynamic Island mirrors it; compact and
//  minimal show the current step and the countdown.
//

import ActivityKit
import AEPMessagingLiveActivity
import SwiftUI
import WidgetKit

struct FoodDeliveryLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FoodDeliveryLiveActivityAttributes.self) { context in
            FoodDeliveryLockScreenView(attributes: context.attributes, state: context.state, isStale: context.isStale)
                .activityBackgroundTint(Color.black.opacity(0.9))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let accent = DeliveryPalette.accent(delivered: state.isDelivered)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.restaurantName, systemImage: "fork.knife")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    DeliveryETAView(eta: state.eta, delivered: state.isDelivered)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(state.headline)
                        .font(.headline)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        DeliveryProgressView(stage: state.stage, delivered: state.isDelivered, showsLabels: false)
                        HStack(spacing: 8) {
                            if let timeliness = state.timeliness, !state.isDelivered {
                                DeliveryStatusPill(timeliness: timeliness)
                            }
                            Text(state.detail)
                                .font(.caption)
                                .lineLimit(1)
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: state.stage.systemImage)
                    .foregroundStyle(accent)
            } compactTrailing: {
                DeliveryCompactETAView(state: state)
            } minimal: {
                Image(systemName: state.stage.systemImage)
                    .foregroundStyle(state.timeliness == .delayed ? DeliveryTimeliness.delayed.tint : accent)
            }
            .keylineTint(accent)
        }
    }
}

// MARK: - Lock Screen

private struct FoodDeliveryLockScreenView: View {
    let attributes: FoodDeliveryLiveActivityAttributes
    let state: FoodDeliveryLiveActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.headline)
                        .font(.title3.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(isStale ? "Waiting for the latest update…" : state.detail)
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Spacer(minLength: 8)
                DeliveryETAView(eta: state.eta, delivered: state.isDelivered)
            }
            DeliveryProgressView(stage: state.stage, delivered: state.isDelivered)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .foregroundStyle(.white)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "fork.knife.circle.fill")
                .foregroundStyle(DeliveryPalette.accent(delivered: state.isDelivered))
            Text(attributes.restaurantName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            if let orderNumber = attributes.orderNumber, !orderNumber.isEmpty {
                Text("#\(orderNumber)")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.5))
            }
            Spacer(minLength: 8)
            if let timeliness = state.timeliness, !state.isDelivered {
                DeliveryStatusPill(timeliness: timeliness)
            }
        }
    }
}

// MARK: - Previews (the demo journey, step by step)

private extension FoodDeliveryLiveActivityAttributes {
    static let preview = FoodDeliveryLiveActivityAttributes(
        liveActivityData: LiveActivityData(liveActivityID: "preview"),
        restaurantName: "Pizza Hut",
        orderNumber: "4821"
    )
}

private extension FoodDeliveryLiveActivityAttributes.ContentState {
    static func at(_ status: String, _ minutes: Double, _ timeliness: String) -> Self {
        Self(orderStatus: status, eta: .at(Date().addingTimeInterval(minutes * 60)), currentStatus: timeliness)
    }

    static let ordered = at("Ordered", 35, "On time")
    static let accepted = at("Order Accepted", 32, "On time")
    static let preparingDelayed = at("Preparing", 42, "Delayed")
    static let onTheWayEarly = at("On the Way", 9, "Arriving Early")
    static let delivered = Self(orderStatus: "Delivered", eta: nil, currentStatus: "On time")
}

#Preview("Lock Screen", as: .content, using: FoodDeliveryLiveActivityAttributes.preview) {
    FoodDeliveryLiveActivity()
} contentStates: {
    FoodDeliveryLiveActivityAttributes.ContentState.ordered
    FoodDeliveryLiveActivityAttributes.ContentState.accepted
    FoodDeliveryLiveActivityAttributes.ContentState.preparingDelayed
    FoodDeliveryLiveActivityAttributes.ContentState.onTheWayEarly
    FoodDeliveryLiveActivityAttributes.ContentState.delivered
}

#Preview("Island expanded", as: .dynamicIsland(.expanded), using: FoodDeliveryLiveActivityAttributes.preview) {
    FoodDeliveryLiveActivity()
} contentStates: {
    FoodDeliveryLiveActivityAttributes.ContentState.preparingDelayed
    FoodDeliveryLiveActivityAttributes.ContentState.onTheWayEarly
}

#Preview("Island compact", as: .dynamicIsland(.compact), using: FoodDeliveryLiveActivityAttributes.preview) {
    FoodDeliveryLiveActivity()
} contentStates: {
    FoodDeliveryLiveActivityAttributes.ContentState.onTheWayEarly
    FoodDeliveryLiveActivityAttributes.ContentState.delivered
}

#Preview("Island minimal", as: .dynamicIsland(.minimal), using: FoodDeliveryLiveActivityAttributes.preview) {
    FoodDeliveryLiveActivity()
} contentStates: {
    FoodDeliveryLiveActivityAttributes.ContentState.preparingDelayed
}
