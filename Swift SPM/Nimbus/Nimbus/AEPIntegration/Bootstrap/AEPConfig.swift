//
//  AEPConfig.swift
//  Nimbus
//
//  Single source for SDK configuration. The App ID is the Data Collection
//  mobile property environment file ID; swap per environment here only.
//

import AEPCore
import AEPServices

enum AEPConfig {
    /// Stage va7 property (org 745F37C35E4B776E0A49421B@AdobeOrg) for the journey Live Activity demo.
    /// Production property: "3149c49c3910/0f12baf27522/launch-0d096c129660-development".
    static let appId = "staging/1b50a869c4a2/72557653d422/launch-51bcfc552b32"

    /// Stage ("staging/…") properties talk to the Edge integration environment.
    static let edgeEnvironment: String? = appId.hasPrefix("staging/") ? "int" : nil

    // .trace for dev; drop to .warning for release builds.
    static let logLevel: LogLevel = .debug
}
