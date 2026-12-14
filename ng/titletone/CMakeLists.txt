# NG Title Tone: a KWin effect that reads the top of each window's content and hands its colours to the window's
# decoration, so that the title bar of a program that does not follow the desktop's colours (Slack, a browser...)
# continues the window instead of standing apart from it. Built against the exact KWin it runs in.
cmake_minimum_required(VERSION 3.16)
project(ng-titletone VERSION 0.1)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

# (KWin::kwin names these in its link interface: they must be found before it)
find_package(Qt6 REQUIRED COMPONENTS Core Gui DBus Quick Widgets)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons WindowSystem)
find_package(KWin REQUIRED)
find_package(KDecoration3 REQUIRED)
find_package(epoxy REQUIRED)

kcoreaddons_add_plugin(ng_titletone INSTALL_NAMESPACE "kwin/effects/plugins")
target_sources(ng_titletone PRIVATE titletone.cpp)
target_link_libraries(ng_titletone PRIVATE Qt6::Core Qt6::Gui KF6::CoreAddons KWin::kwin KDecoration3::KDecoration epoxy::epoxy)
