//
//  ContentView.swift
//  first
//
//  Created by Grzegorz on 19/07/2026.
//

import SwiftUI

struct LoginSuccess: Decodable {
    let access_token: String
    let refresh_token: String
    let token_type: String
    let partner_id: Int?
    let role: String
    let accept_policy: Int
}

struct ErrorResponse: Decodable {
    let detail: String
}


struct ContentViewLogin: View {
    
    @Binding var isLoggedIn: Bool
    
    @State private var login = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var message = ""
    
    @State private var showError = false
    @State private var errorMessage = ""
    
    var body: some View {
        NavigationView {
            VStack (
                alignment: .center,
                spacing: 10,
            ) {
                Image("logo")
                    .scaledToFit()
                    .cornerRadius(20)
                
                Text("Zaloguj się aby korzystać z aplikacji mobilnej")
                    .font(.title2)
                    .multilineTextAlignment(TextAlignment.center)
                    .bold()
                
                

                Image(systemName: "person.circle.fill")
                    .font(.system(size: 50))
                    .foregroundColor(Color("AccentColor"))

                TextField("Login", text: $login)
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(10)

                SecureField("Hasło", text: $password)
                    .padding()
                    .background(Color.gray.opacity(0.1))
                    .cornerRadius(10)

                                Text(message)
                                    .foregroundColor(.red)
                
                Button(action: loginUser) {
                    if isLoading {
                        ProgressView()
                    } else {
                        Text("Zaloguj")
                            .frame(maxWidth: .infinity)
                    }
                }	
                .buttonStyle(.borderedProminent)
                .tint(Color("AccentColor"))
                .padding()
                .disabled(login.isEmpty || password.isEmpty)

                
                Spacer()
                
                VStack {
                    Text("Jeśli nie masz jeszcze konta w ZGRanym Gronie albo nie możesz się zalogować lub nie pamiętasz danych przejdź na stronę:\nhttps://zgranegrono.pl/logowanie \n\nRegulamin  oraz polityka prywatności:\nhttps://zgranegrono.pl/")
                    
                    
                    
                }
                
            }
            .padding()
            
            .alert("Login Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    func isValidEmail(_ email: String) -> Bool {
        let regex = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return email.range(of: regex, options: .regularExpression) != nil
    }
    
    
    func loginUser() {

        guard let url = URL(string: "https://zgranegrono.pl/api/user/signin") else {
            return
        }

        isLoading = true
	
        let body: [String: String] = [
            "username": login,
            "password": password
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        URLSession.shared.dataTask(with: request) { data, response, error in

            
            if let error = error {
                print("Request error: \(error.localizedDescription)")
                return
            }

            guard let httpResponse = response as? HTTPURLResponse,
                  let data = data else {
                return
            }

            let statusCode = httpResponse.statusCode
            print("Status Code: \(statusCode)")


            DispatchQueue.main.async {
                if statusCode == 200 {
                    isLoading = false
                    print("✅ Success")
                    
                    
                    
                    DispatchQueue.main.async {
                        isLoggedIn = true
                    }
                    // Update UI for successful login
                } else {	
                    print("❌ Error")
                    isLoading = false
                    do {
                        let apiError = try JSONDecoder().decode(ErrorResponse.self, from: data)
                        errorMessage = apiError.detail
                    } catch {
                    errorMessage = String(data: data, encoding: .utf8) ?? "Unknown error"
                        }
                    
                    showError = true
                    // Update UI for failed login
                }
            }

        }.resume()
    }
}

#Preview {
    ContentViewLogin(isLoggedIn: .constant(false))
}

#Preview {
    ContentViewLogin(isLoggedIn: .constant(false))
}

