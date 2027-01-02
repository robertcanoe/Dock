import SwiftUI

/// El mapa de la casa: se elige qué limpiar y se ve por dónde va el robot.
struct VacuumMapSection: View {
    private enum Target: String, CaseIterable, Identifiable {
        case rooms = "Habitación"
        case house = "Todo"

        var id: Self { self }
    }

    let deviceID: Device.ID
    let robot: VacuumState
    let monitor: VacuumMapMonitor

    @Environment(DevicesViewModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var target = Target.rooms

    var body: some View {
        DetailSection(title: "Mapa", systemImage: "map") {
            if let map = monitor.map {
                if robot.isCleaningUnderway { progress(on: map) } else { choice(on: map) }
            } else if let issue = monitor.issue {
                Text(issue)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                QuickActionButton(title: "Volver a pedirlo", systemImage: "arrow.clockwise", isBusy: monitor.isLoading) {
                    Task { await monitor.refresh(deviceID, in: model) }
                }
            } else {
                ProgressView("Pidiendo el mapa al robot…")
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, minHeight: 200)
            }
        }
        // Al empezar o terminar de limpiar se vuelve a pedir, y mientras limpia, cada pocos segundos.
        .task(id: robot.activity) { await monitor.follow(deviceID, in: model) }
    }

    @ViewBuilder
    private func progress(on map: VacuumMap) -> some View {
        let rooms = monitor.activeRooms.sorted()
        VacuumMapView(map: map, highlighted: monitor.activeRooms)
        Text("\(robot.activity == .paused ? "En pausa" : "Limpiando"): \(rooms.isEmpty ? "toda la casa" : monitor.names(of: rooms))")
            .font(.subheadline.weight(.medium))
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private func choice(on map: VacuumMap) -> some View {
        // Mientras no haya dividido el mapa en habitaciones, solo se puede limpiar todo.
        let isChoosing = target == .rooms && !map.rooms.isEmpty
        if !map.rooms.isEmpty {
            Picker("Qué limpiar", selection: $target.animation(.snappy)) {
                ForEach(Target.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        VacuumMapView(
            map: map, highlighted: isChoosing ? Set(monitor.selection) : [], onTap: isChoosing ? { monitor.toggle($0) } : nil
        )
        .sensoryFeedback(.selection, trigger: monitor.selection)
        if isChoosing, dynamicTypeSize.isAccessibilitySize { roomList(of: map) }
        cleanButton(isChoosing: isChoosing, map: map)
    }

    /// Con letra de accesibilidad, los nombres del mapa se quedan pequeños.
    private func roomList(of map: VacuumMap) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(map.rooms) { room in
                let isSelected = monitor.selection.contains(room.id)
                Button { monitor.toggle(room.id) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle").foregroundStyle(.tint)
                        Text(room.name).foregroundStyle(Color.primary)
                    }
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func cleanButton(isChoosing: Bool, map: VacuumMap) -> some View {
        let tasks = map.tasks(for: monitor.selection, with: robot)
        let title = if !isChoosing { "Limpiar toda la casa" } else if tasks.isEmpty { "Toca una habitación" }
            else if tasks.count == 1 { "Limpiar \(monitor.names(of: monitor.selection))" } else { "Limpiar \(tasks.count) habitaciones" }
        return Button {
            if isChoosing { monitor.cleanSelection(with: deviceID, in: model) } else { monitor.cleanAll(with: deviceID, in: model) }
        } label: {
            Label(title, systemImage: isChoosing && tasks.isEmpty ? "hand.tap.fill" : "play.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
        .disabled(!robot.allows(isChoosing ? .clean(tasks) : .start))
    }
}

#Preview {
    DeviceDetailSheet(deviceID: DemoData.vacuum().id).dockPreview()
}
