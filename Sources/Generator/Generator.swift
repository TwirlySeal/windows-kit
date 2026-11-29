import Foundation
import Zip
import WinMD
import NuGet

@main
struct Generator {
    static func main() async throws {
//        let decls = ["one", "two"]
//        let structure = CppStruct(name: "DeploymentProgress") {
//            CFunctionDecl(
//                name: "write",
//                returnType: "int"
//            )
//            
//            CFunctionDecl(
//                name: "read",
//                parameters: ["count"]
//            )
//            
//            for decl in decls {
//                CFunctionDecl(name: decl)
//            }
//        }

//        var format = BasicFormat(stream: .standardOutput())
//        try structure.write(with: &format)
//        try format.flush()
        
        let client = try await NuGetClient()
        
        let dependencies = try await client.resolveDependencies(
            id: "Microsoft.WindowsAppSDK",
            version: "2.5.1"
        )
        for dependency in dependencies {
            print("\(dependency.id): \(dependency.version)")
        }
        
//        var metadataFiles = try await getMetadataPackage(
//            client,
//            id: "Microsoft.Windows.SDK.Contracts",
//            version: "10.0.28000.2705"
//        )
//        metadataFiles.append(
//            contentsOf: try await getMetadataPackage(
//                client,
//                id: "Microsoft.Windows.SDK.Win32Metadata",
//                version: "71.0.26-preview"
//            )
//        )
//        metadataFiles.append(
//            contentsOf: try await getMetadataPackage(
//                client,
//                id: "Microsoft.Windows.WDK.Win32Metadata",
//                version: "0.13.25-experimental"
//            )
//        )
//        metadataFiles.append(
//            contentsOf: try await getMetadataPackage(
//                client,
//                id: "Microsoft.WindowsAppSDK",
//                version: "2.5.1"
//            )
//        )
//        let database = try MetadataDB(files: metadataFiles)
//        
//        // Enum
//        try write(
//            type: database.findTypeDef(
//                namespace: "Windows.System.Diagnostics.DevicePortal",
//                name: "DevicePortalConnectionClosedReason"
//            ),
//            metadata: database
//        )
//        
//        // Enum (OptionSet)
//        try write(
//            type: database.findTypeDef(
//                namespace: "Windows.Media.Protection",
//                name: "RevocationAndRenewalReasons"
//            ),
//            metadata: database
//        )
//        
//        // Struct
//        try write(
//            type: database.findTypeDef(
//                namespace: "Windows.Management.Deployment",
//                name: "DeploymentProgress"
//            ),
//            metadata: database
//        )
//        
//        // Class with methods
//        try write(
//            type: database.findTypeDef(
//                namespace: "Windows.Storage",
//                name: "StorageFile"
//            ),
//            metadata: database
//        )
    }
    
    static let cacheDirectoryName = ".winmd-cache"
    
    static func getMetadataPackage(
        _ client: NuGetClient,
        id: String,
        version: String
    ) async throws -> [MetadataFile] {
        let cachePath = URL(
            fileURLWithPath: FileManager.default.currentDirectoryPath
        ).appending(
            components: cacheDirectoryName, id, version,
            directoryHint: .isDirectory
        )
        
        try FileManager.default.createDirectory(
            at: cachePath,
            withIntermediateDirectories: true
        )
        let successPath = cachePath.appending(
            component: ".success",
            directoryHint: .notDirectory
        )
        
        if FileManager.default.fileExists(atPath: successPath.path()) {
            let metadataFileURLs = try FileManager.default.contentsOfDirectory(
                at: cachePath,
                includingPropertiesForKeys: nil,
                options: .skipsHiddenFiles
            )
            let metadataFiles = try metadataFileURLs.map { url in
                let data = try Data(contentsOf: url, options: .mappedIfSafe)
                return try MetadataFile(parsing: data)
            }
            
            return metadataFiles
        } else {
            let metadataFiles = try await fetchMetadataPackage(
                client,
                cachePath,
                id,
                version
            )
            FileManager.default.createFile(atPath: successPath.path(), contents: nil)
            return metadataFiles
        }
    }
    
    static func fetchMetadataPackage(
        _ client: NuGetClient,
        _ cachePath: URL,
        _ id: String,
        _ version: String
    ) async throws -> [MetadataFile] {
        print("Downloading \(id) \(version)")
        let zipData = try await client.downloadPackage(
            id: id,
            version: version
        )
        
        print("Extracting nupkg")
        let zipEntries = try parseZip(from: zipData.span)
        
        var metadataFiles = [MetadataFile]()
        for entry in zipEntries {
            // Some WinMD files have uppercase letters in the file extension,
            // like `Windows.WinMD` in `Microsoft.Windows.SDK.Contracts`
            guard entry.fileName.lowercased().hasSuffix(".winmd") else {
                continue
            }
            
            let filename = URL(filePath: entry.fileName).lastPathComponent
            let destination = cachePath.appending(component: filename)
            
            let data = try entry.extract(from: zipData.span)
            try data.write(to: destination)
            
            metadataFiles.append(try MetadataFile(parsing: data))
        }
        
        return metadataFiles
    }
}
