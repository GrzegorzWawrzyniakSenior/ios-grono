import SwiftUI

struct HeaderView: View {

    //var title: String

    var body: some View {
        VStack (alignment: .center, spacing: 0){
            
            Image("logo")
                .scaledToFit()
                .cornerRadius(20)
/*
            Text(title)
                .font(.title2)
                .bold()
*/
     //       Spacer()
        }
        .padding()
        .background(Color("PrimaryColor"))
        .foregroundColor(.white)
    }
}//
//  HeaderView.swift
//  ZGrane Grono
//
//  Created by Grzegorz on 21/07/2026.
//

