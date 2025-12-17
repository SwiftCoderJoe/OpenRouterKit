//
//  OpenRouterHarnessTests.swift
//  OpenRouterKit
//
//  Created by Joseph Cardenas on 12/17/25.
//

import Testing
import Foundation
@testable import OpenRouterKit

@Test func respondTo() async throws {
    let model = OpenRouterModel(slug: "google/gemini-2.0-flash-exp:free", apikey: "Redacted")
    let session = LanguageModelSession(model: model)
    print("response begins")
    let response = try await session.respond(to: "Hello!")
    print("response completed")
    dump(response)
    let transcript = session.transcript
    dump(transcript)
    
    #expect(true)
}
