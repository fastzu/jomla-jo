import Foundation
#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
public struct JomlaOrderActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var status: String
        public var statusLabel: String
        public var subtitle: String
        public var progressPercent: Int
        public var stepIndex: Int

        public init(
            status: String,
            statusLabel: String,
            subtitle: String,
            progressPercent: Int,
            stepIndex: Int
        ) {
            self.status = status
            self.statusLabel = statusLabel
            self.subtitle = subtitle
            self.progressPercent = progressPercent
            self.stepIndex = stepIndex
        }
    }

    public var orderId: String
    public var orderNumber: String

    public init(orderId: String, orderNumber: String) {
        self.orderId = orderId
        self.orderNumber = orderNumber
    }
}
#endif
