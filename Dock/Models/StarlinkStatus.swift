import Foundation

/// Lo que dice la antena de sí misma. Lo que falta es porque no lo ha dicho.
struct StarlinkStatus: Codable, Hashable, Sendable {
    /// Código del modelo: `rev4_panda_prod2`.
    var hardware: String?
    /// Versión de su software: `2026.07.06.mr81950`.
    var software: String?
    /// Segundos que lleva encendida.
    var uptime: Int?
    /// Por qué no da internet ahora mismo, si no lo da.
    var outage: StarlinkOutage?
    /// Código del motivo por el que Starlink le ha cortado el servicio, si lo ha hecho.
    var suspension: Int?
    /// Milisegundos que tarda internet en contestar.
    var latency: Double?
    /// Parte de los datos que se pierde por el camino, de 0 a 1.
    var loss: Double?
    /// Lo que se está bajando y subiendo ahora, en bits por segundo.
    var download: Double?
    var upload: Double?
    /// Parte del cielo que le tapa algo, de 0 a 1.
    var obstruction: Double?
    var signal: Signal?
    /// Satélites GPS que ve.
    var satellites: Int?
    /// Velocidad del cable que va al router, en Mb/s.
    var cableSpeed: Int?
    /// Hacia dónde mira, en grados desde el norte.
    var heading: Double?
    /// Grados que se desvía de donde debería mirar.
    var misalignment: Double?
    var update: Update?
    var snowMelt: SnowMelt?
    /// Starlink le está limitando la velocidad.
    var isThrottled: Bool?
    var alerts: [StarlinkAlert] = []

    enum Signal: String, Codable, Sendable {
        case good
        case weak
        case missing
    }

    enum SnowMelt: Int, Codable, Sendable {
        case automatic
        case alwaysOn
        case off
    }

    struct Update: Codable, Hashable, Sendable {
        enum Phase: Int, Codable, Sendable {
            case unknown, idle, fetching, preCheck, writing, postCheck, rebootRequired, disabled, faulted
        }

        var phase: Phase
        /// De 0 a 1, mientras se descarga o se instala.
        var progress: Double?
        /// Hora del día a la que se reinicia para estrenarla.
        var rebootHour: Int?
    }
}

extension StarlinkStatus {
    /// Respuesta de la antena a «¿cómo estás?». Los números son los de su protocolo.
    init(_ answer: ProtobufMessage) {
        let device = answer.message(1)
        hardware = device?.text(2)
        software = device?.text(3)
        uptime = answer.message(2)?.integer(1)
        outage = answer.message(1014).map { StarlinkOutage($0, startsAt: 2, since: StarlinkOutage.gpsEpoch) }
        // El 1 es que todo está en orden.
        suspension = answer.integer(1024).flatMap { $0 > 1 ? $0 : nil }
        latency = answer.decimal(1009).flatMap { $0 > 0 ? $0 : nil }
        loss = answer.decimal(1003) ?? 0
        download = answer.decimal(1007) ?? 0
        upload = answer.decimal(1008) ?? 0
        obstruction = answer.message(1004)?.decimal(1) ?? 0
        signal = if !answer.flag(1018) { .missing } else if answer.flag(1022) { .weak } else { .good }
        satellites = answer.message(1015)?.integer(2)
        cableSpeed = answer.integer(1016)

        let alignment = answer.message(1027)
        heading = alignment?.decimal(4) ?? answer.decimal(1011)
        misalignment = alignment.flatMap { alignment in
            // Una antena que no necesita apuntar no dice adónde debería mirar.
            guard let azimuth = alignment.decimal(8), let elevation = alignment.decimal(9) else { return nil }
            return Self.angle(
                from: (alignment.decimal(4) ?? 0, alignment.decimal(5) ?? 0), to: (azimuth, elevation)
            )
        }

        let config = answer.message(2000)
        let progress = answer.message(1026)?.decimal(2)
        update = Update(
            phase: answer.integer(1021).flatMap(Update.Phase.init) ?? .unknown,
            progress: progress.flatMap { $0 > 0 && $0 < 1 ? $0 : nil },
            rebootHour: config?.integer(9)
        )
        snowMelt = config.map { SnowMelt(rawValue: $0.integer(1) ?? 0) ?? .automatic }
        // 0 y 1: no se sabe y sin límite.
        isThrottled = [1044, 1045].contains { (answer.integer($0) ?? 0) > 1 }
        let raised = answer.message(1005)
        alerts = StarlinkAlert.allCases.filter { raised?.flag($0.rawValue) == true }
    }

    /// Router principal de los que cuelgan de la antena: los demás solo repiten su wifi.
    static func router(in answer: ProtobufMessage) -> String? {
        let main = answer.messages(1050).first { $0.message(2)?.integer(1) == 1 }
        return main?.text(1) ?? answer.texts(1040).first
    }

    /// Ángulo entre dos direcciones del cielo, en grados.
    static func angle(
        from first: (azimuth: Double, elevation: Double), to second: (azimuth: Double, elevation: Double)
    ) -> Double {
        let radians = Double.pi / 180
        let turn = cos((first.azimuth - second.azimuth) * radians)
        let (start, end) = (first.elevation * radians, second.elevation * radians)
        return acos(min(1, max(-1, sin(start) * sin(end) + cos(start) * cos(end) * turn))) / radians
    }

    /// Por qué le han cortado el servicio, en palabras.
    var suspensionMessage: String? {
        switch suspension {
        case nil: nil
        case 2: "Esta antena no tiene ninguna cuenta activa."
        case 3, 10: "Está demasiado lejos de la dirección de tu plan."
        case 4: "Tu plan no sirve en el mar."
        case 6, 16: "Starlink no da servicio donde está."
        case 7: "Se han acabado los datos de tu plan."
        case 11: "Todavía no sabe dónde está. Espera unos minutos con el cielo despejado."
        case 12: "Tu cuenta de Starlink está suspendida. Revisa el pago."
        case 13: "Su software es demasiado antiguo. Déjala enchufada para que se actualice."
        case 14: "Se está moviendo demasiado rápido para tu plan."
        case .some(let code): "Starlink le ha cortado el servicio (código \(code))."
        }
    }
}
