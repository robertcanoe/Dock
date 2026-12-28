import Foundation

/// Pregunta a la antena y a su router: en casa, directamente, y desde fuera, a través de la cuenta.
///
/// Es la misma API que usa la app de Starlink, pero Starlink no la documenta. Los números salen de la descripción que
/// dan los propios aparatos, recogida en starlink-grpc-tools (https://github.com/sparky8512/starlink-grpc-tools).
struct StarlinkService: StarlinkServing {
    private let http: any HTTPClient
    private let account: StarlinkAccountService

    init(http: any HTTPClient, secrets: any SecretStoring) {
        self.http = http
        account = StarlinkAccountService(http: http, secrets: secrets)
    }

    func reading(of dish: StarlinkState?, via route: StarlinkRoute) async throws -> StarlinkReading {
        switch route {
        case .local:
            let answer = try await askAtHome(.status)
            guard let id = answer.message(1)?.text(1) else { throw ServiceError.unexpectedFormat }
            // En otra casa con Starlink contesta la antena de allí.
            guard dish == nil || dish?.dishID == id else { throw StarlinkError.notAtHome }
            return Self.reading(id, answer, via: .local)
        case .remote:
            let known: String? = if let dish { dish.dishID } else { try await account.dishes().first?.dishID }
            guard let id = known else { throw StarlinkError.noDishes }
            do {
                return Self.reading(id, try await account.ask(.status, to: id), via: .remote)
            } catch let refusal as GRPCError {
                return try await lastReport(of: id, after: refusal)
            }
        }
    }

    private static func reading(_ id: String, _ answer: ProtobufMessage, via route: StarlinkRoute) -> StarlinkReading {
        StarlinkReading(
            dishID: id, routerID: StarlinkStatus.router(in: answer), route: route, status: StarlinkStatus(answer)
        )
    }

    /// Cuando no se puede hablar con la antena desde fuera, lo último que ha contado a Starlink dice si sigue
    /// conectada: manda un parte cada dos minutos, más o menos.
    private func lastReport(of id: String, after refusal: GRPCError) async throws -> StarlinkReading {
        if let report = try? await account.lastReport(of: id) {
            guard report.date.timeIntervalSinceNow > -5 * 60 else {
                throw StarlinkError.disconnected(lastSeen: report.date)
            }
            return StarlinkReading(dishID: id, route: .remote, status: report.status)
        }
        throw Self.explained(refusal)
    }

    func history(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkHistory {
        StarlinkHistory(try await ask(.history, about: dish, via: route))
    }

    func skyMap(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkSkyMap {
        let answer = try await ask(.skyMap, about: dish, via: route)
        let isPortable = dish.model == .mini
        guard let map = StarlinkSkyMap(answer, heading: dish.status.heading, isPortable: isPortable) else {
            throw ServiceError.unexpectedFormat
        }
        return map
    }

    func wifi(of dish: StarlinkState, via route: StarlinkRoute) async throws -> StarlinkWifi {
        // Sin los nombres, la lista de aparatos sigue valiendo.
        switch route {
        case .local:
            async let clients = askAtHome(.clients)
            async let config = try? askAtHome(.wifi)
            return StarlinkWifi(clients: try await clients, config: await config)
        case .remote:
            let main = try await mainRouter(of: dish)
            return StarlinkWifi(clients: main.clients, config: try? await account.ask(.wifi, to: main.id))
        }
    }

    /// En un wifi mesh hay varios routers y solo el principal sabe lo que hay conectado a todos. En casa se le
    /// reconoce por su dirección; desde fuera hay que ir preguntando.
    private func mainRouter(of dish: StarlinkState) async throws -> (id: String, clients: ProtobufMessage) {
        var partial: (id: String, clients: ProtobufMessage)?
        var failure: any Error = StarlinkError.routerNotFound
        var asked: Set<String> = []
        let others = (try? await account.routers(of: dish.dishID)) ?? []
        for id in [dish.routerID].compactMap(\.self) + others where asked.insert(id).inserted {
            do {
                let clients = try await account.ask(.clients, to: id)
                // El principal sale en su propia lista, con el papel número 3.
                if clients.messages(1).contains(where: { $0.integer(14) == 3 }) { return (id, clients) }
                partial = partial ?? (id, clients)
            } catch is GRPCError {
                failure = StarlinkError.routerNotFound
            } catch {
                failure = error
            }
        }
        guard let partial else { throw failure }
        return partial
    }

    func signIn(with session: StarlinkSession) async throws { try await account.signIn(with: session) }
    func dishes() async throws -> [StarlinkListing] { try await account.dishes() }
    func plan(of dish: StarlinkState) async throws -> StarlinkPlan { try await account.plan(of: dish.dishID) }

    // MARK: - Preguntas

    private func ask(
        _ question: StarlinkQuestion, about dish: StarlinkState, via route: StarlinkRoute
    ) async throws -> ProtobufMessage {
        do {
            return try await route == .local ? askAtHome(question) : account.ask(question, to: dish.dishID)
        } catch let refusal as GRPCError {
            throw Self.explained(refusal)
        }
    }

    /// La antena tiene siempre la misma dirección, sea cual sea la red. La del router es la que trae de fábrica.
    private func askAtHome(_ question: StarlinkQuestion) async throws -> ProtobufMessage {
        let address = question.isForTheRouter ? "192.168.1.1:9001" : "192.168.100.1:9201"
        guard let url = URL(string: "http://\(address)/SpaceX.API.Device.Device/Handle") else {
            throw ServiceError.connectionFailed
        }
        var request = GRPCWeb.request(question.message(), to: url)
        request.isLocal = true
        let response: HTTPResponse
        do {
            response = try await http.response(to: request)
        } catch is ServiceError {
            throw question.isForTheRouter ? StarlinkError.routerNotFound : .notAtHome
        }
        return try question.answer(in: response)
    }

    private static func explained(_ refusal: GRPCError) -> StarlinkError {
        refusal.message == "DEVICE_NOT_CONNECTED"
            ? .disconnected(lastSeen: nil) : .refused(code: refusal.code, message: refusal.message)
    }
}
