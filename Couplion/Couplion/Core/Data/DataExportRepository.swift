import Foundation

/// Export of the signed-in user's own content (server RPC `export_my_data`). Raw JSON is kept so keys stay snake_case.
final class DataExportRepository {
    private let client: SupabaseClient
    private struct NoParams: Encodable {}
    init(client: SupabaseClient) { self.client = client }

    /// Writes the export to a protected temporary file and returns its URL for sharing/saving.
    func exportFile() async throws -> URL {
        let raw = try await client.send("POST", "/rest/v1/rpc/export_my_data", body: NoParams())
        guard let obj = try JSONSerialization.jsonObject(with: raw) as? [String: Any] else { throw AppError.decoding }
        if (obj["ok"] as? Bool) != true { throw PairingRepository.error(for: obj["code"] as? String) }
        let out: [String: Any] = ["exported_at": obj["exported_at"] ?? NSNull(), "data": obj["data"] ?? [:]]
        let data = try JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("couplion-my-data.json")
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}
