import SwiftUI
import UniformTypeIdentifiers
import CoreXLSX
import ZIPFoundation

// MARK: - View

struct DocumentDiffView: View {

    @State private var leftURL: URL?
    @State private var rightURL: URL?
    @State private var diffRows: [DiffRow] = []
    @State private var errorMessage: String?
    @State private var isComparing = false

    var body: some View {
        VStack(spacing: 16) {

            Text("Сравнение файлов")
                .font(.title)
                .bold()

            HStack(spacing: 20) {
                picker(title: "Первый файл", url: leftURL) { leftURL = $0 }
                picker(title: "Второй файл", url: rightURL) { rightURL = $0 }
            }

            Button("Сравнить", action: compare)
                .disabled(leftURL == nil || rightURL == nil)

            if isComparing {
                ProgressView()
            }

            if let errorMessage {
                Text(errorMessage)
                    .foregroundColor(.red)
            }

            List(diffRows) { row in
                HStack {
                    Text(row.left)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                        .background(color(for: row.status, left: true))

                    Text(row.right)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(4)
                        .background(color(for: row.status, left: false))

                    Text(row.status.title)
                        .frame(width: 110)
                }
                .font(.system(.body, design: .monospaced))
            }
        }
        .padding()
    }

    // MARK: - Picker

    private func picker(title: String, url: URL?, onPick: @escaping (URL) -> Void) -> some View {
        VStack {
            Text(title)
            Button(url?.lastPathComponent ?? "Выбрать") {
                pickFile(onPick)
            }
        }
    }

    private func pickFile(_ onPick: @escaping (URL) -> Void) {
        #if os(macOS)
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [
            .commaSeparatedText,
            .plainText,
            UTType(filenameExtension: "xlsx")!,
            UTType(filenameExtension: "docx")!
        ]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            onPick(url)
        }
        #endif
    }

    // MARK: - Compare

    private func compare() {
        guard let leftURL, let rightURL else { return }

        isComparing = true
        diffRows = []
        errorMessage = nil

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let left = try readLines(from: leftURL)
                let right = try readLines(from: rightURL)

                let max = max(left.count, right.count)
                var rows: [DiffRow] = []

                for i in 0..<max {
                    let l = i < left.count ? left[i] : ""
                    let r = i < right.count ? right[i] : ""

                    let status: DiffStatus =
                        l == r ? .same :
                        l.isEmpty ? .onlyRight :
                        r.isEmpty ? .onlyLeft :
                        .different

                    rows.append(.init(left: l, right: r, status: status))
                }

                DispatchQueue.main.async {
                    diffRows = rows
                    isComparing = false
                }

            } catch {
                DispatchQueue.main.async {
                    errorMessage = error.localizedDescription
                    isComparing = false
                }
            }
        }
    }

    // MARK: - Readers

    private func readLines(from url: URL) throws -> [String] {
        switch url.pathExtension.lowercased() {
        case "csv", "txt":
            return try String(contentsOf: url).components(separatedBy: .newlines)

        case "xlsx":
            return try readXLSX(url)

        case "docx":
            return try readDOCX(url)

        default:
            throw DiffError.unsupported
        }
    }

  private func readXLSX(_ url: URL) throws -> [String] {

      guard let file = XLSXFile(filepath: url.path) else {
          throw DiffError.readFailed
      }

      let sharedStrings = try file.parseSharedStrings() // SharedStrings?

      var rows: [String] = []

      for workbook in try file.parseWorkbooks() {
          for sheet in try file.parseWorksheetPathsAndNames(workbook: workbook) {

              let worksheet = try file.parseWorksheet(at: sheet.path)

              for row in worksheet.data?.rows ?? [] {

                  let rowText = row.cells.map { cell -> String in
                      if let ss = sharedStrings {
                          return cell.stringValue(ss) ?? ""
                      } else {
                          // fallback если sharedStrings отсутствует
                          return cell.value ?? ""
                      }
                  }
                  .joined(separator: " | ")

                  rows.append(rowText)
              }
          }
      }

      return rows
  }



    private func readDOCX(_ url: URL) throws -> [String] {
        guard let archive = Archive(url: url, accessMode: .read),
              let entry = archive["word/document.xml"] else {
            throw DiffError.readFailed
        }

        var data = Data()
        _ = try archive.extract(entry) { data.append($0) }

        let xml = String(decoding: data, as: UTF8.self)

        return xml
            .components(separatedBy: "<w:t>")
            .dropFirst()
            .compactMap { $0.components(separatedBy: "</w:t>").first }
    }

    // MARK: - UI helpers

    private func color(for status: DiffStatus, left: Bool) -> SwiftUI.Color {
        switch status {
        case .same:
            return .clear
        case .onlyLeft:
            return left ? SwiftUI.Color.red.opacity(0.3) : .clear
        case .onlyRight:
            return left ? .clear : SwiftUI.Color.green.opacity(0.3)
        case .different:
            return SwiftUI.Color.yellow.opacity(0.3)
        }
    }
}

// MARK: - Models

struct DiffRow: Identifiable {
    let id = UUID()
    let left: String
    let right: String
    let status: DiffStatus
}

enum DiffStatus {
    case same
    case different
    case onlyLeft
    case onlyRight

    var title: String {
        switch self {
        case .same: return "OK"
        case .different: return "≠"
        case .onlyLeft: return "←"
        case .onlyRight: return "→"
        }
    }
}

enum DiffError: LocalizedError {
    case unsupported
    case readFailed

    var errorDescription: String? {
        switch self {
        case .unsupported:
            return "Неподдерживаемый формат файла"
        case .readFailed:
            return "Ошибка чтения файла"
        }
    }
}

#Preview {
    DocumentDiffView()
}
