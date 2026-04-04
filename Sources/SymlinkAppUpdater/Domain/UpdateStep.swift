struct UpdateStep: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let title: String
    let detail: String
    let state: UpdateStepState
}
