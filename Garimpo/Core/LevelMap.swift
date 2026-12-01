import Foundation

/// Shape of a pre-dug tunnel cell in a map file. Neighbouring tunnel cells are connected only
/// when both accept the connection axis, so parallel corridors can sit side by side.
enum TunnelShape: Equatable {
    case horizontal, vertical, junction

    func connects(_ direction: Direction) -> Bool {
        switch self {
        case .horizontal: return direction.isHorizontal
        case .vertical: return !direction.isHorizontal
        case .junction: return true
        }
    }
}

/// A validated, hand-made level layout.
struct LevelMap: Equatable {
    var name: String
    var palette: Int
    var tunnels: [GridPoint: TunnelShape]
    var emeralds: Set<GridPoint>
    /// Bag positions in reading order.
    var bags: [GridPoint]
    var playerStart: GridPoint
    /// Monster entry points in reading order.
    var spawnPoints: [GridPoint]
    var cherrySpot: GridPoint

    func makeTerrain() -> TerrainGrid {
        var terrain = TerrainGrid()
        for p in GridSpec.allPoints where tunnels[p] != nil {
            terrain.dig(p)
        }
        for p in GridSpec.allPoints {
            guard let shape = tunnels[p] else { continue }
            for d in [Direction.right, .down] {
                let q = p.moved(d)
                if let other = tunnels[q], shape.connects(d), other.connects(d.opposite) {
                    terrain.openPassage(from: p, d)
                }
            }
        }
        return terrain
    }
}

struct MapLoadError: Error, Equatable, CustomStringConvertible {
    var source: String
    var line: Int?
    var message: String

    var description: String {
        if let line { return "\(source):\(line): \(message)" }
        return "\(source): \(message)"
    }
}

/// Parses the plain-text map format. See README ("Formato dos mapas") for the full description.
///
/// ```
/// # comentário
/// name: Nome da mina
/// palette: 0
/// map:
/// .............+-----M     ← exatamente 20 colunas
/// ...                      ← exatamente 11 linhas
/// ```
enum MapParser {
    /// Legend of the grid symbols.
    static let legend: [(symbol: Character, meaning: String)] = [
        (".", "terra"),
        ("E", "esmeralda (dentro da terra)"),
        ("B", "saco de ouro (dentro da terra, precisa de apoio)"),
        ("-", "túnel horizontal"),
        ("|", "túnel vertical"),
        ("+", "túnel de cruzamento (todas as direções)"),
        ("P", "início do jogador (cruzamento)"),
        ("M", "entrada de monstros (cruzamento)"),
        ("C", "local das cerejas (cruzamento, opcional; padrão = primeira entrada M)"),
    ]

    static let maxSpawnPoints = 4
    static let minSpawnDistance = 4

    static func parse(_ text: String, source: String = "map") throws -> LevelMap {
        var name: String?
        var palette = 0
        var gridLines: [(number: Int, text: String)] = []
        var inGrid = false

        let lines = text.components(separatedBy: "\n")
        for (offset, raw) in lines.enumerated() {
            let number = offset + 1
            var line = raw
            if line.hasSuffix("\r") { line.removeLast() }

            if inGrid {
                let trimmedRight = String(line.reversed().drop(while: { $0 == " " || $0 == "\t" }).reversed())
                if trimmedRight.isEmpty || trimmedRight.hasPrefix("#") {
                    if gridLines.count == GridSpec.rows || gridLines.isEmpty { continue }
                    throw MapLoadError(source: source, line: number, message: "linha vazia ou comentário dentro da grade")
                }
                if gridLines.count >= GridSpec.rows {
                    throw MapLoadError(source: source, line: number, message: "a grade tem mais de \(GridSpec.rows) linhas")
                }
                gridLines.append((number, trimmedRight))
                continue
            }

            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            guard let colon = trimmed.firstIndex(of: ":") else {
                throw MapLoadError(source: source, line: number, message: "linha não reconhecida: \"\(trimmed)\"")
            }
            let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            switch key {
            case "name", "nome":
                guard !value.isEmpty else {
                    throw MapLoadError(source: source, line: number, message: "nome vazio")
                }
                name = value
            case "palette", "paleta":
                guard let v = Int(value), (0...3).contains(v) else {
                    throw MapLoadError(source: source, line: number, message: "paleta deve ser um número de 0 a 3")
                }
                palette = v
            case "map", "mapa":
                guard value.isEmpty else {
                    throw MapLoadError(source: source, line: number, message: "a grade começa na linha seguinte a \"map:\"")
                }
                inGrid = true
            default:
                throw MapLoadError(source: source, line: number, message: "chave desconhecida \"\(key)\"")
            }
        }

        guard inGrid else {
            throw MapLoadError(source: source, line: nil, message: "seção \"map:\" ausente")
        }
        guard gridLines.count == GridSpec.rows else {
            throw MapLoadError(source: source, line: nil,
                               message: "a grade precisa de \(GridSpec.rows) linhas (encontradas \(gridLines.count))")
        }

        var tunnels: [GridPoint: TunnelShape] = [:]
        var emeralds: Set<GridPoint> = []
        var bags: [GridPoint] = []
        var players: [GridPoint] = []
        var spawns: [GridPoint] = []
        var cherries: [GridPoint] = []

        for (row, entry) in gridLines.enumerated() {
            let chars = Array(entry.text)
            guard chars.count == GridSpec.cols else {
                throw MapLoadError(source: source, line: entry.number,
                                   message: "a linha precisa de \(GridSpec.cols) colunas (encontradas \(chars.count))")
            }
            for (col, ch) in chars.enumerated() {
                let p = GridPoint(col, row)
                switch ch {
                case ".": break
                case "E": emeralds.insert(p)
                case "B": bags.append(p)
                case "-": tunnels[p] = .horizontal
                case "|": tunnels[p] = .vertical
                case "+": tunnels[p] = .junction
                case "P": tunnels[p] = .junction; players.append(p)
                case "M": tunnels[p] = .junction; spawns.append(p)
                case "C": tunnels[p] = .junction; cherries.append(p)
                default:
                    throw MapLoadError(source: source, line: entry.number,
                                       message: "símbolo desconhecido '\(ch)' na coluna \(col + 1)")
                }
            }
        }

        guard players.count == 1, let start = players.first else {
            throw MapLoadError(source: source, line: nil, message: "o mapa precisa de exatamente um 'P' (encontrados \(players.count))")
        }
        guard (1...maxSpawnPoints).contains(spawns.count) else {
            throw MapLoadError(source: source, line: nil,
                               message: "o mapa precisa de 1 a \(maxSpawnPoints) entradas 'M' (encontradas \(spawns.count))")
        }
        guard cherries.count <= 1 else {
            throw MapLoadError(source: source, line: nil, message: "no máximo um 'C' por mapa")
        }
        guard !emeralds.isEmpty else {
            throw MapLoadError(source: source, line: nil, message: "o mapa precisa de pelo menos uma esmeralda 'E'")
        }
        for bag in bags {
            let below = bag.moved(.down)
            if GridSpec.contains(below), tunnels[below] != nil {
                throw MapLoadError(source: source, line: gridLines[bag.row].number,
                                   message: "saco na coluna \(bag.col + 1) sem apoio: a célula abaixo é túnel")
            }
        }
        for spawn in spawns where spawn.manhattan(to: start) < minSpawnDistance {
            throw MapLoadError(source: source, line: gridLines[spawn.row].number,
                               message: "entrada de monstros na coluna \(spawn.col + 1) muito perto do início do jogador")
        }

        let map = LevelMap(name: name ?? source,
                           palette: palette,
                           tunnels: tunnels,
                           emeralds: emeralds,
                           bags: bags,
                           playerStart: start,
                           spawnPoints: spawns,
                           cherrySpot: cherries.first ?? spawns[0])

        let terrain = map.makeTerrain()
        for spawn in spawns where terrain.openDirections(from: spawn).isEmpty {
            throw MapLoadError(source: source, line: gridLines[spawn.row].number,
                               message: "entrada de monstros na coluna \(spawn.col + 1) não se conecta a nenhum túnel")
        }
        return map
    }
}

/// Loads every `*.txt` map in a directory, in file name order.
enum MapLibrary {
    static let directoryName = "Maps"

    static func bundledDirectory(in bundle: Bundle) -> URL? {
        bundle.url(forResource: directoryName, withExtension: nil)
    }

    static func loadMaps(from directory: URL) -> (maps: [LevelMap], errors: [MapLoadError]) {
        let files: [URL]
        do {
            files = try FileManager.default
                .contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension.lowercased() == "txt" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            return ([], [MapLoadError(source: directory.lastPathComponent, line: nil,
                                      message: "não foi possível listar os mapas: \(error.localizedDescription)")])
        }
        var maps: [LevelMap] = []
        var errors: [MapLoadError] = []
        for file in files {
            do {
                let text = try String(contentsOf: file, encoding: .utf8)
                maps.append(try MapParser.parse(text, source: file.lastPathComponent))
            } catch let error as MapLoadError {
                errors.append(error)
            } catch {
                errors.append(MapLoadError(source: file.lastPathComponent, line: nil, message: error.localizedDescription))
            }
        }
        return (maps, errors)
    }
}
