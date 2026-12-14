# NG Launch inside the compositor (a trial): the pre-screen of a starting program is a window of KWin's own, with the
# real frame and title bar, and the program's window takes its place in one frame. Built against the exact KWin it
# runs in.
cmake_minimum_required(VERSION 3.16)
project(ng-launch-kwin VERSION 0.1)

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

# (KWin::kwin names these in its link interface: they must be found before it)
find_package(Qt6 REQUIRED COMPONENTS Core Gui DBus Quick Widgets)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons Service WindowSystem)
find_package(KWin REQUIRED)
find_package(KDecoration3 REQUIRED)
find_package(epoxy REQUIRED)

kcoreaddons_add_plugin(ng_launch INSTALL_NAMESPACE "kwin/effects/plugins")
target_sources(ng_launch PRIVATE launch.cpp)
# (the lights of a Breeze NG Aurora window, shared with the style and the decoration)
target_include_directories(ng_launch PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../..)
target_link_libraries(ng_launch PRIVATE Qt6::Core Qt6::Gui KF6::CoreAddons KF6::ConfigCore KF6::Service KWin::kwin KDecoration3::KDecoration epoxy::epoxy)
