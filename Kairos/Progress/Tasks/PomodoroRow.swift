//
//  PomodoroRow.swift
//  Kairos
//
//  Created by Troy Mulder on 6/16/26.
//

import SwiftUI

struct PomodoroRow: View {
    let name: String
    let pomodoro: Pomodoro
    
    var body: some View {
        VStack(spacing: 4) {
            // Pomodoro number and time worked
            HStack {
                Text(name)
                Spacer()
                Text(pomodoro.workedTimeString)
            }
            .font(.title)
            .foregroundStyle(pomodoro.isComplete ? .blue : .primary)
            
            // Start and completion times
            HStack(spacing: 12) {
                Text("started " + pomodoro.startedAtString)
                if pomodoro.isComplete {
                    Text("completed " + pomodoro.completedAtString)
                }
                Spacer()
            }
            .font(.title3)
            .foregroundStyle(.secondary)
            
            // Number of interrupts
            HStack {
                Text("\(pomodoro.numberOfInterrupts) interrupt\(pomodoro.numberOfInterrupts == 1 ? "" : "s")")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    let pomodoro = Pomodoro()
    PomodoroRow(name: "Pomodoro 1", pomodoro: pomodoro)
}
