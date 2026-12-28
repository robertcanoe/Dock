import Foundation

/// Antena ficticia del modo demo, en un jardín con un árbol al oeste.
extension DemoData {
    static func starlink(now: Date = .now) -> Device {
        let dish = StarlinkState(
            dishID: "demo-antena", routerID: "demo-router", route: .local, status: starlinkStatus(), lastSeen: now,
            hasMesh: true
        )
        return Device(id: id(9), type: .starlink, name: "Starlink", modelName: dish.model.title, starlink: dish)
    }

    /// `step` mueve un poco los números, para que se note que la conexión está viva.
    static func starlinkStatus(step: Int = 0) -> StarlinkStatus {
        let last = starlinkSample(age: 0, step: step)
        var status = StarlinkStatus()
        status.hardware = "mini1_panda_prod1"
        status.software = "2026.12.09.mr90210"
        status.uptime = 9 * 86_400 + 4 * 3600
        status.latency = last.latency
        status.loss = 0
        status.download = last.download
        status.upload = last.upload
        status.obstruction = 0.004
        status.signal = .good
        status.satellites = 17
        status.cableSpeed = 1000
        status.heading = 8
        status.misalignment = 1.2
        status.update = StarlinkStatus.Update(phase: .idle, rebootHour: 3)
        status.snowMelt = .automatic
        status.isThrottled = false
        return status
    }

    /// Un cuarto de hora: alguien ve una película, a mitad empieza una descarga y hay un corte de tres segundos.
    static func starlinkHistory(now: Date = .now, step: Int = 0) -> StarlinkHistory {
        let samples = (0..<900).reversed().map { age in
            let sample = starlinkSample(age: age, step: step)
            return 418...420 ~= age ? StarlinkHistory.Sample(age: age, loss: 1, power: sample.power) : sample
        }
        let outages = [(StarlinkOutage.Cause.obstructed, 7.0, 3.0), (.noInternet, 95, 1.2), (.noSatellites, 310, 14)]
        return StarlinkHistory(
            samples: samples,
            outages: outages.map { cause, minutesAgo, duration in
                StarlinkOutage(cause: cause, start: now.addingTimeInterval(-minutesAgo * 60), duration: duration)
            },
            outagesSince: now.addingTimeInterval(-12 * 3600)
        )
    }

    private static func starlinkSample(age: Int, step: Int) -> StarlinkHistory.Sample {
        // Suma de ondas: parece ruido, pero sale siempre igual.
        func noise(_ speed: Double) -> Double {
            let angle = Double(step - age) * speed
            return (sin(angle) + sin(angle * 2.7 + 1) + sin(angle * 0.31)) / 3
        }
        let streaming = 26 + 16 * noise(0.19)
        let download = (170...520).contains(age) ? 148 + 34 * noise(0.11) : 0
        return StarlinkHistory.Sample(
            age: age, latency: 27 + 5 * noise(0.23), loss: 0, download: (streaming + download) * 1e6,
            upload: (3.4 + 2.1 * noise(0.17) + download * 0.03) * 1e6, power: 24 + 4 * noise(0.13) + download * 0.04
        )
    }

    static func starlinkSkyMap() -> StarlinkSkyMap {
        let size = 123
        let centre = Double(size - 1) / 2
        let cells = (0..<size * size).map { index -> Float in
            let (row, column) = (Double(index / size), Double(index % size))
            let (east, north) = ((column - centre) / centre, (centre - row) / centre)
            func distance(toEast otherEast: Double, north otherNorth: Double) -> Double {
                let (width, height) = (east - otherEast, north - otherNorth)
                return (width * width + height * height).squareRoot()
            }
            // Las pasadas de los satélites van dejando huecos sin mirar cerca del borde.
            let edge = 0.86 + 0.09 * sin(east * 19) * cos(north * 13)
            guard distance(toEast: 0, north: 0) < edge else { return -1 }
            return Float(min(1, distance(toEast: -0.78, north: 0.12) / 0.24))
        }
        return StarlinkSkyMap(size: size, cells: cells)
    }

    /// El router que lleva dentro la Mini y otro que extiende su wifi al resto de la casa.
    static func starlinkWifi(step: Int = 0) -> StarlinkWifi {
        let film = starlinkSample(age: 0, step: step).download * 0.9
        let (main, mesh) = ("antena", "pasillo")
        func client(
            _ name: String, _ link: StarlinkLink, _ signal: Double?, _ router: String, down: Double = 0, up: Double = 0
        ) -> StarlinkClient {
            StarlinkClient(
                id: name, name: name, link: link, signal: signal, download: down, upload: up, router: router
            )
        }
        return StarlinkWifi(
            networks: [
                StarlinkNetwork(name: "Hogar", links: [.band2]), StarlinkNetwork(name: "Hogar rápido", links: [.band5])
            ],
            routers: [
                StarlinkRouter(id: main, name: "Router principal", isMain: true, address: main),
                StarlinkRouter(id: mesh, name: "Router mesh", isMain: false, address: mesh, link: .band5, signal: -54)
            ],
            clients: [
                client("Tele Salón", .band5, -48, mesh, down: film, up: 2e5),
                client("MacBook Pro de Ana", .band5, -55, mesh, down: 1.6e6, up: 4e5),
                client("iPhone de Ana", .band5, -51, mesh, down: 3e5, up: 1e5),
                client("PC Casa", .cable, nil, main, down: 1e5, up: 9e4),
                client("Aire Salón", .band2, -66, mesh), client("Conga", .band2, -58, mesh),
                client("iPad mini", .band5, -62, main), client("Luz Habitación", .band2, -70, main),
                client("Timbre Cancela", .band2, -79, main)
            ]
        )
    }

    static func starlinkPlan(now: Date = .now) -> StarlinkPlan {
        StarlinkPlan(
            name: "Residencial", usage: 412.6, allowance: nil, start: now.addingTimeInterval(-19 * 86_400),
            end: now.addingTimeInterval(11 * 86_400)
        )
    }
}
