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
        ZStack {
            PLColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                PLSheetHeader("Настройки", subtitle: "Photo Lab 48 · 0.1.0 · Этап 3", onClose: { dismiss() })

                ScrollView {
                    VStack(spacing: 18) {
                        PLSectionCard("Съёмка") {
                            SettingsValueRow(title: "Разрешение", value: resolution)
                            SettingsDivider()
                            SettingsValueRow(title: "Формат", value: format)
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "camera.filters",
                                title: "ProRAW для основной камеры",
                                subtitle: "12 или 48 Мп DNG на 1×",
                                isOn: $proRAW
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "internaldrive",
                                title: "Сохранять оригиналы",
                                subtitle: "RAW и ProRAW не изменяются",
                                isOn: $saveOriginals
                            )
                        }

                        PLSectionCard("Объективы") {
                            SettingsLensRow(
                                title: "Основная 1×",
                                subtitle: "24 мм · ƒ/1.78",
                                value: "до 48 Мп"
                            )
                            SettingsDivider()
                            SettingsLensRow(
                                title: "Сверхширокоугольная 0.5×",
                                subtitle: "13 мм · ƒ/2.2 · макро",
                                value: "12 Мп"
                            )
                            SettingsDivider()
                            SettingsLensRow(
                                title: "Телефото 5×",
                                subtitle: "120 мм · ƒ/2.8",
                                value: "12 Мп"
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "arrow.triangle.2.circlepath.camera",
                                title: "Автовыбор объектива",
                                subtitle: "Виртуальная тройная камера в Auto",
                                isOn: $autoLensSelection
                            )
                        }

                        PLSectionCard("Инструменты") {
                            SettingsToggleRow(
                                icon: "square.grid.3x3",
                                title: "Сетка",
                                subtitle: "Правило третей",
                                isOn: $gridEnabled
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "chart.bar.fill",
                                title: "Гистограмма",
                                subtitle: "Отображается в Pro-режиме",
                                isOn: $histogramEnabled
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "line.3.horizontal",
                                title: "Уровень горизонта",
                                subtitle: "RotationCoordinator",
                                isOn: $levelEnabled
                            )
                        }

                        PLSectionCard("Управление") {
                            SettingsToggleRow(
                                icon: "iphone",
                                title: "Кнопки громкости — спуск",
                                subtitle: "Основное действие",
                                isOn: $volumeShutter
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "iphone.gen3",
                                title: "Громкость вверх — доп. действие",
                                subtitle: "Вторичное действие в Pro-режиме",
                                isOn: $volumeUpSecondary
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "mic.fill",
                                title: "Голосовой спуск",
                                subtitle: "On-device распознавание",
                                isOn: $voiceShutter
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "iphone.radiowaves.left.and.right",
                                title: "Тактильный отклик",
                                subtitle: "Haptic feedback при выборе",
                                isOn: $hapticFeedback
                            )
                        }

                        PLSectionCard("Файлы и серия") {
                            SettingsToggleRow(
                                icon: "location",
                                title: "Геометка в EXIF",
                                subtitle: "Только при наличии доступа",
                                isOn: $embedLocation
                            )
                            SettingsDivider()
                            SettingsToggleRow(
                                icon: "square.stack.3d.up",
                                title: "Приоритет серии",
                                subtitle: "Более быстрая обработка burst",
                                isOn: $fastBurst
                            )
                        }

                        PLSectionCard("О приложении") {
                            SettingsValueRow(title: "Photo Lab 48", value: "0.1.0")
                            SettingsDivider()
                            SettingsValueRow(title: "Этап", value: "3 · Интерфейс")
                            SettingsDivider()
                            SettingsValueRow(title: "Устройство", value: "iPhone 15 Pro Max")
                            SettingsDivider()
                            SettingsValueRow(title: "ОС", value: "iOS 27")
                        }

                        Text("Настройки на этом этапе — визуальный макет. Подключение к AVFoundation и сохранению выполняется на Этапах 4–8.")
                            .font(PLFont.caption(11))
                            .foregroundStyle(PLColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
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
                .font(PLFont.body(15))
                .foregroundStyle(PLColor.textPrimary)

            Spacer(minLength: 8)

            Text(value)
                .font(PLFont.mono(13, weight: .medium))
                .foregroundStyle(PLColor.textSecondary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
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
                    .font(PLFont.body(15))
                    .foregroundStyle(PLColor.textPrimary)

                Text(subtitle)
                    .font(PLFont.caption(11))
                    .foregroundStyle(PLColor.textTertiary)
            }

            Spacer(minLength: 8)

            Text(value)
                .font(PLFont.mono(13, weight: .semibold))
                .foregroundStyle(PLColor.accent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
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
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(PLColor.accent)
                .frame(width: 32, height: 32)
                .background {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(PLColor.surfaceRaised)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PLFont.body(15))
                    .foregroundStyle(PLColor.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(PLFont.caption(11))
                        .foregroundStyle(PLColor.textTertiary)
                }
            }

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(PLColor.accent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

private struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(PLColor.stroke)
            .frame(height: 0.6)
            .padding(.leading, 16)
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
