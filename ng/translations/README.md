# Translating Breeze NG

English and Italian are written in the code. Every other language is one file:

    po/<language>/breeze-ng.po        for example po/ru/breeze-ng.po, po/pt_BR/breeze-ng.po

It holds the texts that Breeze NG adds. The few texts that come from KDE's Breeze are translated by KDE.

The graphical installer has a file of its own, `ng/translations/installer/<language>.po`. `msgctxt` there is only the name of
the text in the program. Keep the HTML tags, `%s` and `%d`.

## With a program

Open the file with [Lokalize](https://apps.kde.org/lokalize/) or [Poedit](https://poedit.net/), translate what you
like and send it as a pull request, or attach it to an issue. It does not have to be complete: what is missing stays
in English.

If your language has no file yet, take [breeze-ng.pot](breeze-ng.pot) as the template (Poedit: *New from POT file*), or run

    ng/translations/update.sh ru

## A few things to know

- `%1`, `%2` are filled in by the program: keep them, in any order.
- Texts with a number have a form for each plural of your language. Write `%1` in all of them.
- A line `msgctxt` tells what the text is about, where the same English word may need two translations.
- The names *Breeze NG*, *Dolphin NG*, *Aurora*, *Glass* and *Soft* stay as they are.

## Trying it without building

From the folder of the source, with Breeze NG installed:

    mkdir -p ~/ng-locale/ru/LC_MESSAGES
    msgfmt po/ru/breeze-ng.po -o ~/ng-locale/ru/LC_MESSAGES/breeze-ng.mo
    LANGUAGE=ru LC_ALL=ru_RU.UTF-8 NG_LOCALEDIR=~/ng-locale ng/breeze-ng settings

With Breeze NG from the packages (Fedora, Ubuntu) the last line is

    LANGUAGE=ru LC_ALL=ru_RU.UTF-8 NG_LOCALEDIR=~/ng-locale /opt/ng/breeze-ng/bin/breezeng-settings

The installer reads its file as it is: `LANGUAGE=ru bash ng/install-gui.sh` (nothing is installed until you say so).

## After changing texts in the code

    ng/translations/update.sh            brings the template and every language up to date
    ng/translations/update.sh --check    how much of each language is translated
