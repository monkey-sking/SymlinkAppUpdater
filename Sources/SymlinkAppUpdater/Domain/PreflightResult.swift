struct PreflightResult: Equatable, Sendable {
    let status: PreflightStatus
    let userFacingReason: String
}
