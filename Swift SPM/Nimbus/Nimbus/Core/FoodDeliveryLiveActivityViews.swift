//
//  FoodDeliveryLiveActivityViews.swift
//  Nimbus
//
//  SwiftUI building blocks for the food-delivery Live Activity, shared by the
//  OrderActivityWidget extension (Lock Screen / Dynamic Island, white on black)
//  and the in-app Food Delivery screen (system colors). Like the attributes, this
//  file belongs to BOTH targets (membership exception in the project).
//

import SwiftUI

// MARK: - Palette

/// Colors for the two surfaces the views render on.
struct DeliveryPalette {
    let primary: Color
    let secondary: Color
    let track: Color
    let pendingIcon: Color

    /// Lock Screen / Dynamic Island (dark background).
    static let onDark = DeliveryPalette(
        primary: .white,
        secondary: .white.opacity(0.65),
        track: .white.opacity(0.16),
        pendingIcon: .white.opacity(0.4)
    )

    /// In-app (light and dark mode).
    static let adaptive = DeliveryPalette(
        primary: .primary,
        secondary: .secondary,
        track: Color(.tertiarySystemFill),
        pendingIcon: Color(.tertiaryLabel)
    )

    /// Brand accent for the progress tracker; turns green once delivered.
    static func accent(delivered: Bool) -> Color { delivered ? .green : .orange }
}

// MARK: - Progress tracker

/// Five steps with icons, joined by a track that fills as the order advances.
/// Each step sits in an equal-width column so labels stay aligned under their node.
struct DeliveryProgressView: View {
    let stage: DeliveryStage
    var delivered = false
    var palette: DeliveryPalette = .onDark
    var showsLabels = true

    private var accent: Color { DeliveryPalette.accent(delivered: delivered) }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(DeliveryStage.allCases, id: \.self) { step in
                VStack(spacing: 5) {
                    HStack(spacing: 0) {
                        track(filled: step.rawValue <= stage.rawValue)
                            .opacity(step == DeliveryStage.allCases.first ? 0 : 1)
                        node(step)
                        track(filled: step.rawValue < stage.rawValue)
                            .opacity(step == DeliveryStage.allCases.last ? 0 : 1)
                    }
                    .frame(height: 26)
                    if showsLabels {
                        Text(step.trackerLabel)
                            .font(.system(size: 9, weight: step == stage ? .semibold : .regular))
                            .foregroundStyle(step == stage ? palette.primary : palette.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        // Keep the ideal height: when a sibling (e.g. the countdown timer) is laid out first, the
        // parent stack would otherwise squeeze the tracker and minimumScaleFactor shrinks the labels.
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Order status: \(stage.label)")
    }

    private func node(_ step: DeliveryStage) -> some View {
        let reached = step.rawValue <= stage.rawValue
        let current = step == stage
        return ZStack {
            Circle().fill(reached ? accent : palette.track)
            Image(systemName: reached && !current ? "checkmark" : step.systemImage)
                .font(.system(size: current ? 11 : 9, weight: .bold))
                .foregroundStyle(reached ? Color.white : palette.pendingIcon)
        }
        .frame(width: current ? 26 : 20, height: current ? 26 : 20)
        .shadow(color: current ? accent.opacity(0.6) : .clear, radius: 5)
    }

    private func track(filled: Bool) -> some View {
        Rectangle()
            .fill(filled ? accent : palette.track)
            .frame(height: 3)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Timeliness pill

struct DeliveryStatusPill: View {
    let timeliness: DeliveryTimeliness

    var body: some View {
        Label(timeliness.label, systemImage: timeliness.systemImage)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(timeliness.tint)
            .background(timeliness.tint.opacity(0.18), in: Capsule())
    }
}

// MARK: - ETA

/// Right-aligned ETA block: a live countdown plus the clock time for absolute
/// ETAs, the value as sent otherwise, and a check mark once delivered.
struct DeliveryETAView: View {
    let eta: DeliveryETA?
    let delivered: Bool
    var palette: DeliveryPalette = .onDark

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            if delivered {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.green)
            } else if let eta {
                switch eta {
                case .at(let date) where date > .now:
                    caption("Arriving in")
                    Text(timerInterval: Date.now...date, countsDown: true)
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 110, alignment: .trailing)
                        .foregroundStyle(palette.primary)
                    caption("by \(date.formatted(date: .omitted, time: .shortened))")
                case .at(let date):
                    caption("Arriving")
                    value("any minute")
                    caption("by \(date.formatted(date: .omitted, time: .shortened))")
                case .minutes(let minutes):
                    caption("Arriving in")
                    value("\(minutes) min")
                case .text(let text):
                    caption("ETA")
                    value(text)
                }
            }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(palette.secondary)
    }

    private func value(_ text: String) -> some View {
        Text(text)
            .font(.title3.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(palette.primary)
    }
}

/// Dynamic Island compact-trailing ETA: fixed width so the countdown never
/// stretches the island.
struct DeliveryCompactETAView: View {
    let state: FoodDeliveryLiveActivityAttributes.ContentState

    var body: some View {
        Group {
            if state.isDelivered {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else if let date = state.eta?.date, date > .now {
                Text(timerInterval: Date.now...date, countsDown: true, showsHours: false)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 42)
            } else if case .minutes(let minutes)? = state.eta {
                Text("\(minutes)m")
                    .monospacedDigit()
            } else {
                Image(systemName: state.timeliness?.systemImage ?? "clock.fill")
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(state.timeliness?.tint ?? .white)
    }
}
