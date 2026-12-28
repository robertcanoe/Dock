import Foundation
import Observation

/// Lo que la ficha de una antena enseña además de su estado. No se guarda: se pide mientras la ficha está abierta.
@MainActor
@Observable
final class StarlinkMonitor {
    private(set) var history: StarlinkHistory?
    private(set) var skyMap: StarlinkSkyMap?
    /// Aparatos conectados al wifi.
    private(set) var clients: [StarlinkClient]?
    /// Por qué no se sabe qué aparatos hay.
    private(set) var clientsIssue: String?
    private(set) var plan: StarlinkPlan?

    private enum Item: CaseIterable {
        case history
        case skyMap
        case clients
        case plan

        /// Cada cuántos segundos se pide. En casa contesta al momento; desde fuera se pregunta mucho menos.
        func pace(via route: StarlinkRoute) -> TimeInterval {
            switch self {
            case .history: route == .local ? 5 : 30
            case .clients: route == .local ? 10 : 60
            case .skyMap: route == .local ? 60 : 300
            case .plan: 600
            }
        }
    }

    @ObservationIgnored private var requests: [Item: Date] = [:]
    @ObservationIgnored private var route: StarlinkRoute?

    /// Sigue a la antena hasta que se cierra la ficha.
    func follow(_ id: Device.ID, in model: DevicesViewModel) async {
        while !Task.isCancelled {
            // En su propia tarea: al cerrar la ficha, lo que esté en camino termina en vez de contar como un fallo.
            await Task { await update(id, in: model) }.value
            try? await Task.sleep(for: .seconds(model.device(id)?.starlink?.route == .local ? 2 : 15))
        }
    }

    /// Una vuelta: el estado y, de lo demás, lo que ya toque.
    func update(_ id: Device.ID, in model: DevicesViewModel, now: Date = .now) async {
        await model.pollStarlink(id)
        guard let dish = model.device(id)?.starlink, let route = dish.route, !dish.isLost else { return }
        // Por la otra vía puede contestar lo que antes no contestaba.
        if route != self.route { requests = [:] }
        self.route = route

        let due = Item.allCases.filter { item in
            guard item != .plan || model.starlinkAccount != nil else { return false }
            return requests[item].map { now.timeIntervalSince($0) >= item.pace(via: route) } ?? true
        }
        for item in due { requests[item] = now }
        await withTaskGroup(of: Void.self) { group in
            for item in due { group.addTask { await self.load(item, of: dish, via: route, from: model.starlink) } }
        }
    }

    /// Si algo falla, se queda lo que ya se veía.
    private func load(
        _ item: Item, of dish: StarlinkState, via route: StarlinkRoute, from service: any StarlinkServing
    ) async {
        switch item {
        case .history: history = (try? await service.history(of: dish, via: route)) ?? history
        case .skyMap: skyMap = (try? await service.skyMap(of: dish, via: route)) ?? skyMap
        case .plan: plan = (try? await service.plan(of: dish)) ?? plan
        case .clients:
            do {
                clients = try await service.clients(of: dish, via: route)
                clientsIssue = nil
            } catch {
                clientsIssue = error.localizedDescription
            }
        }
    }
}
