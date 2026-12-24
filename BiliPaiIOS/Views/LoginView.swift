import SwiftUI
import CoreImage.CIFilterBuiltins

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var qrImage: UIImage?
    @State private var status = "正在生成二维码…"
    @State private var pollTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 20) {
            Text("扫码登录").font(.title2.bold())
            if let qrImage {
                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 220, height: 220)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                ProgressView().frame(width: 220, height: 220)
            }
            Text(status).foregroundStyle(.secondary)
            Text("用哔哩哔哩 App 扫码确认。Cookie 只保存在本机钥匙串，不会上传。")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
            Button("刷新二维码") { start() }
            Button("取消") { dismiss() }
        }
        .padding(24)
        .onAppear { start() }
        .onDisappear { pollTask?.cancel() }
    }

    @MainActor
    private func start() {
        pollTask?.cancel()
        qrImage = nil
        status = "正在生成二维码…"
        pollTask = Task {
            do {
                let (loginURL, key) = try await APIClient.shared.qrGenerate()
                qrImage = Self.makeQRCode(from: loginURL)
                status = "等待扫码…"
                // Poll every 2 seconds until success / expiry / cancellation.
                while !Task.isCancelled {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                    let result = try await APIClient.shared.qrPoll(key: key)
                    switch result.code {
                    case 0:
                        if let cookie = result.cookie {
                            session.saveCookie(cookie)
                            status = "登录成功"
                            dismiss()
                        } else {
                            status = "登录成功但未拿到 Cookie，请重试"
                        }
                        return
                    case 86090:
                        status = "已扫码，请在手机上确认…"
                    case 86038:
                        status = "二维码已过期，请刷新"
                        return
                    default:
                        status = "等待扫码…"
                    }
                }
            } catch is CancellationError {
                return
            } catch {
                status = "出错了：\(error.localizedDescription)"
            }
        }
    }

    static func makeQRCode(from string: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

struct MineView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var showLogin = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.pink)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.isLoggedIn ? "已登录" : "未登录")
                                .font(.headline)
                            Text(session.isLoggedIn ? "Cookie 已保存在本机钥匙串" : "免登录也可浏览推荐、热门和搜索")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    if session.isLoggedIn {
                        Button("退出登录", role: .destructive) { session.logout() }
                    } else {
                        Button("扫码登录") { showLogin = true }
                    }
                }
                Section("关于") {
                    Text("BiliPai iOS 是非官方第三方客户端，仅供学习交流。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("版本 0.1.0（MVP）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showLogin) { LoginView() }
        }
    }
}
