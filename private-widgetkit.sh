#!/bin/bash
# Makes a copy of Apple's WidgetKit module description that also declares the rotation behind Apple's clock hands.
# It is the only effect that keeps moving in a widget. Also the background style: without it macOS puts an opaque base
# behind the widget, whatever the widget draws. Apple documents neither, so a macOS update could break them.
set -e
OUT=$1/WidgetKit.framework; [ -d "$OUT" ] && exit 0
mkdir -p "$1"; cp -R "$(xcrun --show-sdk-path)/System/Library/Frameworks/WidgetKit.framework" "$1/"; chmod -R u+w "$OUT"
for f in "$OUT"/Versions/A/Modules/WidgetKit.swiftmodule/*.swiftinterface; do cat >> "$f" <<'S'
@available(macOS 14.0, *)
public struct _ClockHandRotationEffect {
  public enum Period {
    case custom(Foundation.TimeInterval)
    case secondHand
    case hourHand
    case minuteHand
  }
}
@available(macOS 14.0, *)
extension SwiftUICore.View {
  nonisolated public func _clockHandRotationEffect(_ period: WidgetKit._ClockHandRotationEffect.Period, in timeZone: Foundation.TimeZone, anchor: SwiftUICore.UnitPoint = .center) -> some SwiftUICore.View
}
@available(macOS 14.0, *)
public enum WidgetBackgroundStyle {
  case opaque
  case blur
  case transparent
}
@available(macOS 14.0, *)
extension SwiftUI.WidgetConfiguration {
  @_Concurrency.MainActor @preconcurrency public func backgroundStyle(_ style: WidgetKit.WidgetBackgroundStyle) -> some SwiftUI.WidgetConfiguration
}
S
done
