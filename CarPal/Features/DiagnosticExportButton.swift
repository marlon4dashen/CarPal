import SwiftUI
import UniformTypeIdentifiers

struct DiagnosticJSONFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct DiagnosticExportButton: View {
    let title: String
    let caption: String
    let filename: String
    var help: String? = nil
    let makeData: () throws -> Data
    @State private var exporting = false
    @State private var document: DiagnosticJSONFile?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button {
                    do {
                        document = DiagnosticJSONFile(data: try makeData())
                        exporting = true
                    } catch { failed = true }
                } label: { Label(title, systemImage: "square.and.arrow.up") }
                if let help {
                    CarPalInfo(title: "What’s in the export", message: help)
                }
            }
            Text(caption)
                .font(.caption).foregroundStyle(.secondary)
        }
        .fileExporter(isPresented: $exporting, document: document, contentType: .json,
                      defaultFilename: filename) { result in
            if case .failure = result { failed = true }
        }
        .alert("Unable to export diagnostics", isPresented: $failed) { Button("OK") {} }
    }
}
