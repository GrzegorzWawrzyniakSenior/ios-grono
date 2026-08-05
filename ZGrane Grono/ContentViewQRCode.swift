//
//  ContentView.swift
//  first
//
//  Created by Grzegorz on 19/07/2026.
//

import SwiftUI
import CoreImage.CIFilterBuiltins



struct ContentViewQRCode: View {
    @AppStorage("accessToken") private var accessToken = ""
    @AppStorage("isLoggedIn") private var isLoggedIn = true
    @AppStorage("cachedCardCode") private var cachedCardCode = ""
    @AppStorage("cachedCardName") private var cachedCardName = ""
    @AppStorage("cachedCardSurname") private var cachedCardSurname = ""
    @AppStorage("cachedCardValid") private var cachedCardValid = ""
    @AppStorage("cachedCardNr") private var cachedCardNr = ""

    @State private var selectedPerson: PersonResponse?
    @State private var selectedCard: CardResponse?
    @State private var isLoading = false
    @State private var isShowingApp = false
    @State private var isOffline = false

    private let fallbackMessage = "Nie masz jeszcze przypisanej karty do swojego wnioski. Uzupełnij dane i złóż wniosek o kartę."
    private let qrContext = CIContext()
    private let qrFilter = CIFilter.qrCodeGenerator()


    
    var body: some View {
        NavigationView {
            VStack(alignment: .center, spacing: 16) {
                HeaderView()
Spacer()
                 Text("Twoja karta lojalnościowa")
                    .font(.title)
                    .multilineTextAlignment(.center)
                    .bold()
                    
                if isLoading {
                    Spacer()
                    ProgressView("Pobieram dane karty...")
                    Spacer()
                } else if let person = selectedPerson, let card = selectedCard {
                    if let qrImage = generateQRCode(from: card.code) {
                        Image(uiImage: qrImage)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 260, maxHeight: 260)
                    }
                    
                    Text("\(person.name) \(person.surname)".uppercased())
                        .multilineTextAlignment(.center)
                        .font(.system(size: 24, weight: .bold))

                    Text("Ważna do: \(formatDate(card.validDate))")
                        .font(.headline)
                        .multilineTextAlignment(.center)



                    Text("Numer karty: \(card.nr)")
                        .font(.body)
                        .multilineTextAlignment(.center)
                } else {
                    
                    Image(systemName: "xmark.circle")
                        .font(.system(size: 84, weight: .regular))
                        .foregroundColor(.gray)

                    Text(fallbackMessage)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Korzyści z posiadania karty ZGrane Grono:")
                            .font(.headline)
                            .foregroundColor(.primary)

                        Label("Zniżki u partnerów programu", systemImage: "checkmark.circle.fill")
                        Label("Specjalne oferty i promocje", systemImage: "checkmark.circle.fill")
                        Label("Karta lojalnościowa dla całej rodziny", systemImage: "checkmark.circle.fill")
                        Label("Dostęp do wydarzeń kulturalnych", systemImage: "checkmark.circle.fill")
                    }
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 8)

                    Spacer()
                }
Spacer()
                HStack(spacing: 12) {
                    if isOffline {
                        HStack(spacing: 10) {
                            Text("Nie można przejść do serwisu. Brak internetu")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)

                            Button {
                                Task {
                                    await loadCardData()
                                }
                            } label: {
                                Image(systemName: "arrow.clockwise.circle.fill")
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundColor(Color("AccentColor"))
                            }
                            .accessibilityLabel("Odśwież")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                    } else {
                        Button("Przejdź do serwisu") {
                            isShowingApp = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color("AccentColor"))
                        .frame(maxWidth: .infinity)
                        .font(.system(size: 20, weight: .semibold))
                        .padding(.vertical, 15)
                    }
            

                    Button("Wyloguj") {
                        accessToken = ""
                        isLoggedIn = false
                        isShowingApp = false
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.gray)
                    .frame(maxWidth: .infinity)
                    .font(.system(size: 20, weight: .semibold))
                    .padding(.vertical, 10)
              
                }
                .frame(maxWidth: .infinity)
               
            }
            .padding()
            .onAppear {
                Task {
                    await loadCardData()
                }
            }
            .fullScreenCover(isPresented: $isShowingApp) {
                ContentView()
            }
        }
    }


    

    @MainActor
    private func loadCardData() async {
        let hasCachedData = loadCardDataFromCache()			
        isLoading = !hasCachedData
        isOffline = false
        defer { isLoading = false }

        guard let url = URL(string: "https://zgranegrono.pl/api/persons/current") else {
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if !accessToken.isEmpty {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
                if !hasCachedData {
                    _ = loadCardDataFromCache()
                }
                return
            }

            let people = try JSONDecoder().decode([PersonResponse].self, from: data)
            let person = people.first(where: { $0.defaultFlag == 1 }) ?? people.first
            let validStatuses: Set<Int> = [2, 3, 4]

            let card = person?.cards.first(where: {
                validStatuses.contains($0.status) && $0.validDate > Date()
            })

            selectedPerson = person
            selectedCard = card

            if let person, let card {
                saveCardDataToCache(person: person, card: card)
            } else {
                clearCardDataCache()
            }
        } catch {
            if let urlError = error as? URLError {
                let offlineCodes: Set<URLError.Code> = [
                    .notConnectedToInternet,
                    .networkConnectionLost,
                    .cannotFindHost,
                    .cannotConnectToHost,
                    .dnsLookupFailed,
                    .internationalRoamingOff,
                    .dataNotAllowed,
                    .timedOut
                ]
                isOffline = offlineCodes.contains(urlError.code)
            } else {
                isOffline = false
            }

            if !hasCachedData {
                _ = loadCardDataFromCache()
            }
        }
    }

    @MainActor
    private func loadCardDataFromCache() -> Bool {
        guard
            !cachedCardCode.isEmpty,
            !cachedCardName.isEmpty,
            !cachedCardSurname.isEmpty,
            !cachedCardValid.isEmpty,
            !cachedCardNr.isEmpty
        else {
            selectedPerson = nil
            selectedCard = nil
            return false
        }

        selectedPerson = PersonResponse(
            name: cachedCardName,
            surname: cachedCardSurname,
            defaultFlag: 1,
            cards: []
        )

        selectedCard = CardResponse(
            status: 2,
            valid: cachedCardValid,
            code: cachedCardCode,
            nr: cachedCardNr
        )

        return true
    }

    private func saveCardDataToCache(person: PersonResponse, card: CardResponse) {
        cachedCardCode = card.code
        cachedCardName = person.name
        cachedCardSurname = person.surname
        cachedCardValid = card.valid
        cachedCardNr = card.nr
    }

    private func clearCardDataCache() {
        cachedCardCode = ""
        cachedCardName = ""
        cachedCardSurname = ""
        cachedCardValid = ""
        cachedCardNr = ""
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let data = Data(string.utf8)
        qrFilter.setValue(data, forKey: "inputMessage")

        guard let outputImage = qrFilter.outputImage else { return nil }

        let transform = CGAffineTransform(scaleX: 10, y: 10)
        let scaledImage = outputImage.transformed(by: transform)

        guard let cgImage = qrContext.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter.string(from: date)
    }
}

private struct PersonResponse: Decodable {
    let name: String
    let surname: String
    let defaultFlag: Int
    let cards: [CardResponse]

    enum CodingKeys: String, CodingKey {
        case name
        case surname
        case defaultFlag = "default"
        case cards
    }
}

private struct CardResponse: Decodable {
    let status: Int
    let valid: String
    let code: String
    let nr: String

    enum CodingKeys: String, CodingKey {
        case status
        case valid
        case code
        case nr
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decode(Int.self, forKey: .status)
        valid = try container.decode(String.self, forKey: .valid)
        code = try container.decode(String.self, forKey: .code)

        if let nrString = try? container.decode(String.self, forKey: .nr) {
            nr = nrString
        } else if let nrInt = try? container.decode(Int.self, forKey: .nr) {
            nr = String(nrInt)
        } else if let nrDouble = try? container.decode(Double.self, forKey: .nr) {
            nr = String(Int(nrDouble))
        } else {
            nr = ""
        }
    }

    init(status: Int, valid: String, code: String, nr: String) {
        self.status = status
        self.valid = valid
        self.code = code
        self.nr = nr
    }

    var validDate: Date {
        DateParser.parse(valid) ?? .distantPast
    }
}

private enum DateParser {
    static func parse(_ value: String) -> Date? {
        if let date = isoFormatterWithFractionalSeconds.date(from: value) {
            return date
        }

        if let date = isoFormatter.date(from: value) {
            return date
        }

        return plainFormatter.date(from: value)
    }

    private static let isoFormatterWithFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let plainFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()
}

#Preview {
    ContentViewQRCode()
        .preferredColorScheme(.light)
}


