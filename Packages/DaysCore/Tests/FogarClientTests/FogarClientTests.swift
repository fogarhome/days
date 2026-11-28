import Foundation
import Testing
@testable import FogarClient

@Test func construyeRutaDeLaApi() throws {
    let c = FogarClient(base: try #require(URL(string: "https://fogar.example")))
    #expect(c.request("context").url?.absoluteString == "https://fogar.example/app/v1/context")
}
