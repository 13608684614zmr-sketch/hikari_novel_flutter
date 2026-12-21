#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);

  // Center initial desktop window within the primary monitor work area.
  RECT work_area = {0, 0, 1920, 1080};
  ::SystemParametersInfo(SPI_GETWORKAREA, 0, &work_area, 0);
  HMONITOR primary_monitor =
      ::MonitorFromPoint({work_area.left, work_area.top}, MONITOR_DEFAULTTOPRIMARY);
  UINT dpi = FlutterDesktopGetDpiForMonitor(primary_monitor);
  double scale_factor = dpi > 0 ? (dpi / 96.0) : 1.0;

  int work_w_logical = static_cast<int>((work_area.right - work_area.left) / scale_factor);
  int work_h_logical = static_cast<int>((work_area.bottom - work_area.top) / scale_factor);
  int target_w = work_w_logical >= 1400 ? 1360 : (work_w_logical - 80 > 960 ? work_w_logical - 80 : 960);
  int target_h = work_h_logical >= 900 ? 840 : (work_h_logical - 80 > 640 ? work_h_logical - 80 : 640);
  int origin_x = static_cast<int>(work_area.left / scale_factor) + (work_w_logical - target_w) / 2;
  int origin_y = static_cast<int>(work_area.top / scale_factor) + (work_h_logical - target_h) / 2;
  if (origin_x < 0) origin_x = 20;
  if (origin_y < 0) origin_y = 20;

  Win32Window::Point origin(static_cast<unsigned int>(origin_x),
                            static_cast<unsigned int>(origin_y));
  Win32Window::Size size(static_cast<unsigned int>(target_w),
                         static_cast<unsigned int>(target_h));
  if (!window.Create(L"Hikari Novel", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
