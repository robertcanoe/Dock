import SwiftUI

extension View {
    /// Deja cambiar de sitio los dispositivos de una cuadrícula o de una lista, como los iconos de la pantalla de inicio:
    /// se mantiene pulsada una tarjeta, se levanta, va con el dedo y las demás le hacen hueco.
    ///
    /// - Parameters:
    ///   - devices: los que se ven, en orden. Con un filtro puesto no están todos.
    ///   - card: cómo se dibuja la que se levanta. Las de la cuadrícula llevan `reorderable(_:among:with:)`.
    func reorderingArea(
        _ devices: [Device], with reordering: DeviceReordering, @ViewBuilder card: @escaping (Device) -> some View
    ) -> some View {
        modifier(ReorderingArea(devices: devices, reordering: reordering, card: card))
    }

    func reorderable(_ device: Device, among devices: [Device], with reordering: DeviceReordering) -> some View {
        modifier(Reorderable(device: device, devices: devices, reordering: reordering))
    }

    /// Un sitio de la tarjeta que tiene sus propios toques, como su menú: desde él no se levanta.
    func keepsItsTouches() -> some View {
        anchorPreference(key: CardAnchors.self, value: .bounds) { CardAnchors.Value(menus: [$0]) }
    }
}

/// Dónde está cada tarjeta y cada menú.
private struct CardAnchors: PreferenceKey {
    struct Value {
        var cards: [Device.ID: Anchor<CGRect>] = [:]
        var menus: [Anchor<CGRect>] = []
    }

    static var defaultValue: Value { Value() }

    static func reduce(value: inout Value, nextValue: () -> Value) {
        let next = nextValue()
        value.cards.merge(next.cards) { _, new in new }
        value.menus += next.menus
    }
}

private struct Reorderable: ViewModifier {
    let device: Device
    let devices: [Device]
    let reordering: DeviceReordering

    @Environment(DevicesViewModel.self) private var model

    func body(content: Content) -> some View {
        content
            // Mientras la lleva el dedo, aquí queda su hueco.
            .opacity(reordering.dragged == device.id ? 0 : 1)
            .transformAnchorPreference(key: CardAnchors.self, value: .bounds) { $0.cards[device.id] = $1 }
            // VoiceOver no arrastra: mueve el dispositivo de uno en uno.
            .accessibilityActions {
                if let previous = neighbor(-1) { Button("Mover antes") { move(to: previous) } }
                if let next = neighbor(1) { Button("Mover después") { move(to: next) } }
            }
    }

    private func move(to target: Device.ID) {
        withAnimation(.snappy) { model.move(device.id, to: target) }
    }

    private func neighbor(_ offset: Int) -> Device.ID? {
        guard let index = devices.firstIndex(where: { $0.id == device.id }) else { return nil }
        return devices.indices.contains(index + offset) ? devices[index + offset].id : nil
    }
}

private struct ReorderingArea<Card: View>: ViewModifier {
    let devices: [Device]
    let reordering: DeviceReordering
    let card: (Device) -> Card

    @Environment(DevicesViewModel.self) private var model

    func body(content: Content) -> some View {
        content
            .overlayPreferenceValue(CardAnchors.self) { anchors in
                GeometryReader { proxy in
                    ReorderingGesture(
                        order: devices.map(\.id),
                        frames: anchors.cards.mapValues { proxy[$0] },
                        menus: anchors.menus.map { proxy[$0].insetBy(dx: -14, dy: -18) },
                        reordering: reordering
                    ) { id, target in
                        withAnimation(.snappy) { model.move(id, to: target) }
                    }
                    if let device = devices.first(where: { $0.id == reordering.dragged }) {
                        LiftedCard(reordering: reordering) { card(device) }
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .sensoryFeedback(.impact, trigger: reordering.dragged) { _, lifted in lifted != nil }
            .sensoryFeedback(.selection, trigger: devices.map(\.id)) { _, _ in reordering.dragged != nil }
    }
}

/// La tarjeta que va con el dedo, por encima de las demás.
private struct LiftedCard<Card: View>: View {
    let reordering: DeviceReordering
    @ViewBuilder let card: Card

    @State private var hasAppeared = false

    private var isRaised: Bool { hasAppeared && !reordering.isLanding }

    var body: some View {
        card
            .frame(width: reordering.size.width, height: reordering.size.height)
            .scaleEffect(isRaised ? 1.06 : 1)
            .shadow(color: .black.opacity(isRaised ? 0.25 : 0), radius: 18, y: 10)
            .position(reordering.position)
            .onAppear { withAnimation(.snappy(duration: 0.25)) { hasAppeared = true } }
    }
}

// MARK: - Gesto

private struct ReorderingGesture: UIViewRepresentable {
    let order: [Device.ID]
    let frames: [Device.ID: CGRect]
    let menus: [CGRect]
    let reordering: DeviceReordering
    /// Pone la tarjeta levantada en el sitio de otra.
    let move: (_ id: Device.ID, _ target: Device.ID) -> Void

    func makeUIView(context: Context) -> ReorderingProbe { ReorderingProbe() }

    func updateUIView(_ probe: ReorderingProbe, context: Context) {
        probe.area = self
        probe.attach()
    }
}

/// Vista invisible del tamaño de la cuadrícula. Pone el gesto en la página, que es la que distingue una pulsación larga de
/// un deslizamiento, y la hace correr cuando la tarjeta se acerca a un borde.
private final class ReorderingProbe: UIView, UIGestureRecognizerDelegate {
    var area: ReorderingGesture?

    private weak var page: UIScrollView?
    private var clock: CADisplayLink?
    private lazy var press: UILongPressGestureRecognizer = {
        let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed))
        press.minimumPressDuration = 0.35
        press.delegate = self
        return press
    }()

    override func didMoveToWindow() {
        super.didMoveToWindow()
        attach()
    }

    /// Se engancha a la página que la contiene, o se suelta si ya no está en ninguna.
    func attach() {
        let ancestors = sequence(first: self as UIView) { $0.superview }
        let current = window == nil ? nil : ancestors.lazy.compactMap { $0 as? UIScrollView }.first
        guard current !== page else { return }
        drop()
        page?.removeGestureRecognizer(press)
        current?.addGestureRecognizer(press)
        page = current
    }

    @objc private func pressed() {
        switch press.state {
        case .began: lift()
        case .changed: drag()
        case .ended, .cancelled, .failed: drop()
        default: break
        }
    }

    private func lift() {
        let point = press.location(in: self)
        guard let area, let (id, frame) = area.frames.first(where: { $0.value.contains(point) }) else { return }
        area.reordering.lift(id, from: frame, at: point)
        page?.panGestureRecognizer.isEnabled = false
        clock = CADisplayLink(target: self, selector: #selector(tick))
        clock?.add(to: .main, forMode: .common)
    }

    private func drag() {
        guard clock != nil, let area, let id = area.reordering.dragged else { return }
        area.reordering.drag(to: press.location(in: self))
        if let target = area.reordering.neighbor(in: area.order, frames: area.frames) { area.move(id, target) }
    }

    private func drop() {
        // Solo si la ha levantado esta vista.
        guard clock != nil else { return }
        clock?.invalidate()
        clock = nil
        page?.panGestureRecognizer.isEnabled = true
        guard let area, let id = area.reordering.dragged else { return }
        let reordering = area.reordering
        withAnimation(.snappy(duration: 0.25)) { reordering.land(in: area.frames[id]) }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            reordering.finish()
        }
    }

    /// Con la tarjeta cerca de un borde, la página corre sola y la tarjeta se queda bajo el dedo.
    @objc private func tick(_ clock: CADisplayLink) {
        guard let page else { return }
        let visible = page.bounds.inset(by: page.adjustedContentInset)
        let speed = DeviceReordering.scrollSpeed(at: press.location(in: page).y, top: visible.minY, bottom: visible.maxY)
        let top = -page.adjustedContentInset.top
        let bottom = max(top, page.contentSize.height + page.adjustedContentInset.bottom - page.bounds.height)
        let step = speed * CGFloat(clock.targetTimestamp - clock.timestamp)
        let offset = min(max(page.contentOffset.y + step, top), bottom)
        guard speed != 0, offset != page.contentOffset.y else { return }
        page.contentOffset.y = offset
        drag()
    }

    // MARK: Cuándo se levanta

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let area, area.reordering.dragged == nil, area.order.count > 1 else { return false }
        let point = touch.location(in: self)
        return area.frames.values.contains { $0.contains(point) } && !area.menus.contains { $0.contains(point) }
    }

    /// Los botones siguen el dedo por su cuenta, pero mover una tarjeta y deslizar la página no van a la vez.
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        !(other is UIPanGestureRecognizer)
    }
}
