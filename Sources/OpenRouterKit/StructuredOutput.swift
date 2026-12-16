import Foundation
import FoundationModels

extension ChatRequest {
    /// Foundation Models encodes GenerationSchema as JSON Schema. Strict providers
    /// require an object root and represent optional properties as nullable values.
    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard responseFormat != nil else { return data }
        guard var body = try JSONSerialization.jsonObject(with: data) as? Object,
              var format = body["response_format"] as? Object,
              var definition = format["json_schema"] as? Object,
              let schema = definition["schema"] as? Object, schema["type"] as? String == "object" else {
            throw LanguageModelError.unsupportedGenerationGuide(.init(
                schemaName: nil, debugDescription: "Use a struct as the root of a strict response schema."
            ))
        }
        definition["schema"] = Self.strictObject(schema)
        format["json_schema"] = definition
        body["response_format"] = format
        return try JSONSerialization.data(withJSONObject: body)
    }

    private typealias Object = [String: Any]

    private static func strictObject(_ schema: Object) -> Object {
        var result = schema
        result.removeValue(forKey: "x-order")
        if let properties = schema["properties"] as? [String: Object] {
            let required = Set(schema["required"] as? [String] ?? [])
            var fields = [String: Object]()
            for (name, property) in properties {
                let child = strictObject(property)
                fields[name] = required.contains(name) ? child : ["anyOf": [child, ["type": "null"]]]
            }
            result["properties"] = fields
            result["required"] = fields.keys.sorted()
            result["additionalProperties"] = false
        }
        if let definitions = schema["$defs"] as? [String: Object] {
            result["$defs"] = definitions.mapValues(strictObject)
        }
        if let items = schema["items"] as? Object {
            result["items"] = strictObject(items)
        }
        if let choices = schema["anyOf"] as? [Object] {
            result["anyOf"] = choices.map(strictObject)
        }
        return result
    }
}
