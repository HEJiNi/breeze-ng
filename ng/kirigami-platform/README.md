# Breeze NG Aurora for Kirigami

Qt Quick applications built with Kirigami (System Settings' modules, Info Centre, System Monitor, Discover) ask a
*platform plugin* for their colours. This one stands in front of the desktop style's own plugin, lets it do its
work and, when the Aurora look is on, hands out the themes with see-through backgrounds: the applications are glass
from their first frame, like the windows the widget style paints. An application window is asked for alpha at once
and cleared to nothing whatever colour Kirigami gives it afterwards, and a window just opened is painted with the
lights of the active one until it is known not to be (2.5 s at most): it is told that it has the focus most of a
second after its first frame.

Inside a window of widgets (System Settings' sidebar) a Qt Quick view is laid on the window with its opacity added
to the window's, not blended. The plugin marks the selected rows of such a sidebar, and the widget style paints
their pill with only the opacity the glass under it lacks, so that the row has the colour of the same row in
Dolphin NG's sidebar.

It has the same file name as the plugin it stands in for (`org.kde.desktop.so`), in a directory of its own that
must come first in the plugin path:

    QT_PLUGIN_PATH=<prefix>/lib64/breeze-ng-kirigami:$QT_PLUGIN_PATH

The same source is built a second time as `KirigamiPlasmaStyle.so`, the plugin of Plasma's own Qt Quick style
(the shell's panels and popups): there it only gives page titles (Heading level 1) the colour of the AccentText
option, the accent or Aurora's gradient, and passes everything else through.

The package sets that for the whole session with a file in `/etc/xdg/plasma-workspace/env/` (it takes effect at the
next login). With another look, or another widget style, the plugin only passes everything through.
`BREEZE_NG_NO_QUICK=1` switches it off for one application.

Build: `cmake -S ng/kirigami-platform -B build-kirigami -DCMAKE_INSTALL_PREFIX=<prefix> && cmake --build build-kirigami && cmake --install build-kirigami`
(needs the development files of Kirigami, KConfig and KWindowSystem).
