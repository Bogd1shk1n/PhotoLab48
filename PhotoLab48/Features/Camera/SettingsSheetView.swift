import SwiftUI

struct SettingsSheetView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var gridEnabled: Bool
    @Binding var histogramEnabled: Bool
    @Binding var levelEnabled: Bool

    let resolution: String
    let format: String

    @State private var proRAW = true
    @State private var saveOriginals = true
    @State private var embedLocation = false
    @State private var volumeShutter = true
    @State private var volumeUpSecondary = true
    @State private var voiceShutter = false
    @State private var autoLensSelection = true
    @State private var hapticFeedback = true
    @State private var fastBurst = false

    var body: some View {
        NavigationStack {
            List {
                Section("Съёмка") {
                    SettingsValueRow(title: "Разрешение", value: resolution)
                    SettingsValueRow(title: "Формат", value: format)
                    SettingsToggleRow(
                        icon: "camera.filters",
                        title: "ProRAW для основной камеры",
                        subtitle: "12 или 48 Мп DNG на 1×",
                        isOn: $proRAW
                    )
                    SettingsToggleRow(
                        icon: "internaldrive",
                        title: "Сохранять оригиналы",
                        subtitle: "RAW и ProRAW не изменяются",
                        isOn: $saveOriginals
                    )
                }

                Section("Объективы") {
                    SettingsLensRow(
                        title: "Основная 1×",
                        subtitle: "24 мм · ƒ/1.78",
                        value: "до 48 Мп"
                    )
                    SettingsLensRow(
                        title: "Сверхширокоугольная 0.5×",
                        subtitle: "13 мм · ƒ/2.2 · макро",
                        value: "12 Мп"
                    )
                    SettingsLensRow(
                        title: "Телефото 5×",
                        subtitle: "120 мм · ƒ/2.8",
                        value: "12 Мп"
                    )
                    SettingsToggleRow(
                        icon: "arrow.triangle.2.circlepath.camera",
                        title: "Автовыбор объектива",
                        subtitle: "Виртуальная тройная камера в Auto",
                        isOn: $autoLensSelection
                    )
                }

                Section("Инструменты") {
                    SettingsToggleRow(
                        icon: "square.grid.3x3",
                        title: "Сетка",
                        subtitle: "Правило третей",
                        isOn: $gridEnabled
                    )
                    SettingsToggleRow(
                        icon: "chart.bar.fill",
                        title: "Гистограмма",
                        subtitle: "Отображается в Pro-режиме",
                        isOn: $histogramEnabled
                    )
                    SettingsToggleRow(
                        icon: "line.3.horizontal",
                        title: "Уровень горизонта",
                        subtitle: "RotationCoordinator",
                        isOn: $levelEnabled
                    )
                }

                Section("Управление") {
                    SettingsToggleRow(
                        icon: "iphone",
                        title: "Кнопки громкости — спуск",
                        subtitle: "Основное действие",
                        isOn: $volumeShutter
                    )
                    SettingsToggleRow(
                        icon: "iphone.gen3",
                        title: "Громкость вверх — доп. действие",
                        subtitle: "Вторичное действие в Pro-режиме",
                        isOn: $volumeUpSecondary
                    )
                    SettingsToggleRow(
                        icon: "mic.fill",
                        title: "Голосовой спуск",
                        subtitle: "On-device распознавание",
                        isOn: $voiceShutter
                    )
                    SettingsToggleRow(
                        icon: "iphone.radiowaves.left.and.right",
                        title: "Тактильный отклик",
                        subtitle: "Haptic feedback при выборе",
                        isOn: $hapticFeedback
                    )
                }

                Section("Файлы и серия") {
                    SettingsToggleRow(
                        icon: "location",
                        title: "Геометка в EXIF",
                        subtitle: "Только при наличии доступа",
                        isOn: $embedLocation
                    )
                    SettingsToggleRow(
                        icon: "square.stack.3d.up",
                        title: "Приоритет серии",
                        subtitle: "Более быстрая обработка burst",
                        isOn: $fastBurst
                    )
                }

                Section("О приложении") {
                    SettingsValueRow(title: "Photo Lab 48", value: "0.1.0")
                    SettingsValueRow(title: "Этап", value: "4 · Камера")
                    SettingsValueRow(title: "Устройство", value: "iPhone 15 Pro Max")
                    SettingsValueRow(title: "ОС", value: "iOS 27")
                }

                Section {
                    Text("Камера, ручные параметры и сохранение снимков уже работают. Часть дополнительных настроек (голосовой спуск, приоритет серии и др.) будет подключена на следующих этапах.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

private struct SettingsValueRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Text(title)

            Spacer(minLength: 8)

            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct SettingsLensRow: View {
    let title: String
    let subtitle: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)

                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text(value)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String?
    let isOn: Binding<Bool>

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 28, height: 28)
                .background(
                    Color.primary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)

                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
        }
    }
}

#Preview {
    SettingsSheetView(
        gridEnabled: .constant(true),
        histogramEnabled: .constant(false),
        levelEnabled: .constant(true),
        resolution: "48 Мп",
        format: "HEIC"
    )
}
