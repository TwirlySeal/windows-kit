import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Synchronization
import XMLCoder

// https://learn.microsoft.com/en-us/nuget/api/overview
// https://learn.microsoft.com/en-us/nuget/api/service-index
// https://learn.microsoft.com/en-us/nuget/api/package-base-address-resource

func download(url: URL) async throws -> Data {
    let (data, response) = try await URLSession.shared.data(from: url)
    
    guard let httpResponse = response as? HTTPURLResponse,
        200...299 ~= httpResponse.statusCode
    else {
        throw URLError(.badServerResponse)
    }
    return data
}

enum NuGetError: Error {
    case missingResource
    case noVersionFound
}

/// Used for lowercase conversion equivalent to
/// `System.String.ToLowerInvariant()` from .NET
let invariantLocale = Locale(identifier: "")

public struct NuGetClient: Sendable {
    static let indexURL = URL(string: "https://api.nuget.org/v3/index.json")!
    let artifactResourceURL: URL
    
    struct Resource: Decodable {
        let url: URL
        let type: String
        let comment: String?

        enum CodingKeys: String, CodingKey {
            case url = "@id"
            case type = "@type"
            case comment = "comment"
        }
    }

    struct ServiceIndex: Decodable {
        let version: String
        let resources: [Resource]
    }
    
    public init() async throws {
        let data = try await download(url: Self.indexURL)
        let serviceIndex = try JSONDecoder().decode(ServiceIndex.self, from: data)

        guard let artifactResource = serviceIndex.resources.first(
            where: { $0.type == "PackageBaseAddress/3.0.0" }
        ) else {
            throw NuGetError.missingResource
        }
        artifactResourceURL = artifactResource.url
    }
    
    public func downloadPackage(id: String, version: String) async throws -> Data {
        let lowerId = id.lowercased(with: invariantLocale)
        let lowerVersion = version.lowercased(with: invariantLocale)
        let filename = "\(lowerId).\(lowerVersion).nupkg"

        let url = artifactResourceURL
            .appending(path: lowerId)
            .appending(path: lowerVersion)
            .appending(path: filename)
        
        return try await download(url: url)
    }
    
    public struct NuGetPackage: Sendable, Hashable {
        public let id: String
        public let version: String
    }
    
    public func resolveDependencies(id: String, version: String) async throws -> Set<NuGetPackage> {
        let results: Mutex<Set<NuGetPackage>> = .init([
            NuGetPackage(id: id, version: version)
        ])
        
        @Sendable
        func rec(id: String, version: String) async throws {
            let dependencies = try await fetchDirectDependencies(id: id, version: version)
            
            let newDependencies = results.withLock { resultSet in
                dependencies.filter { dependency in
                    resultSet.insert(dependency).inserted
                }
            }
            
            try await withThrowingTaskGroup(of: Void.self) { group in
                for dependency in newDependencies {
                    group.addTask {
                        try await rec(id: dependency.id, version: dependency.version)
                    }
                }
                
                try await group.waitForAll()
            }
        }
        
        try await rec(id: id, version: version)
        
        return results.withLock { $0 }
    }
    
    struct NuspecPackage: Decodable {
        let metadata: NuspecMetadata
    }

    struct NuspecMetadata: Decodable {
        let id: String
        let version: String
        let dependencies: NuspecDependencies?
    }

    struct NuspecDependencies: Decodable {
        let dependency: [NuspecDependency]
    }

    struct NuspecDependency: Decodable {
        @Attribute var id: String
        @Attribute var version: String
    }
    
    private func fetchDirectDependencies(id: String, version: String) async throws -> [NuGetPackage] {
        let lowerId = id.lowercased(with: invariantLocale)
        let lowerVersion = version.lowercased(with: invariantLocale)
        let filename = "\(lowerId).nuspec"

        let url = artifactResourceURL
            .appending(component: lowerId)
            .appending(component: lowerVersion)
            .appending(component: filename)
        
        let data = try await download(url: url)
        
        let manifest = try XMLDecoder().decode(NuspecPackage.self, from: data)
        guard let dependencies = manifest.metadata.dependencies?.dependency else {
            return []
        }
        
        var packages: [NuGetPackage] = []
        for dependency in dependencies {
            let (version, kind) = try VersionRange.parse(dependency.version)
            switch kind {
            case .exactVersion:
                packages.append(
                    NuGetPackage(
                        id: dependency.id,
                        version: version.rawValue
                    )
                )
            case .minVersion:
                let resolvedVersion = try await resolvePackageVersion(
                    id: dependency.id,
                    minVersion: version
                )
                packages.append(
                    NuGetPackage(
                        id: dependency.id,
                        version: resolvedVersion
                    )
                )
            }
        }
        
        return packages
    }
    
    struct NuGetVersionIndex: Decodable {
        let versions: [String]
    }
    
    private func resolvePackageVersion(id: String, minVersion: NuGetVersion) async throws -> String {
        let lowerId = id.lowercased(with: invariantLocale)
        
        let url = artifactResourceURL
            .appending(component: lowerId)
            .appending(component: "index.json")
        
        let data = try await download(url: url)
        let versionResponse = try JSONDecoder().decode(NuGetVersionIndex.self, from: data)
        
        let matchingVersion = try versionResponse.versions.first { versionString in
            try NuGetVersion(parsing: versionString) >= minVersion
        }
        guard let matchingVersion else {
            throw NuGetError.noVersionFound
        }
        
        return matchingVersion
    }
}
