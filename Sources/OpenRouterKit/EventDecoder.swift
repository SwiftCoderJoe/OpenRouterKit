import Foundation

/// Splits an SSE byte stream into complete data events, including the [DONE] marker.
struct EventDecoder {
    private var line = [UInt8]()
    private var data = Data()
    private var afterCR = false
    private let limit: Int

    init(limit: Int = 1 << 20) {
        self.limit = limit
    }

    mutating func consume(_ byte: UInt8) throws -> Data? {
        if byte == 10 && afterCR {
            afterCR = false
            return nil
        }
        afterCR = byte == 13
        guard afterCR || byte == 10 else {
            guard data.count + line.count < limit else { throw OpenRouterError.eventTooLarge }
            line.append(byte)
            return nil
        }

        guard !line.isEmpty else {
            guard !data.isEmpty else { return nil }
            let payload = data.dropLast() // Remove the final data-line separator.
            data = Data()
            return Data(payload)
        }

        defer { line.removeAll(keepingCapacity: true) }
        if line.starts(with: "data:".utf8) || line.elementsEqual("data".utf8) {
            var value = line.dropFirst(5)
            if value.first == 32 { value = value.dropFirst() }
            data.append(contentsOf: value)
            data.append(10)
        }
        return nil
    }
}
