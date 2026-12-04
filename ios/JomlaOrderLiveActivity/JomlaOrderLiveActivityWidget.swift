import SwiftUI
#if canImport(WidgetKit) && canImport(ActivityKit)
import WidgetKit
import ActivityKit

@available(iOS 16.1, *)
struct JomlaOrderLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: JomlaOrderActivityAttributes.self) { context in
            // Lock Screen / Banner Live Activity
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("طلب جُملة #\(context.attributes.orderNumber)", systemImage: "shippingbox.fill")
                        .font(.headline)
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(context.state.progressPercent)%")
                        .font(.subheadline.bold())
                        .foregroundColor(Color(red: 0.22, green: 0.74, blue: 0.97))
                }
                Text(context.state.statusLabel)
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                ProgressView(value: Double(context.state.progressPercent), total: 100.0)
                    .tint(Color(red: 0.22, green: 0.74, blue: 0.97))
                Text(context.state.subtitle)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.8))
            }
            .padding()
            .activityBackgroundTint(Color(red: 0.05, green: 0.11, blue: 0.21))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("#\(context.attributes.orderNumber)", systemImage: "shippingbox.fill")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("\(context.state.progressPercent)%")
                        .font(.caption.bold())
                        .foregroundColor(Color(red: 0.22, green: 0.74, blue: 0.97))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.state.statusLabel)
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                        ProgressView(value: Double(context.state.progressPercent), total: 100.0)
                            .tint(Color(red: 0.22, green: 0.74, blue: 0.97))
                        Text(context.state.subtitle)
                            .font(.caption2)
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: "shippingbox.fill")
                    .foregroundColor(Color(red: 0.22, green: 0.74, blue: 0.97))
            } compactTrailing: {
                Text("\(context.state.progressPercent)%")
                    .font(.caption2.bold())
                    .foregroundColor(.white)
            } minimal: {
                Image(systemName: "shippingbox.fill")
                    .foregroundColor(Color(red: 0.22, green: 0.74, blue: 0.97))
            }
        }
    }
}
#endif
