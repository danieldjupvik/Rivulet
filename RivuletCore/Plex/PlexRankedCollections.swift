// SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
// Copyright (C) 2026 Bain Gurley

import Foundation

nonisolated enum PlexRankedCollections {
    static func ratingKey(hubKey: String?, hubIdentifier: String?) -> String? {
        if let hubKey, let path = URLComponents(string: hubKey)?.path {
            let parts = path.split(separator: "/")
            if parts.count == 4, parts[0] == "library", parts[1] == "collections",
               parts[3] == "children", Int(parts[2]) != nil {
                return String(parts[2])
            }
        }
        let parts = hubIdentifier?.split(separator: ".") ?? []
        guard (parts.count == 4 || parts.count == 5), parts[0] == "custom", parts[1] == "collection",
              Int(parts[2]) != nil, Int(parts[3]) != nil,
              parts.count == 4 || parts[3] == parts[4] else { return nil }
        return String(parts[3])
    }

    static func fetch(_ keys: Set<String>, serverURL: String, token: String,
                      networkManager: PlexNetworkManager) async -> [String: Bool] {
        let results = await BoundedFanOut.map(Array(keys)) { key -> (String, Bool)? in
            guard !Task.isCancelled else { return nil }
            do {
                let collection = try await networkManager.getMetadata(serverURL: serverURL, authToken: token, ratingKey: key)
                return (key, collection.isRankedCollection)
            } catch PlexAPIError.httpError(let statusCode, _) where statusCode == 404 {
                return (key, false)
            } catch {
                return nil
            }
        }
        return Dictionary(uniqueKeysWithValues: results.compactMap { $0 })
    }
}
