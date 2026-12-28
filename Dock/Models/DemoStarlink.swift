import Foundation

/// Antena ficticia del modo demo, en un jardín con un árbol al oeste.
extension DemoData {
    static func starlink(now: Date = .now) -> Device {
        let dish = StarlinkState(
            dishID: "demo-antena", routerID: "demo-router", route: .local, status: starlinkStatus(), lastSeen: now
        )
        return Device(id: id(9), type: .starlink, name: "Starlink", modelName: dish.model.title, starlink: dish)
    }

    /// `step` mueve un poco los números, para que se note que la conexión está viva.
    static func starlinkStatus(step: Int = 0) -> StarlinkStatus {
        let last = starlinkSample(age: 0, step: step)
        var status = StarlinkStatus()
        status.hardware = "rev4_panda_prod2"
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
            upload: (3.4 + 2.1 * noise(0.17) + download * 0.03) * 1e6, power: 58 + 7 * noise(0.13) + download * 0.06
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

    static func starlinkClients(step: Int = 0) -> [StarlinkClient] {
        let film = starlinkSample(age: 0, step: step).download * 0.9
        return [
            StarlinkClient(id: "1", name: "Tele Salón", link: .band5, signal: -48, download: film, upload: 2e5),
            StarlinkClient(id: "2", name: "MacBook Pro de Ana", link: .band5, signal: -55, download: 1.6e6, upload: 4e5),
            StarlinkClient(id: "3", name: "iPhone de Ana", link: .band5, signal: -51, download: 3e5, upload: 1e5),
            StarlinkClient(id: "4", name: "PC Casa", link: .cable, download: 1e5, upload: 9e4),
            StarlinkClient(id: "5", name: "iPad mini", link: .band5, signal: -62),
            StarlinkClient(id: "6", name: "Conga", link: .band2, signal: -58),
            StarlinkClient(id: "7", name: "Aire Salón", link: .band2, signal: -66),
            StarlinkClient(id: "8", name: "Timbre Cancela", link: .band2, signal: -79)
        ]
    }

    static func starlinkPlan(now: Date = .now) -> StarlinkPlan {
        StarlinkPlan(
            name: "Residencial", usage: 412.6, allowance: nil, start: now.addingTimeInterval(-19 * 86_400),
            end: now.addingTimeInterval(11 * 86_400)
        )
    }
}
