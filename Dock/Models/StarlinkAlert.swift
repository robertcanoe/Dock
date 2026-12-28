import Foundation

/// Aviso de la antena. El número es el que tiene en su protocolo.
enum StarlinkAlert: Int, Codable, CaseIterable, Sendable {
    case motorsStuck = 1
    case overheated = 2
    case hot = 3
    case unexpectedLocation = 4
    case crookedMast = 5
    case slowCable = 6
    case roaming = 7
    case installPending = 8
    case heating = 9
    case hotPowerSupply = 10
    case sleeping = 11
    case weakMotors = 16
    case weakSignal = 17
    case cableAt100 = 18
    case mapReset = 19
    case waterInDish = 20
    case waterInRouter = 21
    case slowPowerSupplyPort = 22
    case noCable = 23

    enum Level: Sendable {
        /// Algo va mal y hay que mirarlo.
        case fault
        /// Funciona, pero peor de lo que debería.
        case warning
        /// Solo es para saberlo.
        case note
    }

    var level: Level {
        switch self {
        case .motorsStuck, .overheated, .waterInDish, .waterInRouter, .noCable: .fault
        case .hot, .unexpectedLocation, .crookedMast, .slowCable, .hotPowerSupply, .weakMotors, .weakSignal,
             .cableAt100, .slowPowerSupplyPort: .warning
        case .roaming, .installPending, .heating, .sleeping, .mapReset: .note
        }
    }

    var message: String {
        switch self {
        case .motorsStuck: "Los motores están atascados y no puede apuntar. Mira si algo la bloquea."
        case .overheated: "Se ha apagado para enfriarse. Volverá sola."
        case .hot: "Está muy caliente y va más despacio para enfriarse."
        case .unexpectedLocation: "No está en la dirección de tu plan."
        case .crookedMast: "El mástil está torcido. Ponlo derecho."
        case .slowCable: "El cable entre la antena y el router va lento. Revisa los dos extremos."
        case .roaming: "Está funcionando lejos de su dirección habitual."
        case .installPending: "Tiene una actualización preparada. Se instala sola."
        case .heating: "Se está calentando para derretir la nieve o el hielo."
        case .hotPowerSupply: "La fuente de alimentación está muy caliente. Ponla donde le dé el aire."
        case .sleeping: "Está ahorrando energía."
        case .weakMotors: "Los motores tienen poca fuerza."
        case .weakSignal: "Recibe menos señal de la que debería. Suele ser por lluvia o nieve y se pasa sola."
        case .cableAt100: "El cable solo da 100 Mb/s. Revisa que esté bien conectado o cámbialo."
        case .mapReset: "Está volviendo a mirar qué le tapa el cielo."
        case .waterInDish: "Ha entrado agua en la antena."
        case .waterInRouter: "Ha entrado agua en el router."
        case .slowPowerSupplyPort: "El puerto de la fuente de alimentación que va al router va lento."
        case .noCable: "No hay conexión por cable entre la antena y el router."
        }
    }
}
