/// Each player contributes to the same little constellation. The saved move count
/// doubles as our charge meter, so even old rooms resume with the right lights.
struct Starfall {
    let moves: Int
    var lights: Int { moves % 3 }

    /// Longer finishing chains make a brighter comet. Even three tiny pairs earn a hit.
    func damage(chain: Int) -> Int {
        guard moves > 0, lights == 0 else { return 0 }
        return min(6, max(2, chain))
    }
}
