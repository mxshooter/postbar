import Foundation

struct MailMessage: Identifiable, Equatable {
    let id: String
    let senderName: String
    let senderEmail: String
    let subject: String
    let date: Date
    let snippet: String

    var initial: String {
        let source = senderName.isEmpty ? senderEmail : senderName
        guard let first = source.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "?" }
        return String(first).uppercased()
    }

    static func make(from detail: GmailMessageDetail) -> MailMessage {
        let from = MIMEHeader.decode(detail.header("From") ?? "")
        let subject = MIMEHeader.decode(detail.header("Subject") ?? "")
        let (name, email) = parseSender(from)
        let date = detail.internalDate.flatMap { Double($0) }.map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date()
        return MailMessage(
            id: detail.id,
            senderName: name.isEmpty ? email : name,
            senderEmail: email,
            subject: subject.isEmpty ? T("(No subject)", "(Без темы)") : subject,
            date: date,
            snippet: detail.snippet ?? ""
        )
    }

    static func parseSender(_ value: String) -> (name: String, email: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let open = trimmed.lastIndex(of: "<"), let close = trimmed.lastIndex(of: ">"), open < close else {
            return ("", trimmed)
        }
        var name = String(trimmed[..<open]).trimmingCharacters(in: .whitespacesAndNewlines)
        if name.hasPrefix("\""), name.hasSuffix("\""), name.count >= 2 {
            name = String(name.dropFirst().dropLast())
        }
        let email = String(trimmed[trimmed.index(after: open)..<close])
        return (name, email)
    }
}

enum MIMEHeader {
    static func decode(_ value: String) -> String {
        guard value.contains("=?") else { return value }
        var result = ""
        var index = value.startIndex
        var lastWasEncoded = false

        while index < value.endIndex {
            guard let start = value[index...].range(of: "=?")?.lowerBound else {
                result += String(value[index...])
                break
            }
            let prefix = value[index..<start]
            if !prefix.isEmpty {
                if !(lastWasEncoded && prefix.trimmingCharacters(in: .whitespaces).isEmpty) {
                    result += String(prefix)
                }
            }
            guard let parsed = parseWord(value, start: start) else {
                result += String(value[start...])
                break
            }
            result += parsed.text
            lastWasEncoded = true
            index = parsed.end
        }
        return result
    }

    private static func parseWord(_ value: String, start: String.Index) -> (text: String, end: String.Index)? {
        let innerStart = value.index(start, offsetBy: 2)
        guard let firstQuestion = value[innerStart...].firstIndex(of: "?") else { return nil }
        let charset = String(value[innerStart..<firstQuestion]).lowercased()

        let encodingStart = value.index(after: firstQuestion)
        guard let secondQuestion = value[encodingStart...].firstIndex(of: "?") else { return nil }
        let encoding = String(value[encodingStart..<secondQuestion]).uppercased()

        let payloadStart = value.index(after: secondQuestion)
        guard let terminator = value[payloadStart...].range(of: "?=") else { return nil }
        let payload = String(value[payloadStart..<terminator.lowerBound])

        let data: Data?
        if encoding == "B" {
            data = Data(base64Encoded: payload)
        } else if encoding == "Q" {
            data = decodeQPairs(payload)
        } else {
            data = nil
        }
        guard let data, !data.isEmpty else { return nil }
        let text = String(data: data, encoding: stringEncoding(for: charset))
            ?? String(data: data, encoding: .utf8)
            ?? ""
        return (text, terminator.upperBound)
    }

    private static func decodeQPairs(_ value: String) -> Data {
        var bytes: [UInt8] = []
        let replaced = value.replacingOccurrences(of: "_", with: " ")
        let scalars = Array(replaced.utf8)
        var i = 0
        while i < scalars.count {
            if scalars[i] == 61, i + 2 < scalars.count,
               let high = hexValue(scalars[i + 1]), let low = hexValue(scalars[i + 2]) {
                bytes.append(high << 4 | low)
                i += 3
            } else {
                bytes.append(scalars[i])
                i += 1
            }
        }
        return Data(bytes)
    }

    private static func hexValue(_ byte: UInt8) -> UInt8? {
        switch byte {
        case 48...57: return byte - 48
        case 65...70: return byte - 55
        case 97...102: return byte - 87
        default: return nil
        }
    }

    private static func stringEncoding(for charset: String) -> String.Encoding {
        switch charset {
        case "utf-8", "utf8": return .utf8
        case "iso-8859-1", "latin1": return .isoLatin1
        case "windows-1251", "cp1251":
            let encoding = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.windowsCyrillic.rawValue))
            return String.Encoding(rawValue: encoding)
        case "koi8-r":
            let encoding = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.KOI8_R.rawValue))
            return String.Encoding(rawValue: encoding)
        default: return .utf8
        }
    }
}
