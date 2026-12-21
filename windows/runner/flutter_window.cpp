#include "flutter_window.h"

#include <dwrite.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <optional>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetupWindowChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetupWindowChannel() {
  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "hikari/desktop_window",
          &flutter::StandardMethodCodec::GetInstance());

  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "isFullscreen") {
          result->Success(flutter::EncodableValue(is_fullscreen_));
          return;
        }
        if (call.method_name() == "toggleFullscreen") {
          SetFullscreen(!is_fullscreen_);
          result->Success(flutter::EncodableValue(is_fullscreen_));
          return;
        }
        if (call.method_name() == "setFullscreen") {
          bool target = false;
          if (call.arguments() != nullptr) {
            if (const auto* args =
                    std::get_if<flutter::EncodableMap>(call.arguments())) {
              auto it = args->find(flutter::EncodableValue("enabled"));
              if (it != args->end()) {
                if (const auto* val = std::get_if<bool>(&it->second)) {
                  target = *val;
                }
              }
            }
          }
          SetFullscreen(target);
          result->Success(flutter::EncodableValue(is_fullscreen_));
          return;
        }
        if (call.method_name() == "getInstalledFonts") {
          result->Success(flutter::EncodableValue(GetInstalledFonts()));
          return;
        }
        result->NotImplemented();
      });
}

flutter::EncodableList FlutterWindow::GetInstalledFonts() {
  flutter::EncodableList font_list;

  IDWriteFactory* dwrite_factory = nullptr;
  HRESULT hr = ::DWriteCreateFactory(
      DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory),
      reinterpret_cast<IUnknown**>(&dwrite_factory));
  if (FAILED(hr) || dwrite_factory == nullptr) {
    return font_list;
  }

  IDWriteFontCollection* font_collection = nullptr;
  hr = dwrite_factory->GetSystemFontCollection(&font_collection, FALSE);
  if (SUCCEEDED(hr) && font_collection != nullptr) {
    wchar_t user_locale[LOCALE_NAME_MAX_LENGTH] = {0};
    if (::GetUserDefaultLocaleName(user_locale, LOCALE_NAME_MAX_LENGTH) == 0) {
      wcscpy_s(user_locale, L"zh-CN");
    }

    auto read_name_at = [](IDWriteLocalizedStrings* names, UINT32 index) -> std::string {
      UINT32 length = 0;
      if (FAILED(names->GetStringLength(index, &length)) || length == 0) {
        return "";
      }
      std::wstring buffer(length + 1, L'\0');
      if (FAILED(names->GetString(index, &buffer[0], length + 1))) {
        return "";
      }
      buffer.resize(length);
      return Utf8FromUtf16(buffer.c_str());
    };

    UINT32 family_count = font_collection->GetFontFamilyCount();
    std::set<std::string> seen_families;
    std::vector<std::pair<std::string, std::string>> entries;
    entries.reserve(family_count);

    for (UINT32 i = 0; i < family_count; ++i) {
      IDWriteFontFamily* family = nullptr;
      if (FAILED(font_collection->GetFontFamily(i, &family)) || family == nullptr) {
        continue;
      }

      IDWriteLocalizedStrings* names = nullptr;
      if (SUCCEEDED(family->GetFamilyNames(&names)) && names != nullptr) {
        UINT32 en_index = 0;
        BOOL has_en = FALSE;
        names->FindLocaleName(L"en-us", &en_index, &has_en);
        std::string canonical = read_name_at(names, has_en ? en_index : 0);

        UINT32 local_index = 0;
        BOOL has_local = FALSE;
        names->FindLocaleName(user_locale, &local_index, &has_local);
        if (!has_local) {
          names->FindLocaleName(L"zh-cn", &local_index, &has_local);
        }
        std::string localized = has_local ? read_name_at(names, local_index) : canonical;

        if (!canonical.empty() && seen_families.insert(canonical).second) {
          std::string display = (localized.empty() || localized == canonical)
                                    ? canonical
                                    : (localized + " (" + canonical + ")");
          entries.emplace_back(canonical, display);
        }
        names->Release();
      }
      family->Release();
    }

    std::sort(entries.begin(), entries.end(),
              [](const std::pair<std::string, std::string>& a,
                 const std::pair<std::string, std::string>& b) {
                // Keep CJK localized names near the top for Chinese readers
                bool a_non_ascii = !a.second.empty() && static_cast<unsigned char>(a.second[0]) >= 0x80;
                bool b_non_ascii = !b.second.empty() && static_cast<unsigned char>(b.second[0]) >= 0x80;
                if (a_non_ascii != b_non_ascii) return a_non_ascii;
                return a.second < b.second;
              });

    for (const auto& item : entries) {
      flutter::EncodableMap map;
      map[flutter::EncodableValue("family")] = flutter::EncodableValue(item.first);
      map[flutter::EncodableValue("displayName")] = flutter::EncodableValue(item.second);
      font_list.push_back(flutter::EncodableValue(std::move(map)));
    }
    font_collection->Release();
  }

  dwrite_factory->Release();
  return font_list;
}

void FlutterWindow::SetFullscreen(bool fullscreen) {
  HWND hwnd = GetHandle();
  if (!hwnd || is_fullscreen_ == fullscreen) {
    return;
  }

  if (fullscreen) {
    saved_style_ = ::GetWindowLong(hwnd, GWL_STYLE);
    saved_ex_style_ = ::GetWindowLong(hwnd, GWL_EXSTYLE);
    saved_placement_.length = sizeof(WINDOWPLACEMENT);
    ::GetWindowPlacement(hwnd, &saved_placement_);

    MONITORINFO mi{sizeof(MONITORINFO)};
    if (::GetMonitorInfo(::MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                         &mi)) {
      ::SetWindowLong(hwnd, GWL_STYLE,
                      static_cast<LONG>(saved_style_ & ~WS_OVERLAPPEDWINDOW));
      ::SetWindowLong(
          hwnd, GWL_EXSTYLE,
          static_cast<LONG>(saved_ex_style_ &
                            ~(WS_EX_DLGMODALFRAME | WS_EX_WINDOWEDGE |
                              WS_EX_CLIENTEDGE | WS_EX_STATICEDGE)));
      ::SetWindowPos(hwnd, HWND_TOP, mi.rcMonitor.left, mi.rcMonitor.top,
                     mi.rcMonitor.right - mi.rcMonitor.left,
                     mi.rcMonitor.bottom - mi.rcMonitor.top,
                     SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
      is_fullscreen_ = true;
    }
  } else {
    ::SetWindowLong(hwnd, GWL_STYLE, saved_style_);
    ::SetWindowLong(hwnd, GWL_EXSTYLE, saved_ex_style_);
    ::SetWindowPlacement(hwnd, &saved_placement_);
    ::SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER |
                       SWP_NOOWNERZORDER | SWP_FRAMECHANGED);
    is_fullscreen_ = false;
  }
}

void FlutterWindow::OnDestroy() {
  window_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
